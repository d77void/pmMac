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
    required property var ops

    readonly property string home: Quickshell.env("HOME")
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    property var drives: []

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

    // Removable and hot-plugged drives, mounted or not, from lsblk.
    // Clicking one that isn't mounted mounts it through udisks.
    readonly property var devices: drives.map(drive => ({
        name: drive.label || drive.path.slice(drive.path.lastIndexOf("/") + 1),
        path: drive.mountpoint || "",
        device: drive.path,
        disk: drive.disk,
        icon: drive.rm ? "drive-removable-media" : "drive-harddisk"
    }))

    function refreshDrives(): void {
        if (!lsblk.running)
            lsblk.exec(["lsblk", "--json", "-o", "PATH,PKNAME,LABEL,FSTYPE,MOUNTPOINT,RM,HOTPLUG,TYPE"])
    }

    function openDevice(place): void {
        if (place.path)
            files.navigate(place.path, false)
        else
            ops.mount(place.device)
    }

    function eject(place): void {
        if (files.path === place.path || files.path.startsWith(place.path + "/"))
            files.navigate(files.home, false)
        ops.eject(place.device, place.disk ? "/dev/" + place.disk : "")
    }

    Component.onCompleted: refreshDrives()

    Connections {
        target: sidebar.ops
        function onDevicesChanged() { sidebar.refreshDrives() }
        function onMounted(device, mountPoint) { sidebar.files.navigate(mountPoint, false) }
    }

    Process {
        id: lsblk
        stdout: StdioCollector {
            onStreamFinished: {
                let devices = []
                try {
                    devices = JSON.parse(text).blockdevices ?? []
                } catch (error) {}
                const ignored = ["swap", "crypto_LUKS", "LVM2_member", "linux_raid_member", "zfs_member"]
                sidebar.drives = devices.filter(d => (d.rm || d.hotplug) && d.fstype && !ignored.includes(d.fstype)
                    && (d.type === "part" || d.type === "disk")
                    && (!d.mountpoint || d.mountpoint.startsWith("/run/media/") || d.mountpoint.startsWith("/media/")))
                    .map(d => ({ path: d.path, disk: d.pkname || "", label: d.label || "", mountpoint: d.mountpoint || "", rm: d.rm }))
            }
        }
    }

    // Plugging or unplugging a drive changes the list.
    Process {
        running: true
        command: ["udevadm", "monitor", "--udev", "--subsystem-match=block"]
        stdout: SplitParser { onRead: driveRefresh.restart() }
    }

    Timer {
        id: driveRefresh
        interval: 700
        onTriggered: sidebar.refreshDrives()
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
                Place {
                    id: drive
                    rightPadding: 30
                    onClicked: { if (!modelData.path) sidebar.openDevice(modelData) }
                    opacity: modelData.path ? 1 : 0.75

                    ToolButton {
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        visible: drive.modelData.path !== ""
                        width: 24
                        height: 24
                        text: "⏏"
                        font.pixelSize: 13
                        ToolTip.visible: hovered
                        ToolTip.text: Texts.tr("Eject")
                        onClicked: sidebar.eject(drive.modelData)
                        contentItem: Label {
                            text: parent.text
                            color: sidebar.theme.muted
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: 6
                            color: parent.hovered ? sidebar.theme.raised : "transparent"
                        }
                    }
                }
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
        // Unmounted drives have no path yet; openDevice() mounts them.
        onClicked: { if (modelData.path) sidebar.files.navigate(modelData.path, false) }

        contentItem: RowLayout {
            spacing: 8
            // Symbolic icons are single-color shapes, so painting them in
            // the accent color works like Finder's sidebar. The full-color
            // icons would turn into blobs.
            IconImage {
                implicitSize: 16
                source: Quickshell.iconPath(place.modelData.icon + "-symbolic", place.modelData.icon)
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
            color: placeDrop.containsDrag ? sidebar.theme.withAlpha(sidebar.theme.accent, 0.28)
                : place.current ? sidebar.theme.raised
                : place.hovered ? "#14ffffff" : "transparent"
        }

        // Drop files on a place to move or copy them there.
        DropArea {
            id: placeDrop
            anchors.fill: parent
            enabled: place.modelData.path !== ""
            keys: ["text/uri-list"]
            onDropped: drop => {
                sidebar.files.dropInto(drop.urls, place.modelData.path, drop.proposedAction)
                drop.accept(Qt.CopyAction)
            }
        }
    }
}
