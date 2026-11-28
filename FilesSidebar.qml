import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: sidebar

    required property var theme
    required property var files

    readonly property string home: Quickshell.env("HOME")
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string mediaPath: "/run/media/" + (Quickshell.env("USER") || "")

    // Folders from xdg-user-dirs, so localized names such as "Transferências" work.
    readonly property var userDirs: {
        const dirs = {}
        for (const line of userDirsFile.text().split("\n")) {
            const match = /^XDG_([A-Z]+)_DIR="(.*)"$/.exec(line.trim())
            if (match)
                dirs[match[1]] = match[2].replace(/^\$HOME/, home)
        }
        return dirs
    }

    readonly property var favorites: {
        const list = [{ name: Texts.tr("Home"), path: home, icon: "user-home" }]
        const known = [
            ["DESKTOP", "Desktop", "user-desktop"],
            ["DOCUMENTS", "Documents", "folder-documents"],
            ["DOWNLOAD", "Downloads", "folder-download"],
            ["PICTURES", "Pictures", "folder-pictures"],
            ["MUSIC", "Music", "folder-music"],
            ["VIDEOS", "Videos", "folder-videos"]
        ]
        for (const [key, fallback, icon] of known) {
            const path = userDirs[key] || home + "/" + fallback
            if (path !== home)
                list.push({ name: path.slice(path.lastIndexOf("/") + 1), path: path, icon: icon })
        }
        return list
    }

    // GTK bookmarks: "file:///path Optional label" per line.
    readonly property var bookmarks: bookmarksFile.text().split("\n").map(line => line.trim())
        .filter(line => line.startsWith("file://"))
        .map(line => {
            const space = line.indexOf(" ")
            const uri = space > 0 ? line.slice(0, space) : line
            let path = uri.slice(7)
            try { path = decodeURIComponent(path) } catch (error) {}
            const label = space > 0 ? line.slice(space + 1) : path.slice(path.lastIndexOf("/") + 1)
            return { name: label || path, path: path, icon: "folder" }
        })

    // Drives mounted by udisks under /run/media/$USER. When that folder
    // doesn't exist, FolderListModel lists the working directory instead,
    // so keep only entries that really live under it.
    readonly property var devices: {
        const list = []
        for (let i = 0; i < media.count; i++) {
            const path = media.get(i, "filePath")
            if (path.startsWith(mediaPath + "/"))
                list.push({ name: media.get(i, "fileName"), path: path, icon: "drive-removable-media" })
        }
        return list
    }

    FileView {
        id: userDirsFile
        path: sidebar.configHome + "/user-dirs.dirs"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    FileView {
        id: bookmarksFile
        path: sidebar.configHome + "/gtk-3.0/bookmarks"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    FolderListModel {
        id: media
        folder: "file://" + sidebar.mediaPath
        showFiles: false
        showDotAndDotDot: false
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.bottomMargin: 10
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 1

            Section { text: Texts.tr("Favorites") }
            Repeater {
                model: sidebar.favorites
                Place {}
            }

            Section { text: Texts.tr("Bookmarks"); visible: sidebar.bookmarks.length > 0 }
            Repeater {
                model: sidebar.bookmarks
                Place {}
            }

            Section { text: Texts.tr("Devices"); visible: sidebar.devices.length > 0 }
            Repeater {
                model: sidebar.devices
                Place {}
            }

            Section { text: Texts.tr("Locations") }
            Place { modelData: ({ name: Texts.tr("Computer"), path: "/", icon: "computer" }) }
            Place { modelData: ({ name: Texts.tr("Trash"), path: sidebar.files.trashPath, icon: "user-trash" }) }
        }
    }

    component Section: Label {
        Layout.fillWidth: true
        Layout.topMargin: 12
        Layout.leftMargin: 18
        Layout.bottomMargin: 3
        color: sidebar.theme.muted
        font.family: sidebar.theme.font
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }

    component Place: ItemDelegate {
        id: place
        required property var modelData
        readonly property bool current: sidebar.files.path === modelData.path
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        implicitHeight: 30
        leftPadding: 10
        text: modelData.name
        Accessible.name: text
        onClicked: sidebar.files.navigate(modelData.path, false)

        contentItem: RowLayout {
            spacing: 8
            // WhiteSur's small place icons are dark gray, made for light
            // sidebars; paint them in the accent color like Finder does.
            IconImage {
                implicitSize: 16
                source: Quickshell.iconPath(place.modelData.icon, "folder")
                layer.enabled: true
                layer.effect: MultiEffect {
                    brightness: 1
                    colorization: 1
                    colorizationColor: sidebar.theme.accent
                }
            }
            Label {
                Layout.fillWidth: true
                text: place.text
                elide: Text.ElideRight
                color: sidebar.theme.text
                font.family: sidebar.theme.font
                font.pixelSize: 13
                font.weight: place.current ? Font.DemiBold : Font.Normal
            }
        }
        background: Rectangle {
            radius: 8
            color: place.current ? sidebar.theme.raised
                : place.hovered ? "#14ffffff" : "transparent"
        }
    }
}
