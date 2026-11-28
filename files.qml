//@ pragma IconTheme WhiteSur-pmMac
//@ pragma StateDir $BASE/pmmac
//@ pragma AppId pmmac-files
// pmMac Files: a small file manager in pmMac's style, laid out like
// Dux Files (sidebar, toolbar, listing, status bar). Run it with
//   qs --path /usr/share/quickshell/pmmac/files.qml
// and set PMMAC_FILES_DIR to open a folder other than home.
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    Settings { id: shellSettings }

    // Follow the wallpaper colors pmMac picked, without touching the wallpaper.
    FileView {
        id: wallpaperState
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/pmmac/wallpaper.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    readonly property var colors: {
        try {
            return JSON.parse(wallpaperState.text() || "{}")
        } catch (error) {
            return {}
        }
    }

    Theme {
        id: filesTheme
        opacity: shellSettings.surfaceOpacity
        blur: shellSettings.backgroundBlur
        mix: root.colors.mix ?? 0.5
        palette: root.colors.palette ?? null
    }

    FilesWindow {
        theme: filesTheme
        startPath: Quickshell.env("PMMAC_FILES_DIR") || Quickshell.env("HOME")
        onWindowClosed: Qt.quit()
    }
}
