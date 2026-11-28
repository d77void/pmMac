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
                ops.failed(worker.label + (detail ? ": " + detail : ""))
            }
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
        id: checker
        property string target: ""
        onExited: code => ops.pathChecked(checker.target, code === 0)
    }
}
