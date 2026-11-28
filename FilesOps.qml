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

    signal failed(string message)
    signal pathChecked(string path, bool isDirectory)
    signal appsFound(string mime, string defaultId, var ids)
    signal mounted(string device, string mountPoint)
    signal devicesChanged()

    // Copies or moves into a folder, renaming to "name (2)" when the name
    // is taken. Refuses to put a folder inside itself.
    readonly property string pasteScript: `
        dir=$1; mode=$2; shift 2
        for src; do
            case "$dir/" in "$src/"*) echo "pmmac:into-itself" >&2; exit 4;; esac
            name=\${src##*/}
            [ "$mode" = move ] && [ "\${src%/*}" = "$dir" ] && continue
            dest=$dir/$name
            if [ -e "$dest" ] || [ -L "$dest" ]; then
                stem=$name; ext=
                if [ ! -d "$src" ]; then
                    case $name in
                        ?*.*) stem=\${name%.*}; ext=.\${name##*.} ;;
                    esac
                fi
                n=2
                while [ -e "$dir/$stem ($n)$ext" ] || [ -L "$dir/$stem ($n)$ext" ]; do n=$((n + 1)); done
                dest="$dir/$stem ($n)$ext"
            fi
            if [ "$mode" = move ]; then mv -- "$src" "$dest"; else cp -a -- "$src" "$dest"; fi || exit 1
        done`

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

    function paste(paths, directory, move): void {
        if (paths.length)
            run(move ? Texts.tr("Move") : Texts.tr("Copy"),
                ["sh", "-c", pasteScript, "sh", directory, move ? "move" : "copy"].concat(paths))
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
