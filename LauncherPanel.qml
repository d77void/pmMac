// Spotlight-style search: apps, a calculator, pmMac actions, and files in
// your home folder, in sections. Arrow keys move, Enter opens, and on a
// calculation Enter copies the result.
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "Calculator.js" as Calculator

ColumnLayout {
    id: launcher
    required property var apps
    required property var theme
    required property var ui
    signal launched()

    readonly property string query: search.text.trim()
    readonly property var words: query.toLowerCase().split(/\s+/).filter(Boolean)

    readonly property var appResults: {
        if (!words.length)
            return []
        return apps.entries.filter(entry => {
            if (entry.noDisplay)
                return false
            const haystack = [entry.name, entry.genericName, entry.id, ...entry.keywords].join(" ").toLowerCase()
            return words.every(word => haystack.includes(word))
        }).sort((a, b) => Number(b.name.toLowerCase().startsWith(words[0])) - Number(a.name.toLowerCase().startsWith(words[0]))
            || a.name.localeCompare(b.name))
    }

    readonly property var calculation: Calculator.evaluate(query)
    readonly property string calculationText: calculation === null ? "" : formatNumber(calculation)

    // pmMac actions, matched in both languages.
    readonly property var actions: [
        { title: Texts.tr("Lock screen"), icon: "system-lock-screen", words: "lock screen bloquear ecrã", run: () => ui.sessionAction("lock") },
        { title: Texts.tr("Control Center"), icon: "preferences-system", words: "control center centro controlo volume brilho brightness", run: () => ui.setPopup("dashboard") },
        { title: Texts.tr("Network"), icon: "network-wireless", words: "network rede wi-fi wifi ethernet internet", run: () => ui.setPopup("network") },
        { title: Texts.tr("Wallpaper"), icon: "preferences-desktop-wallpaper", words: "wallpaper fundo ecrã background", run: () => ui.setPopup("wallpaper") },
        { title: Texts.tr("Session"), icon: "system-shutdown", words: "session sessão log out terminar restart reiniciar shut down desligar suspend suspender", run: () => ui.setPopup("session") },
        { title: Texts.tr("Overview"), icon: "view-app-grid", words: "overview visão geral mission control windows janelas", run: () => ui.overview() },
        { title: Texts.tr("Assistant"), icon: "dialog-information", words: "assistant assistente ollama ai ia chat", run: () => ui.setPopup("assistant") }
    ]
    readonly property var actionResults: words.length
        ? actions.filter(action => words.every(word => (action.title + " " + action.words).toLowerCase().includes(word)))
        : []

    property var fileResults: []

    readonly property var results: {
        const list = []
        if (calculation !== null)
            list.push({ group: Texts.tr("Calculator"), kind: "calc", title: "= " + calculationText,
                        subtitle: Texts.tr("Press Enter to copy"), icon: "accessories-calculator" })
        for (const entry of appResults.slice(0, 8))
            list.push({ group: Texts.tr("Applications"), kind: "app", title: entry.name,
                        subtitle: entry.genericName || "", entry: entry })
        for (const action of actionResults.slice(0, 4))
            list.push({ group: Texts.tr("Actions"), kind: "action", title: action.title, icon: action.icon, action: action })
        for (const file of fileResults.slice(0, 8))
            list.push({ group: Texts.tr("Files"), kind: "file", title: file.name, subtitle: file.where,
                        icon: file.isDir ? "folder" : "text-x-generic", path: file.path })
        return list
    }

    // Worked out here rather than read from the ListView, which only knows
    // the size of the rows it has created.
    readonly property int sectionHeight: 26
    readonly property int resultsHeight: {
        let height = 0, group = ""
        for (const result of results) {
            if (result.group !== group) {
                group = result.group
                height += sectionHeight
            }
            height += result.kind === "calc" ? 54 : 42
        }
        return height
    }

    spacing: 0

    function takeFocus(): void {
        search.forceActiveFocus()
    }

    // Plain digits with the locale's decimal mark and no grouping, up to 10 decimals.
    function formatNumber(value: real): string {
        const text = String(Number(value.toPrecision(12)))
        return text.includes("e") ? text : text.replace(".", Texts.dateLocale.decimalPoint)
    }

    function run(item): void {
        if (!item)
            return
        if (item.kind === "calc") {
            Quickshell.clipboardText = calculationText
            launched()
        } else if (item.kind === "app") {
            apps.launch(item.entry)
            launched()
        } else if (item.kind === "action") {
            item.action.run()
        } else if (item.kind === "file") {
            Quickshell.execDetached(["xdg-open", item.path])
            launched()
        }
    }

    onResultsChanged: Qt.callLater(() => resultsView.currentIndex = results.length ? 0 : -1)
    onQueryChanged: {
        fileResults = []
        fileDelay.restart()
    }

    // ── File search ──────────────────────────────────────
    // fd when installed, otherwise find; skips hidden folders. The query is
    // passed as an argument, never as shell code.
    Timer {
        id: fileDelay
        interval: 250
        onTriggered: {
            if (launcher.query.length < 2 || launcher.calculation !== null)
                return
            finder.running = false
            finder.forQuery = launcher.query
            finder.found = []
            finder.exec(["sh", "-c", `
                q=$1
                if command -v fd >/dev/null 2>&1; then f=fd; elif command -v fdfind >/dev/null 2>&1; then f=fdfind; else f=; fi
                if [ -n "$f" ]; then
                    "$f" --fixed-strings --ignore-case --absolute-path --max-results 40 -- "$q" "$HOME" 2>/dev/null
                else
                    # Match the text literally, like fd --fixed-strings.
                    g=$(printf '%s' "$q" | sed 's/[][*?\\\\]/\\\\&/g')
                    find "$HOME" -mindepth 1 -maxdepth 6 -name '.*' -prune -o -iname "*$g*" -print 2>/dev/null | head -n 40
                fi | while IFS= read -r p; do
                    p=\${p%/}
                    if [ -d "$p" ]; then echo "d $p"; else echo "f $p"; fi
                done`, "sh", launcher.query])
        }
    }

    Process {
        id: finder
        property string forQuery: ""
        property var found: []
        stdout: SplitParser {
            onRead: line => {
                if (line.length > 2)
                    finder.found.push({ isDir: line[0] === "d", path: line.slice(2) })
            }
        }
        onExited: {
            if (forQuery !== launcher.query)
                return
            const home = Quickshell.env("HOME")
            const needle = forQuery.toLowerCase()
            launcher.fileResults = found.map(file => {
                const slash = file.path.lastIndexOf("/")
                const folder = file.path.slice(0, slash) || "/"
                return {
                    isDir: file.isDir,
                    path: file.path,
                    name: file.path.slice(slash + 1),
                    where: folder === home ? "~" : folder.startsWith(home + "/") ? "~" + folder.slice(home.length) : folder
                }
            }).sort((a, b) => Number(b.name.toLowerCase().startsWith(needle)) - Number(a.name.toLowerCase().startsWith(needle))
                || a.path.length - b.path.length)
        }
    }

    // One line, like Spotlight: the magnifier and the text, no box of its own.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 58
        Layout.leftMargin: 18
        Layout.rightMargin: 18
        spacing: 12

        IconImage {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22
            source: Quickshell.iconPath("system-search-symbolic", "edit-find")
            layer.enabled: true
            layer.effect: MultiEffect {
                brightness: 1
                colorization: 1
                colorizationColor: launcher.theme.muted
            }
        }

        TextField {
            id: search
            Layout.fillWidth: true
            leftPadding: 0
            rightPadding: 0
            placeholderText: Texts.tr("Search")
            placeholderTextColor: launcher.theme.muted
            color: launcher.theme.text
            font.family: launcher.theme.font
            font.pixelSize: 22
            focus: true
            background: null

            onAccepted: launcher.run(launcher.results[resultsView.currentIndex])
            Keys.onUpPressed: resultsView.decrementCurrentIndex()
            Keys.onDownPressed: resultsView.incrementCurrentIndex()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        visible: noResults.visible || resultsView.visible
        color: launcher.theme.outline
    }

    Label {
        id: noResults
        Layout.fillWidth: true
        Layout.margins: 16
        visible: launcher.query !== "" && launcher.results.length === 0 && !finder.running && !fileDelay.running
        text: Texts.tr("No results")
        color: launcher.theme.muted
        font.family: launcher.theme.font
    }

    ListView {
        id: resultsView
        Layout.fillWidth: true
        Layout.fillHeight: true
        // As tall as the results, so the panel grows and shrinks with them;
        // it scrolls once the popup reaches its maximum height.
        Layout.preferredHeight: launcher.resultsHeight + 16
        Layout.minimumHeight: 0
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        topMargin: 8
        bottomMargin: 8
        visible: launcher.results.length > 0
        clip: true
        model: launcher.results
        currentIndex: 0
        highlightMoveDuration: 0
        ScrollBar.vertical: ScrollBar {}

        section.property: "group"
        section.delegate: Label {
            required property string section
            width: ListView.view.width
            height: launcher.sectionHeight
            verticalAlignment: Text.AlignBottom
            topPadding: 8
            bottomPadding: 3
            leftPadding: 10
            text: section
            color: launcher.theme.muted
            font.family: launcher.theme.font
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }

        delegate: ItemDelegate {
            id: row
            required property var modelData
            width: ListView.view.width
            height: modelData.kind === "calc" ? 54 : 42
            highlighted: ListView.isCurrentItem
            onClicked: launcher.run(modelData)

            background: Rectangle {
                color: row.highlighted || row.hovered ? launcher.theme.raised : "transparent"
                radius: 12
            }

            contentItem: RowLayout {
                spacing: 9
                IconImage {
                    Layout.preferredWidth: 25
                    Layout.preferredHeight: 25
                    source: row.modelData.kind === "app" ? launcher.apps.icon(row.modelData.entry)
                        : Quickshell.iconPath(row.modelData.icon, "application-x-executable")
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label {
                        Layout.fillWidth: true
                        text: row.modelData.title
                        textFormat: Text.PlainText
                        color: launcher.theme.text
                        font.family: launcher.theme.font
                        font.pixelSize: row.modelData.kind === "calc" ? 20 : 14
                        font.weight: row.modelData.kind === "calc" ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: row.modelData.subtitle ?? ""
                        textFormat: Text.PlainText
                        color: launcher.theme.muted
                        font.family: launcher.theme.font
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                    }
                }
            }
        }
    }
}
