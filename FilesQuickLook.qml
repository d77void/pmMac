// Quick Look for pmMac Files: Space previews the focused item without
// opening an app. Arrow keys keep moving through the folder while it is
// open, Space or Escape closes it. Images, text and code, PDFs (first
// page, with pdftoppm), audio and video (with QtMultimedia), and folders
// get a preview; anything else shows its icon and details.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

Item {
    id: look

    required property var theme
    required property var files
    required property var ops
    required property var entry
    required property var view
    property bool open: false
    signal closeRequested()

    readonly property string kind: !entry ? "" : entry.isDir ? "folder"
        : view.kinds.image.includes(entry.suffix) ? "image"
        : view.kinds.pdf.includes(entry.suffix) ? "pdf"
        : view.kinds.video.includes(entry.suffix) ? "video"
        : view.kinds.audio.includes(entry.suffix) ? "audio"
        : textSuffixes.includes(entry.suffix) || (entry.suffix === "" && entry.size < 256 * 1024) ? "text"
        : "other"
    readonly property var textSuffixes: ["txt", "md", "markdown", "log", "conf", "cfg", "ini", "json", "yml", "yaml",
        "toml", "kdl", "qml", "js", "ts", "py", "sh", "bash", "zsh", "fish", "c", "h", "cpp", "hpp", "rs", "go",
        "lua", "nix", "css", "scss", "html", "htm", "xml", "csv", "tsv", "desktop", "service", "rst", "tex",
        "java", "kt", "rb", "php", "sql", "diff", "patch", "srt", "vtt", "env", "properties", "gitignore"]
    readonly property int textLimit: 512 * 1024
    readonly property string cacheDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/pmmac-quicklook"
    property string pdfImage: ""

    visible: open && !!entry
    onEntryChanged: pdfImage = ""
    onKindChanged: renderPdf()
    onVisibleChanged: renderPdf()

    function close(): void {
        closeRequested()
    }

    // First page of a PDF as an image, cached for this session.
    function renderPdf(): void {
        if (!visible || kind !== "pdf")
            return
        let hash = 0
        for (const c of entry.path + entry.modified)
            hash = (hash * 31 + c.charCodeAt(0)) | 0
        const prefix = cacheDir + "/" + (hash >>> 0).toString(16)
        pdf.target = entry.path
        pdf.output = prefix + ".png"
        pdf.exec(["sh", "-c", 'mkdir -p "$1" && [ -s "$3.png" ] || pdftoppm -png -r 110 -f 1 -l 1 -singlefile -- "$2" "$3"',
            "sh", cacheDir, entry.path, prefix])
    }

    Process {
        id: pdf
        property string target: ""
        property string output: ""
        onExited: code => {
            if (code === 0 && look.entry?.path === target)
                look.pdfImage = "file://" + output
        }
    }

    FileView {
        id: textFile
        path: look.visible && look.kind === "text" && look.entry.size <= look.textLimit ? look.entry.path : ""
        printErrors: false
    }

    FolderListModel {
        id: folderCount
        folder: look.visible && look.kind === "folder" ? look.files.fileUrl(look.entry.path) : ""
        showHidden: look.files.showHidden
    }

    // Dim the window; a click outside the preview closes it.
    Rectangle {
        anchors.fill: parent
        color: "#66000000"
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: look.close()
        }
    }

    Rectangle {
        id: sheet
        anchors.centerIn: parent
        width: Math.min(parent.width - 60, 820)
        height: Math.min(parent.height - 50, 620)
        radius: 16
        color: look.theme.glassBase(Math.min(1, look.theme.opacity + 0.24))
        border.color: look.theme.outline

        // Swallow clicks so they don't close the preview.
        MouseArea { anchors.fill: parent }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            // Header: close, name, open in the default app.
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                HeaderButton {
                    text: "×"
                    tip: Texts.tr("Close")
                    onClicked: look.close()
                }
                IconImage {
                    implicitSize: 18
                    source: look.entry ? Quickshell.iconPath(look.view.iconName(look.entry), "text-x-generic") : ""
                }
                Label {
                    Layout.fillWidth: true
                    text: look.entry?.name ?? ""
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                    color: look.theme.text
                    font.family: look.theme.font
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                HeaderButton {
                    text: look.kind === "folder" ? Texts.tr("Open") : Texts.tr("Open with Default App")
                    tip: text
                    onClicked: {
                        const target = look.entry
                        look.close()
                        look.files.activate(target)
                    }
                }
            }

            // Preview
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Image {
                    anchors.fill: parent
                    visible: look.kind === "image" && status === Image.Ready && !animated.visible
                    source: look.visible && look.kind === "image" && look.entry.suffix !== "gif" ? look.entry.url : ""
                    sourceSize: Qt.size(Math.min(2400, width * 2), Math.min(2400, height * 2))
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    autoTransform: true
                }
                AnimatedImage {
                    id: animated
                    anchors.fill: parent
                    visible: look.kind === "image" && look.entry?.suffix === "gif" && status === Image.Ready
                    source: look.visible && look.kind === "image" && look.entry.suffix === "gif" ? look.entry.url : ""
                    fillMode: Image.PreserveAspectFit
                    playing: visible
                }

                Image {
                    anchors.fill: parent
                    visible: look.kind === "pdf" && status === Image.Ready
                    source: look.kind === "pdf" ? look.pdfImage : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }

                ScrollView {
                    anchors.fill: parent
                    visible: look.kind === "text" && look.entry.size <= look.textLimit && !binaryText
                    readonly property bool binaryText: textFile.text().includes("\u0000")
                    clip: true

                    TextArea {
                        // Keep the keyboard on the file list, so Space and Escape still close.
                        activeFocusOnPress: false
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        textFormat: TextEdit.PlainText
                        text: textFile.text()
                        color: look.theme.text
                        selectionColor: look.theme.accent
                        font.family: "monospace"
                        font.pixelSize: 12
                        background: Rectangle {
                            radius: 10
                            color: "#33000000"
                        }
                    }
                }

                Loader {
                    id: media
                    anchors.fill: parent
                    active: look.visible && (look.kind === "video" || look.kind === "audio")
                    source: "FilesQuickLookMedia.qml"
                    onLoaded: {
                        item.theme = Qt.binding(() => look.theme)
                        item.source = Qt.binding(() => look.entry?.url ?? "")
                        item.audioOnly = Qt.binding(() => look.kind === "audio")
                    }
                }

                // Everything without a preview: a large icon and details.
                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width, 420)
                    spacing: 10
                    visible: look.kind === "folder" || look.kind === "other"
                        || (look.kind === "text" && (look.entry.size > look.textLimit))
                        || (look.kind === "pdf" && look.pdfImage === "" && !pdf.running)
                        || ((look.kind === "video" || look.kind === "audio") && media.status === Loader.Error)

                    IconImage {
                        Layout.alignment: Qt.AlignHCenter
                        implicitSize: 128
                        source: look.entry ? Quickshell.iconPath(look.view.iconName(look.entry), "text-x-generic") : ""
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: look.entry?.name ?? ""
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        color: look.theme.text
                        font.family: look.theme.font
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        visible: look.kind === "folder"
                        text: folderCount.count === 1 ? Texts.tr("1 item") : Texts.tr("%1 items").arg(folderCount.count)
                        color: look.theme.muted
                        font.family: look.theme.font
                    }
                }

                BusyIndicator {
                    anchors.centerIn: parent
                    running: pdf.running
                    visible: running
                }
            }

            // Details
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: !look.entry ? "" : [look.entry.isDir ? "" : look.view.formatSize(look.entry.size),
                    Texts.tr("Modified %1").arg(look.view.formatDate(look.entry.modified))].filter(Boolean).join("  ·  ")
                elide: Text.ElideRight
                color: look.theme.muted
                font.family: look.theme.font
                font.pixelSize: 12
            }
        }
    }

    component HeaderButton: Button {
        id: button
        property string tip
        horizontalPadding: text.length > 1 ? 12 : 0
        implicitWidth: text.length > 1 ? implicitContentWidth + 24 : 26
        implicitHeight: 26
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        contentItem: Label {
            text: button.text
            color: look.theme.text
            font.family: look.theme.font
            font.pixelSize: button.text.length > 1 ? 12 : 16
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: button.hovered || button.down ? "#40e2eaff" : look.theme.raised
            border.color: "#16ffffff"
        }
    }
}
