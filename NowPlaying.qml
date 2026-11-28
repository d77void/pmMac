// Now Playing for Control Center: cover art, title and artist, the
// playback buttons, and a progress bar you can drag when the player
// allows seeking. Works with any MPRIS player.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets

Rectangle {
    id: card

    required property var player
    required property var theme
    readonly property bool hasLength: (player?.lengthSupported ?? false) && player.length > 0

    implicitHeight: layout.implicitHeight + 20
    radius: 16
    color: theme.raised
    border.color: "#12ffffff"
    Accessible.role: Accessible.Grouping
    Accessible.name: Texts.tr("Now Playing") + ": " + (player?.trackTitle ?? "")

    function time(seconds: real): string {
        const total = Math.max(0, Math.floor(seconds))
        const minutes = Math.floor(total / 60)
        const rest = total % 60
        return minutes + ":" + (rest < 10 ? "0" : "") + rest
    }

    // MPRIS only reports position when asked, so ask once a second while playing.
    Timer {
        interval: 1000
        repeat: true
        running: card.visible && (card.player?.isPlaying ?? false)
        onTriggered: card.player.positionChanged()
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            // Cover art; a click brings the player's window forward.
            ClippingRectangle {
                implicitWidth: 52
                implicitHeight: 52
                radius: 10
                color: card.theme.withAlpha(card.theme.accent, 0.25)

                Image {
                    anchors.fill: parent
                    source: card.player?.trackArtUrl ?? ""
                    sourceSize: Qt.size(104, 104)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }
                Label {
                    anchors.centerIn: parent
                    visible: !(card.player?.trackArtUrl)
                    text: "♪"
                    color: card.theme.text
                    font.pixelSize: 22
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: card.player?.canRaise ?? false
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: card.player.raise()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: card.player?.trackTitle || card.player?.identity || Texts.tr("Not Playing")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: card.theme.text
                    font.family: card.theme.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: [card.player?.trackArtist, card.player?.identity].filter(Boolean).join(" · ")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: card.theme.muted
                    font.family: card.theme.font
                    font.pixelSize: 12
                }
            }

            MediaButton {
                glyph: "⏮"
                tip: Texts.tr("Previous")
                enabled: card.player?.canGoPrevious ?? false
                onClicked: card.player.previous()
            }
            MediaButton {
                glyph: card.player?.isPlaying ? "⏸" : "▶"
                tip: card.player?.isPlaying ? Texts.tr("Pause") : Texts.tr("Play")
                large: true
                enabled: card.player?.canTogglePlaying ?? false
                onClicked: card.player.togglePlaying()
            }
            MediaButton {
                glyph: "⏭"
                tip: Texts.tr("Next")
                enabled: card.player?.canGoNext ?? false
                onClicked: card.player.next()
            }
        }

        // Progress
        RowLayout {
            Layout.fillWidth: true
            visible: card.hasLength
            spacing: 8

            Label {
                text: card.time(card.player?.position ?? 0)
                color: card.theme.muted
                font.family: card.theme.font
                font.pixelSize: 10
            }
            Slider {
                id: progress
                Layout.fillWidth: true
                implicitHeight: 14
                padding: 0
                from: 0
                to: card.hasLength ? card.player.length : 1
                enabled: card.player?.canSeek ?? false
                // Follows playback, except while you drag.
                Binding on value {
                    value: card.player?.position ?? 0
                    when: !progress.pressed
                }
                onPressedChanged: {
                    if (!pressed && card.player?.canSeek)
                        card.player.position = value
                }
                Accessible.name: Texts.tr("Playback position")

                background: Rectangle {
                    x: progress.leftPadding
                    y: (progress.height - height) / 2
                    width: progress.availableWidth
                    height: 4
                    radius: 2
                    color: "#26ffffff"

                    Rectangle {
                        width: parent.width * progress.visualPosition
                        height: parent.height
                        radius: parent.radius
                        color: card.theme.text
                        opacity: 0.85
                    }
                }
                handle: Rectangle {
                    x: progress.leftPadding + progress.visualPosition * (progress.availableWidth - width)
                    y: (progress.height - height) / 2
                    width: 10
                    height: 10
                    radius: 5
                    color: card.theme.text
                    visible: progress.enabled && (progress.hovered || progress.pressed)
                }
            }
            Label {
                text: card.time(card.player?.length ?? 0)
                color: card.theme.muted
                font.family: card.theme.font
                font.pixelSize: 10
            }
        }
    }

    component MediaButton: Button {
        id: button
        property string glyph
        property string tip
        property bool large: false
        implicitWidth: large ? 34 : 28
        implicitHeight: large ? 34 : 28
        padding: 0
        Accessible.name: tip
        ToolTip.visible: hovered
        ToolTip.delay: 700
        ToolTip.text: tip
        contentItem: Label {
            text: button.glyph
            color: button.enabled ? card.theme.text : card.theme.muted
            opacity: button.enabled ? 1 : 0.45
            font.pixelSize: button.large ? 17 : 13
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: button.hovered || button.down ? "#26ffffff" : "transparent"
        }
    }
}
