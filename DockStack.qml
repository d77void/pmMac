// A Dock stack, as on macOS: a folder's newest items in a grid that opens
// above the Dock. Click an item to open it; "Open in Files" shows the
// whole folder. Escape or another click on the stack closes it.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets

GlassPane {
    id: stack

    required property string path
    signal done()

    readonly property string name: path.slice(path.lastIndexOf("/") + 1)
    readonly property var images: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif"]

    radius: 22
    implicitHeight: layout.implicitHeight + 24
    focus: visible
    Keys.onEscapePressed: done()

    function iconFor(suffix: string, isDir: bool): string {
        if (isDir) return "folder"
        if (images.includes(suffix)) return "image-x-generic"
        if (["mp3", "flac", "ogg", "opus", "wav", "m4a"].includes(suffix)) return "audio-x-generic"
        if (["mp4", "mkv", "webm", "mov", "avi"].includes(suffix)) return "video-x-generic"
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar", "tgz"].includes(suffix)) return "package-x-generic"
        if (suffix === "pdf") return "application-pdf"
        if (["deb", "rpm", "appimage", "flatpakref"].includes(suffix)) return "application-x-executable"
        return "text-x-generic"
    }

    // Newest first, like a stack sorted by Date Added.
    FolderListModel {
        id: folder
        folder: "file://" + stack.path.split("/").map(encodeURIComponent).join("/")
        sortField: FolderListModel.Time
        showDirsFirst: false
        showHidden: false
        showDotAndDotDot: false
    }
    // FolderListModel doesn't signal count changes when it sorts by time, so
    // emptiness comes from the grid, which follows the model's resets.
    readonly property bool empty: folder.status === FolderListModel.Ready && grid.count === 0

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            Label {
                Layout.fillWidth: true
                leftPadding: 4
                text: stack.name
                elide: Text.ElideRight
                color: stack.theme.text
                font.family: stack.theme.font
                font.pixelSize: 14
                font.weight: Font.DemiBold
            }
            Button {
                id: openFolder
                text: Texts.tr("Open in Files")
                horizontalPadding: 11
                verticalPadding: 4
                onClicked: {
                    Quickshell.execDetached(["pmmac", "files", stack.path])
                    stack.done()
                }
                contentItem: Label {
                    text: openFolder.text
                    color: stack.theme.text
                    font.family: stack.theme.font
                    font.pixelSize: 12
                }
                background: Rectangle {
                    radius: height / 2
                    color: openFolder.hovered || openFolder.down ? "#40e2eaff" : stack.theme.raised
                    border.color: "#16ffffff"
                }
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.preferredHeight: 60
            visible: stack.empty
            text: Texts.tr("This folder is empty")
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: stack.theme.muted
            font.family: stack.theme.font
        }

        GridView {
            id: grid
            Layout.fillWidth: true
            visible: grid.count > 0
            // Up to three rows; scroll for older items.
            Layout.preferredHeight: Math.min(3, Math.ceil(count / Math.max(1, Math.floor(width / cellWidth)))) * cellHeight
            cellWidth: 96
            cellHeight: 100
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: folder
            ScrollBar.vertical: ScrollBar {}

            delegate: Item {
                id: cell
                required property string fileName
                required property string filePath
                required property url fileUrl
                required property string fileSuffix
                required property bool fileIsDir
                required property var fileSize
                readonly property string suffix: fileSuffix.toLowerCase()
                width: grid.cellWidth
                height: grid.cellHeight
                Accessible.role: Accessible.Button
                Accessible.name: fileName

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: 10
                    color: cellMouse.containsMouse ? stack.theme.raised : "transparent"
                }
                IconImage {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8
                    implicitSize: 48
                    visible: thumb.status !== Image.Ready
                    source: Quickshell.iconPath(stack.iconFor(cell.suffix, cell.fileIsDir), "text-x-generic")
                }
                Image {
                    id: thumb
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 8
                    width: 52
                    height: 48
                    visible: status === Image.Ready
                    source: !cell.fileIsDir && stack.images.includes(cell.suffix) && cell.fileSize < 20000000 ? cell.fileUrl : ""
                    sourceSize: Qt.size(104, 96)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 62
                    width: parent.width - 10
                    horizontalAlignment: Text.AlignHCenter
                    text: cell.fileName
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideMiddle
                    color: stack.theme.text
                    font.family: stack.theme.font
                    font.pixelSize: 11
                }
                MouseArea {
                    id: cellMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", cell.filePath])
                        stack.done()
                    }
                }
            }
        }
    }
}
