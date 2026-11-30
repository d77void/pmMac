// The spitfire backend, with the same interface as Niri.qml. Windows come
// from wlr-foreign-toplevel-management (Quickshell's ToplevelManager),
// which spitfire uses to focus, minimize and close them; hiding an app
// minimizes its windows. Everything else goes through spitfirectl, and
// screenshots through grim and slurp.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    readonly property string name: "spitfire"
    readonly property bool available: true
    readonly property var workspaces: []
    // Plain objects shaped like Niri's windows, rebuilt whenever a
    // toplevel's title, app ID, focus or minimized state changes.
    readonly property var windows: ToplevelManager.toplevels.values.map(toplevel => ({
        id: idFor(toplevel),
        app_id: toplevel.appId,
        title: toplevel.title,
        is_focused: toplevel.activated,
        minimized: toplevel.minimized,
        toplevel: toplevel
    }))
    readonly property var focusedWindow: windows.find(window => window.is_focused) ?? null
    signal screenshotCaptured(string path)

    // Window IDs, kept outside property bindings: handing one out must
    // not re-run the bindings that asked for it.
    readonly property var registry: ({ next: 1, ids: new Map() })
    // The window that had focus when its app was hidden, so restoring
    // the app focuses it again.
    property var focusedWhenHidden: new Set()

    function idFor(toplevel): int {
        let id = registry.ids.get(toplevel)
        if (id === undefined) {
            id = registry.next++
            registry.ids.set(toplevel, id)
            toplevel.closed.connect(() => registry.ids.delete(toplevel))
        }
        return id
    }

    function hidden(window): bool {
        return window.minimized
    }

    function windowAction(action, windows): void {
        if (action === "hide") {
            for (const window of windows) {
                if (window.is_focused)
                    focusedWhenHidden.add(window.id)
                window.toplevel.minimized = true
            }
        } else if (action === "restore" && windows.length) {
            const previous = windows.find(window => focusedWhenHidden.has(window.id)) ?? windows[0]
            for (const window of windows) {
                focusedWhenHidden.delete(window.id)
                if (window !== previous)
                    window.toplevel.minimized = false
            }
            // Restore it last so it ends up on top, then focus it, which
            // also switches to its workspace.
            previous.toplevel.minimized = false
            previous.toplevel.activate()
        }
    }

    function focusWindow(id): void {
        windows.find(window => window.id === id)?.toplevel.activate()
    }

    // Niri action names, as the rest of pmMac uses them.
    function action(...args): void {
        const name = args[0]
        const pointer = args.indexOf("--show-pointer") >= 0
            && args[args.indexOf("--show-pointer") + 1] === "true"
        if (name === "toggle-overview")
            Quickshell.execDetached(["spitfirectl", "overview"])
        else if (name === "quit")
            Quickshell.execDetached(["spitfirectl", "quit"])
        else if (name === "screenshot-screen")
            screenshot("screen", pointer)
        else if (name === "screenshot-window")
            screenshot("window", false)
        else if (name === "screenshot")
            screenshot("selection", pointer)
        else
            console.warn("spitfire: unsupported action", name)
    }

    // Saves to Screenshots in the user's pictures folder (xdg-user-dir, so
    // ~/Imagens on a Portuguese system), copies the
    // picture to the clipboard, and prints its path. A cancelled selection
    // prints nothing.
    function screenshot(kind, pointer): void {
        if (shot.running)
            return
        shot.exec(["sh", "-c", `
            set -eu
            pictures=$(xdg-user-dir PICTURES 2>/dev/null) || pictures=
            # xdg-user-dir answers $HOME when the folder isn't set.
            [ -n "$pictures" ] && [ "$pictures" != "$HOME" ] || pictures="$HOME/Pictures"
            dir="$pictures/Screenshots"
            mkdir -p "$dir"
            path="$dir/Screenshot from $(date '+%Y-%m-%d %H-%M-%S').png"
            cursor=; [ "$2" = true ] && cursor=-c
            case "$1" in
                screen) grim $cursor "$path" ;;
                window)
                    geometry=$(spitfirectl list-windows | python3 -c '
import json, sys
window = next((w for w in json.load(sys.stdin) if w["focused"] and w["geometry"]), None)
if window:
    g = window["geometry"]
    print("%d,%d %dx%d" % (g["x"], g["y"], g["w"], g["h"]))
')
                    [ -n "$geometry" ] || exit 0
                    grim -g "$geometry" "$path" ;;
                selection)
                    geometry=$(slurp) || exit 0
                    grim $cursor -g "$geometry" "$path" ;;
            esac
            wl-copy --type image/png < "$path" || true
            printf '%s\\n' "$path"
        `, "pmmac-screenshot", kind, pointer ? "true" : "false"])
    }

    Process {
        id: shot
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path)
                    root.screenshotCaptured(path)
            }
        }
        stderr: StdioCollector { id: shotError }
        onExited: code => {
            if (code !== 0)
                console.warn("Screenshot failed:", shotError.text.trim())
        }
    }
}
