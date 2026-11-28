// Chat with a locally running Ollama daemon (http://127.0.0.1:11434),
// talked to via curl. Transcribed from Utumno's ollamachat/OllamaChat.qml:
// the state and processes live here so a model download keeps going while
// the panel is closed; AssistantPanel.qml is the pmMac-themed view.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: chat

    // ── Config ───────────────────────────────────────────
    readonly property string fallbackModel: "qwen2.5:0.5b"
    readonly property string installSentinel: "+ install new model..."
    // Keeps the model resident for the rest of the chat session instead of
    // reloading it on every message. unloadModel() forces it back out the
    // moment the panel closes, so nothing lingers loaded afterwards.
    readonly property string keepAlive: "5m"
    property string configPath: Quickshell.env("HOME") + "/.config/ollama-chat/model.conf"

    // ── State ────────────────────────────────────────────
    // True while the panel is open. Status and model polling only run then.
    property bool active: false
    property string model: fallbackModel
    property string savedModel: ""
    property string history: ""
    // Accumulated {role, content} turns, sent whole on every request via
    // /api/chat so the model remembers earlier turns. Cleared in hide().
    property var messages: []
    property bool ollamaUp: false
    property bool modelsLoaded: false
    property bool installing: false
    // Auto-pull of the fallback model is offered only once.
    property bool _autoPullOffered: false
    property var availableModels: [fallbackModel]
    property string infoText: ""
    property bool modelMenuOpen: false
    property bool installFieldOpen: false
    // Hardware auto-detection (GPU/RAM), used to suggest a model size.
    property string hwSummary: ""
    property string suggestedLabel: ""
    property var suggestedSizes: []
    // Set before a models refresh that should (re)pick `model` from
    // savedModel/fallback/first, so a periodic refresh never reverts a
    // manual pick.
    property bool _selectPending: true
    readonly property bool generating: proc.running

    signal focusPrompt()
    signal focusInstallField()

    // Shell-quotes a string for safe interpolation inside a single-quoted
    // sh argument. Model names can be typed by the user.
    function _shq(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    // Picks a suggested B-param range from detected VRAM/RAM. Integrated
    // graphics (or no GPU) run inference on the CPU sharing system RAM, so
    // they get a more conservative ladder.
    function _suggestSizes(hw) {
        var gb = (hw.vram_mb || hw.ram_mb || 0) / 1024
        var dedicated = hw.gpu === "nvidia" || hw.gpu === "amd" || hw.gpu === "dedicated"
        if (!dedicated) {
            if (gb <= 4)  return [0.5, 1]
            if (gb <= 8)  return [1, 3]
            if (gb <= 16) return [3, 7]
            return [7, 8]
        }
        if (gb <= 4)  return [1, 3]
        if (gb <= 6)  return [3, 7]
        if (gb <= 8)  return [7]
        if (gb <= 12) return [7, 8]
        if (gb <= 16) return [13, 14]
        if (gb <= 24) return [14, 32]
        if (gb <= 48) return [32]
        return [70]
    }

    function applyHwInfo(hw) {
        var gb = (hw.vram_mb || hw.ram_mb || 0) / 1024
        if (hw.gpu === "nvidia" || hw.gpu === "amd") {
            hwSummary = Texts.tr("GPU %1 %2 (%3 GB VRAM)")
                .arg(hw.gpu === "nvidia" ? "NVIDIA" : "AMD").arg(hw.name).arg(Math.round(gb))
        } else if (hw.gpu === "dedicated") {
            hwSummary = Texts.tr("Dedicated GPU: %1").arg(hw.name)
        } else {
            hwSummary = Texts.tr("No dedicated GPU detected — %1 GB RAM").arg(Math.round(gb))
        }
        suggestedSizes = _suggestSizes(hw)
        suggestedLabel = suggestedSizes.map(s => (s % 1 === 0 ? s : s.toFixed(1)) + "b").join(" – ")
    }

    // True when a model's tag names a param size within ±35% of a
    // suggested size, so the picker can flag it.
    function isRecommended(name) {
        if (suggestedSizes.length === 0) return false
        var m = /(\d+(?:\.\d+)?)\s*b(?!\w)/i.exec(name)
        if (!m) return false
        var size = parseFloat(m[1])
        for (var i = 0; i < suggestedSizes.length; i++) {
            var target = suggestedSizes[i]
            if (Math.abs(size - target) <= target * 0.35) return true
        }
        return false
    }

    function startPull(name) {
        installing = true
        pullProc.modelName = name
        pullProc.buffer = ""
        pullProc.cancelled = false
        pullProc.command = ["curl", "-s", "-N", "-X", "POST",
            "http://127.0.0.1:11434/api/pull",
            "-d", JSON.stringify({name: name, stream: true})]
        pullProc.running = true
    }

    // Pulls the fallback model when a fresh Ollama has nothing installed.
    function startAutoPull() {
        infoText = Texts.tr("No models installed — auto-downloading '%1'. Click Cancel to stop.").arg(fallbackModel)
        startPull(fallbackModel)
    }

    function installModel(name) {
        name = name.trim()
        installFieldOpen = false
        if (name.length === 0) return
        infoText = Texts.tr("Installing '%1'...").arg(name)
        startPull(name)
    }

    // Setting Process.running to false sends SIGTERM; pullProc.onExited
    // checks the cancelled flag to report it distinctly from a failure.
    function cancelInstall() {
        if (!installing) return
        pullProc.cancelled = true
        pullProc.running = false
    }

    function stopGeneration() {
        if (!proc.running) return
        proc.cancelled = true
        proc.running = false
    }

    function selectModel(name) {
        modelMenuOpen = false
        if (name === installSentinel) {
            installFieldOpen = true
            focusInstallField()
            return
        }
        model = name
        infoText = ""
        saveModelProc.command = ["sh", "-c",
            "mkdir -p \"$(dirname " + _shq(configPath) + ")\" && printf '%s' " +
            _shq(model) + " > " + _shq(configPath)]
        saveModelProc.running = true
    }

    function send(text) {
        var q = text.trim()
        if (q.length === 0 || proc.running) return false
        history += "\n> " + q + "\n"
        messages = messages.concat([{role: "user", content: q}])
        proc.replyText = ""
        proc.errorBuffer = ""
        proc.gotAnyOutput = false
        proc.cancelled = false
        // --speed-limit/--speed-time abort only on a genuine 30 s stall, so
        // a slower model is not killed mid-stream.
        proc.command = ["curl", "-s", "-N", "--speed-limit", "1", "--speed-time", "30",
            "http://127.0.0.1:11434/api/chat",
            "-d", JSON.stringify({model: model, messages: messages, stream: true, keep_alive: keepAlive})]
        proc.running = true
        return true
    }

    // Drops the model from memory right away instead of waiting out
    // keepAlive. keep_alive=0 with no prompt only unloads.
    function unloadModel() {
        unloadProc.command = ["curl", "-s", "-o", "/dev/null", "-X", "POST",
            "--max-time", "5",
            "http://127.0.0.1:11434/api/generate",
            "-d", JSON.stringify({model: chat.model, keep_alive: 0})]
        unloadProc.running = true
    }

    // ── Public API ───────────────────────────────────────
    function open() {
        active = true
        focusPrompt()
    }

    function hide() {
        if (!active) return
        active = false
        stopGeneration()
        unloadModel()
        messages = []
        history = ""
        modelMenuOpen = false
        installFieldOpen = false
    }

    Component.onCompleted: {
        loadModelProc.running = true
        hwDetectProc.running = true
    }

    // ── Processes ────────────────────────────────────────
    Process {
        id: loadModelProc
        command: ["sh", "-c", "cat " + chat._shq(chat.configPath) + " 2>/dev/null || true"]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim().length > 0) chat.savedModel = line.trim()
            }
        }
        onExited: () => { modelsProc.running = true }
    }

    Process { id: saveModelProc }
    Process { id: unloadProc }

    // Prefers nvidia-smi (exact VRAM), then rocm-smi for AMD, then lspci to
    // notice a dedicated GPU, and finally total system RAM.
    Process {
        id: hwDetectProc
        property string buffer: ""
        command: ["sh", "-c", `
            if command -v nvidia-smi >/dev/null 2>&1; then
                info=$(nvidia-smi --query-gpu=name,memory.total --format=csv,noheader,nounits 2>/dev/null | head -1)
                if [ -n "$info" ]; then
                    name=$(printf '%s' "$info" | cut -d',' -f1 | sed 's/^ *//;s/ *$//;s/["\\\\]/ /g')
                    vram=$(printf '%s' "$info" | cut -d',' -f2 | tr -dc '0-9')
                    printf '{"gpu":"nvidia","name":"%s","vram_mb":%s}' "$name" "$vram"
                    exit 0
                fi
            fi
            if command -v rocm-smi >/dev/null 2>&1; then
                vram_b=$(rocm-smi --showmeminfo vram --csv 2>/dev/null | tail -1 | cut -d',' -f2 | tr -dc '0-9')
                if [ -n "$vram_b" ]; then
                    printf '{"gpu":"amd","name":"AMD GPU","vram_mb":%s}' "$((vram_b/1024/1024))"
                    exit 0
                fi
            fi
            if command -v lspci >/dev/null 2>&1; then
                # AMD APUs report "with Radeon Graphics" in /proc/cpuinfo, which
                # is more reliable than the iGPU's bare lspci codename.
                cpu_igpu=0
                grep -qi 'with radeon graphics' /proc/cpuinfo 2>/dev/null && cpu_igpu=1
                gpu_line=$(lspci | grep -Ei 'vga compatible|3d controller' | grep -Ei 'nvidia|amd|radeon|geforce|rtx|quadro|arc a[0-9]' | awk -v igpu="$cpu_igpu" '
                    { l = tolower($0) }
                    l ~ /rx/ { print; next }
                    (l ~ /radeon/ && l ~ /graphics/) { next }
                    (igpu == 1 && (l ~ /amd/ || l ~ /ati/)) { next }
                    { print }
                ' | head -1)
                if [ -n "$gpu_line" ]; then
                    name=$(printf '%s' "$gpu_line" | sed 's/^[^:]*: //;s/["\\\\]/ /g')
                    printf '{"gpu":"dedicated","name":"%s"}' "$name"
                    exit 0
                fi
            fi
            ram_mb=$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)
            printf '{"gpu":"none","ram_mb":%s}' "$ram_mb"
        `]
        stdout: SplitParser {
            onRead: line => { hwDetectProc.buffer += line }
        }
        onExited: () => {
            try {
                chat.applyHwInfo(JSON.parse(hwDetectProc.buffer))
            } catch (e) {}
            hwDetectProc.buffer = ""
        }
    }

    // --- Installed models ---
    Timer {
        id: modelsRetryTimer
        interval: 5000
        onTriggered: modelsProc.running = true
    }

    Timer {
        interval: 15000
        running: chat.active
        repeat: true
        onTriggered: { if (!chat.installing) modelsProc.running = true }
    }

    Process {
        id: modelsProc
        command: ["curl", "-s", "--max-time", "5", "http://127.0.0.1:11434/api/tags"]
        property string buffer: ""
        stdout: SplitParser {
            onRead: line => { modelsProc.buffer += line }
        }
        onExited: exitCode => {
            if (chat.installing) { modelsProc.buffer = ""; return }
            if (exitCode === 0 && modelsProc.buffer.length > 0) {
                try {
                    var data = JSON.parse(modelsProc.buffer)
                    var realNames = (data.models || []).map(m => m.name)
                    var names = realNames.length === 0 ? [chat.fallbackModel] : realNames
                    chat.modelsLoaded = true
                    chat.availableModels = names

                    if (chat._selectPending) {
                        var chosen
                        if (names.indexOf(chat.savedModel) !== -1)
                            chosen = chat.savedModel
                        else if (names.indexOf(chat.fallbackModel) !== -1)
                            chosen = chat.fallbackModel
                        else
                            chosen = names[0]
                        chat.model = chosen
                        chat._selectPending = false
                    }

                    // Fresh Ollama with nothing installed: pull the
                    // fallback model once so there is something to talk to.
                    if (realNames.length === 0 && !chat._autoPullOffered && chat.active) {
                        chat._autoPullOffered = true
                        chat.startAutoPull()
                    }
                } catch (e) {
                    if (chat.active) modelsRetryTimer.start()
                }
            } else if (chat.active) {
                modelsRetryTimer.start()
            }
            modelsProc.buffer = ""
        }
    }

    // --- Installing a model, with progress ---
    Process {
        id: pullProc
        property string modelName: ""
        property string buffer: ""
        property bool cancelled: false

        stdout: SplitParser {
            onRead: line => {
                try {
                    var chunk = JSON.parse(line)
                    if (chunk.error) {
                        chat.infoText = Texts.tr("Error installing '%1': %2").arg(pullProc.modelName).arg(chunk.error)
                        return
                    }
                    var status = chunk.status || ""
                    if (chunk.total && chunk.completed) {
                        var pct = Math.round((chunk.completed / chunk.total) * 100)
                        chat.infoText = Texts.tr("Installing '%1': %2 (%3%)").arg(pullProc.modelName).arg(status).arg(pct)
                    } else {
                        chat.infoText = Texts.tr("Installing '%1': %2").arg(pullProc.modelName).arg(status)
                    }
                } catch (e) {}
            }
        }

        onExited: exitCode => {
            chat.installing = false
            if (pullProc.cancelled) {
                chat.infoText = Texts.tr("Cancelled installing '%1'.").arg(pullProc.modelName)
                pullProc.cancelled = false
                infoClearTimer.start()
            } else if (exitCode === 0) {
                chat.infoText = Texts.tr("'%1' installed successfully.").arg(pullProc.modelName)
                chat.savedModel = pullProc.modelName
                chat._selectPending = true
                infoClearTimer.start()
                modelsProc.running = true
            } else {
                chat.infoText = Texts.tr("Failed to install '%1' (curl exit code %2)").arg(pullProc.modelName).arg(exitCode)
            }
        }
    }

    Timer {
        id: infoClearTimer
        interval: 6000
        onTriggered: chat.infoText = ""
    }

    // --- Service status ---
    // Checks the API root rather than a service manager, which confirms
    // Ollama is actually serving requests.
    Timer {
        interval: 5000
        running: chat.active
        repeat: true
        triggeredOnStart: true
        onTriggered: statusProc.running = true
    }

    Process {
        id: statusProc
        command: ["curl", "-s", "-o", "/dev/null", "-w", "%{http_code}", "--max-time", "2",
            "http://127.0.0.1:11434/"]
        property string buffer: ""
        stdout: SplitParser {
            onRead: line => { statusProc.buffer += line }
        }
        onExited: exitCode => {
            var wasDown = !chat.ollamaUp
            chat.ollamaUp = exitCode === 0 && statusProc.buffer.trim() === "200"
            if (wasDown && chat.ollamaUp && !chat.modelsLoaded)
                modelsProc.running = true
            statusProc.buffer = ""
        }
    }

    // --- Chat request ---
    Process {
        id: proc
        property string errorBuffer: ""
        property bool gotAnyOutput: false
        // Set before running is dropped to false from stopGeneration(), so
        // onExited can tell a requested stop from a failure.
        property bool cancelled: false
        // This reply's text, appended to messages once it finishes.
        property string replyText: ""

        stdout: SplitParser {
            onRead: line => {
                proc.gotAnyOutput = true
                try {
                    var chunk = JSON.parse(line)
                    if (chunk.error) {
                        chat.history += "\n" + Texts.tr("[model error: %1]").arg(chunk.error) + "\n"
                    } else {
                        var piece = (chunk.message && chunk.message.content) || ""
                        proc.replyText += piece
                        chat.history += piece
                    }
                } catch (e) {}
            }
        }
        stderr: SplitParser {
            onRead: line => { proc.errorBuffer += line + "\n" }
        }
        onExited: (exitCode, exitStatus) => {
            if (proc.cancelled) {
                if (chat.active) chat.history += "\n" + Texts.tr("[stopped]") + "\n"
                proc.cancelled = false
            } else if (exitCode !== 0 || !proc.gotAnyOutput) {
                if (proc.errorBuffer.includes("Connection refused") || exitCode === 7)
                    chat.history += "\n" + Texts.tr("[Ollama is not running. Start the ollama service and try again.]") + "\n"
                else if (exitCode === 28)
                    chat.history += "\n" + Texts.tr("[Ollama took too long to respond — timeout]") + "\n"
                else if (!proc.gotAnyOutput)
                    chat.history += "\n" + Texts.tr("[no response from Ollama — curl exit code: %1]").arg(exitCode) + "\n"
            }
            if (proc.replyText.length > 0 && chat.active)
                chat.messages = chat.messages.concat([{role: "assistant", content: proc.replyText}])
        }
    }
}
