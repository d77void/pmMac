// File operations for pmMac Files, run one at a time with standard tools.
// Paths are always passed as separate arguments, never spliced into a
// shell string.
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: ops

    property var queue: []
    property string freeSpace: ""
    readonly property bool busy: worker.running || queue.length > 0
    readonly property string currentJob: worker.running ? worker.label : ""

    // Progress of the running copy or move, in bytes; -1 when unknown.
    property real progressTotal: 0
    property real progressDone: 0
    property real progressCurrent: 0
    property string progressItem: ""
    readonly property real progress: worker.running && progressTotal > 0
        ? Math.min(1, (progressDone + progressCurrent) / progressTotal) : -1

    signal failed(string message)
    signal pathChecked(string path, bool isDirectory)
    signal appsFound(string mime, string defaultId, var ids)
    signal mounted(string device, string mountPoint)
    signal devicesChanged()
    signal clipboardRead(string action, var paths)

    // Copies or moves into a folder. The mode "auto" moves items that
    // stay on the same filesystem and copies the rest, like a drag and
    // drop in Finder. When a name is taken, the policy
    // decides: "both" renames to "name (2)", "skip" leaves the item out,
    // "replace" deletes the existing one first. A copy into the folder it
    // came from always keeps both. Refuses to put a folder inside itself.
    // Prints "pmmac:total BYTES", then "pmmac:item BYTES DEST" and
    // "pmmac:done BYTES" around each item, for the progress bar.
    readonly property string pasteScript: `
        dir=$1; mode=$2; policy=$3; shift 3
        total=$(du -scb -- "$@" 2>/dev/null | tail -n 1 | cut -f1)
        echo "pmmac:total \${total:-0}"
        child=; dest=; op=$mode
        cancel() {
            if [ -n "$child" ]; then kill "$child" 2>/dev/null; wait "$child" 2>/dev/null; fi
            # A cancelled copy leaves nothing half done. A moved file that
            # is still at its source was not moved yet, so its copy goes
            # too. A moved folder may already be half gone from its
            # source, so its destination stays.
            if [ -n "$dest" ]; then
                if [ "$op" = copy ]; then
                    rm -rf -- "$dest"
                elif [ -f "$src" ] && [ ! -L "$src" ] && [ ! "$src" -ef "$dest" ]; then
                    rm -f -- "$dest"
                fi
            fi
            exit 130
        }
        trap cancel TERM INT
        for src; do
            case "$dir/" in "$src/"*) echo "pmmac:into-itself" >&2; exit 4;; esac
            name=\${src##*/}
            op=$mode
            if [ "$mode" = auto ]; then
                if [ "$(stat -c %d -- "$src")" = "$(stat -c %d -- "$dir")" ]; then op=move; else op=copy; fi
            fi
            [ "$op" = move ] && [ "\${src%/*}" = "$dir" ] && continue
            size=$(du -sb -- "$src" 2>/dev/null | cut -f1)
            dest=$dir/$name
            if [ -e "$dest" ] || [ -L "$dest" ]; then
                if [ "$src" -ef "$dest" ] || [ "$policy" = both ]; then
                    stem=$name; ext=
                    if [ ! -d "$src" ]; then
                        case $name in
                            ?*.*) stem=\${name%.*}; ext=.\${name##*.} ;;
                        esac
                    fi
                    n=2
                    while [ -e "$dir/$stem ($n)$ext" ] || [ -L "$dir/$stem ($n)$ext" ]; do n=$((n + 1)); done
                    dest="$dir/$stem ($n)$ext"
                elif [ "$policy" = skip ]; then
                    dest=
                    echo "pmmac:done \${size:-0}"
                    continue
                else
                    case "$src/" in "$dest/"*) echo "pmmac:replace-parent" >&2; exit 6;; esac
                    rm -rf -- "$dest" || exit 1
                fi
            fi
            echo "pmmac:item \${size:-0} $dest"
            if [ "$op" = move ]; then mv -- "$src" "$dest" & else cp -a -- "$src" "$dest" & fi
            child=$!
            wait "$child" || exit 1
            child=; dest=
            echo "pmmac:done \${size:-0}"
        done`

    // The clipboard as "copy" or "cut" on the first line, then file URIs.
    // GNOME and Xfce file managers say whether they cut; anything else
    // offering a URI list counts as a copy.
    readonly property string clipboardScript: `
        types=$(wl-paste --list-types 2>/dev/null) || exit 0
        if printf '%s\\n' "$types" | grep -qx 'x-special/gnome-copied-files'; then
            wl-paste --no-newline --type x-special/gnome-copied-files
        elif printf '%s\\n' "$types" | grep -qx 'text/uri-list'; then
            echo copy
            wl-paste --no-newline --type text/uri-list
        fi`

    readonly property string renameScript: `
        if [ -e "$2" ] || [ -L "$2" ]; then echo "pmmac:exists" >&2; exit 3; fi
        mv -- "$1" "$2"`

    // Delete for good. Items deleted from the Trash also lose their
    // .trashinfo, so the Trash doesn't keep entries for missing files.
    readonly property string removeScript: `
        status=0
        for target; do
            rm -rf -- "$target" || { status=1; continue; }
            dir=\${target%/*}
            case $dir in
                */Trash/files) rm -f -- "\${dir%/files}/info/\${target##*/}.trashinfo" ;;
            esac
        done
        exit $status`

    // Applications that open a MIME type, from the mimeinfo.cache files of
    // every XDG data directory, plus the user's added associations.
    // Prints "mime TYPE", "default ID", then "app ID" lines.
    readonly property string appsScript: `
        mime=$(xdg-mime query filetype "$1" 2>/dev/null)
        [ -n "$mime" ] || mime=$(file --brief --mime-type -- "$1")
        echo "mime $mime"
        echo "default $(xdg-mime query default "$mime" 2>/dev/null)"
        data_home=\${XDG_DATA_HOME:-$HOME/.local/share}
        config_home=\${XDG_CONFIG_HOME:-$HOME/.config}
        types=$mime
        case $mime in text/plain) ;; text/*|application/x-shellscript|application/json|application/xml) types="$mime text/plain" ;; esac
        for type in $types; do
            for list in "$config_home/mimeapps.list" "$data_home/applications/mimeapps.list"; do
                [ -f "$list" ] && sed -n "/^\\[Added Associations\\]/,/^\\[/s|^$type=||p" "$list"
            done
            for dir in "$data_home" $(printf '%s' "\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" | tr ':' ' '); do
                cache=$dir/applications/mimeinfo.cache
                [ -f "$cache" ] && sed -n "s|^$type=||p" "$cache"
            done
        done | tr ';' '\n' | sed '/^$/d' | awk '!seen[$0]++ { print "app " $0 }'`

    // Launch a desktop file by ID with files, like a desktop would.
    readonly property string launchScript: `
        id=$1; shift
        for dir in "\${XDG_DATA_HOME:-$HOME/.local/share}" $(printf '%s' "\${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" | tr ':' ' '); do
            [ -f "$dir/applications/$id" ] && exec gio launch "$dir/applications/$id" "$@"
        done
        echo "pmmac:no-app" >&2
        exit 5`

    // Put items in the Trash back where they came from.
    readonly property string restoreScript: `
        status=0
        for uri; do gio trash --restore "$uri" || status=1; done
        exit $status`

    readonly property string mkdirScript: `
        if [ -e "$1" ] || [ -L "$1" ]; then echo "pmmac:exists" >&2; exit 3; fi
        mkdir -- "$1"`

    function run(label, command): void {
        queue = queue.concat([{ label: label, command: command }])
        next()
    }

    function next(): void {
        if (worker.running || queue.length === 0)
            return
        const job = queue[0]
        queue = queue.slice(1)
        worker.label = job.label
        worker.errors = ""
        progressTotal = 0
        progressDone = 0
        progressCurrent = 0
        progressItem = ""
        worker.exec(job.command)
    }

    function trash(paths): void {
        if (paths.length)
            run(Texts.tr("Move to Trash"), ["gio", "trash", "--"].concat(paths))
    }

    function remove(paths): void {
        if (paths.length)
            run(Texts.tr("Delete"), ["sh", "-c", removeScript, "sh"].concat(paths))
    }

    function restore(paths): void {
        if (paths.length)
            run(Texts.tr("Put Back"), ["sh", "-c", restoreScript, "sh"]
                .concat(paths.map(path => "trash:///" + encodeURIComponent(path.slice(path.lastIndexOf("/") + 1)))))
    }

    function findApps(path): void {
        apps.mime = ""
        apps.defaultId = ""
        apps.ids = []
        apps.exec(["sh", "-c", appsScript, "sh", path])
    }

    function openWith(id, paths, makeDefault, mime): void {
        if (makeDefault && mime)
            Quickshell.execDetached(["xdg-mime", "default", id, mime])
        run(Texts.tr("Open With"), ["sh", "-c", launchScript, "sh", id].concat(paths))
    }

    function mount(device): void {
        mounter.device = device
        mounter.output = ""
        mounter.errors = ""
        mounter.exec(["udisksctl", "mount", "--no-user-interaction", "-b", device])
    }

    // Unmount, then power the drive off so it can be unplugged. Drives
    // that can't be powered off (card readers, some hubs) just stay on.
    function eject(device, disk): void {
        run(Texts.tr("Eject"), ["sh", "-c",
            'udisksctl unmount --no-user-interaction -b "$1" >/dev/null || exit 1; [ -z "$2" ] || udisksctl power-off --no-user-interaction -b "$2" >/dev/null 2>&1; exit 0',
            "sh", device, disk || ""])
    }

    function emptyTrash(): void {
        run(Texts.tr("Empty Trash"), ["gio", "trash", "--empty"])
    }

    function makeFolder(directory, name): void {
        run(Texts.tr("New Folder"), ["sh", "-c", mkdirScript, "sh", directory + "/" + name])
    }

    function rename(path, name): void {
        const directory = path.slice(0, path.lastIndexOf("/")) || "/"
        run(Texts.tr("Rename"), ["sh", "-c", renameScript, "sh", path, directory.replace(/\/$/, "") + "/" + name])
    }

    // mode is "copy", "move", or "auto" (move within a filesystem).
    function paste(paths, directory, mode, policy): void {
        if (paths.length)
            run(mode === "move" ? Texts.tr("Move") : mode === "copy" ? Texts.tr("Copy") : Texts.tr("Move or Copy"),
                ["sh", "-c", pasteScript, "sh", directory, mode, policy || "both"].concat(paths))
    }

    // Stops the running job. The script cleans up after itself.
    function cancel(): void {
        if (worker.running)
            worker.signal(15)
    }

    function fileUri(path): string {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    // Offer the files to every application as a URI list.
    function copyToClipboard(paths): void {
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\r\\n" "$@" | wl-copy --type text/uri-list', "sh"]
            .concat(paths.map(fileUri)))
    }

    function readClipboard(): void {
        if (!clipboard.running)
            clipboard.exec(["sh", "-c", clipboardScript])
    }

    function open(path): void {
        Quickshell.execDetached(["xdg-open", path])
    }

    function openTerminal(directory): void {
        Quickshell.execDetached(["sh", "-c", 'cd -- "$1" && exec sh "$2" "${SHELL:-sh}"',
            "sh", directory, Quickshell.shellPath("terminal.sh")])
    }

    function updateFreeSpace(directory): void {
        if (!space.running)
            space.exec(["df", "-h", "--output=avail", "--", directory])
    }

    function checkPath(path): void {
        checker.target = path
        checker.exec(["test", "-d", path])
    }

    Process {
        id: worker
        property string label: ""
        property string errors: ""
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(" ")
                if (parts[0] === "pmmac:total") {
                    ops.progressTotal = Number(parts[1]) || 0
                } else if (parts[0] === "pmmac:item") {
                    ops.progressCurrent = 0
                    ops.progressItem = parts.slice(2).join(" ")
                } else if (parts[0] === "pmmac:done") {
                    ops.progressDone += Number(parts[1]) || 0
                    ops.progressCurrent = 0
                    ops.progressItem = ""
                }
            }
        }
        stderr: SplitParser {
            onRead: line => worker.errors += line + "\n"
        }
        onExited: code => {
            if (code !== 0) {
                let detail = worker.errors.trim().split("\n").pop()
                if (code === 3 || detail === "pmmac:exists")
                    detail = Texts.tr("An item with that name already exists.")
                else if (code === 4 || detail === "pmmac:into-itself")
                    detail = Texts.tr("A folder can't be copied or moved into itself.")
                else if (code === 5 || detail === "pmmac:no-app")
                    detail = Texts.tr("The application wasn't found.")
                else if (code === 6 || detail === "pmmac:replace-parent")
                    detail = Texts.tr("A folder can't be replaced by something inside it.")
                else if (code === 130 || code === 143)
                    detail = Texts.tr("Cancelled")
                ops.failed(worker.label + (detail ? ": " + detail : ""))
            }
            if (worker.label === Texts.tr("Eject"))
                ops.devicesChanged()
            ops.next()
        }
    }

    Process {
        id: space
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                ops.freeSpace = lines.length > 1 ? lines[1].trim() : ""
            }
        }
    }

    // While a big item is copied, measure how much of it has arrived.
    Timer {
        interval: 800
        repeat: true
        running: worker.running && ops.progressItem !== "" && ops.progressTotal > 0
        onTriggered: {
            if (!sizer.running)
                sizer.exec(["du", "-sb", "--", ops.progressItem])
        }
    }

    Process {
        id: sizer
        stdout: StdioCollector {
            onStreamFinished: {
                const bytes = Number(text.split("\t")[0])
                if (worker.running && ops.progressItem && bytes >= 0)
                    ops.progressCurrent = bytes
            }
        }
    }

    Process {
        id: clipboard
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split(/\r?\n/).map(line => line.trim()).filter(Boolean)
                const action = lines.length && (lines[0] === "cut" || lines[0] === "copy") ? lines.shift() : "copy"
                const paths = []
                for (const line of lines) {
                    if (!line.startsWith("file://"))
                        continue
                    let path = line.slice(7).replace(/^[^/]*/, "")
                    try { path = decodeURIComponent(path) } catch (error) { continue }
                    paths.push(path.length > 1 ? path.replace(/\/+$/, "") : path)
                }
                ops.clipboardRead(action, paths)
            }
        }
    }

    Process {
        id: apps
        property string mime: ""
        property string defaultId: ""
        property var ids: []
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("mime "))
                    apps.mime = line.slice(5)
                else if (line.startsWith("default "))
                    apps.defaultId = line.slice(8)
                else if (line.startsWith("app "))
                    apps.ids = apps.ids.concat([line.slice(4)])
            }
        }
        onExited: ops.appsFound(apps.mime, apps.defaultId, apps.ids)
    }

    Process {
        id: mounter
        property string device: ""
        property string output: ""
        property string errors: ""
        stdout: SplitParser { onRead: line => mounter.output += line + "\n" }
        stderr: SplitParser { onRead: line => mounter.errors += line + "\n" }
        onExited: code => {
            // "Mounted /dev/sdb1 at /run/media/user/LABEL"
            const match = / at (.+?)\.?$/.exec(mounter.output.trim())
            if (code === 0 && match)
                ops.mounted(mounter.device, match[1])
            else
                ops.failed(Texts.tr("Mount") + ": " + (mounter.errors.trim().split("\n").pop() || mounter.device))
            ops.devicesChanged()
        }
    }

    Process {
        id: checker
        property string target: ""
        onExited: code => ops.pathChecked(checker.target, code === 0)
    }
}
