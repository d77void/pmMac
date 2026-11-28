// Audio and video for Quick Look. Kept in its own file and loaded on
// demand, so pmMac Files still works when QtMultimedia isn't installed.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtMultimedia

Item {
    id: media

    property var theme
    property url source
    property bool audioOnly: false

    function time(ms: real): string {
        const total = Math.max(0, Math.floor(ms / 1000))
        const minutes = Math.floor(total / 60)
        const rest = total % 60
        return minutes + ":" + (rest < 10 ? "0" : "") + rest
    }

    MediaPlayer {
        id: player
        source: media.source
        videoOutput: video
        audioOutput: AudioOutput {}
        // Play right away, as Quick Look does.
        onSourceChanged: play()
        Component.onCompleted: play()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            VideoOutput {
                id: video
                anchors.fill: parent
                visible: !media.audioOnly
                fillMode: VideoOutput.PreserveAspectFit
            }
            Label {
                anchors.centerIn: parent
                visible: media.audioOnly
                text: "♪"
                color: media.theme?.text ?? "white"
                font.pixelSize: 96
                opacity: 0.6
            }
            MouseArea {
                anchors.fill: parent
                onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Button {
                id: playButton
                implicitWidth: 30
                implicitHeight: 30
                padding: 0
                focusPolicy: Qt.NoFocus
                Accessible.name: player.playbackState === MediaPlayer.PlayingState ? Texts.tr("Pause") : Texts.tr("Play")
                onClicked: player.playbackState === MediaPlayer.PlayingState ? player.pause() : player.play()
                contentItem: Label {
                    text: player.playbackState === MediaPlayer.PlayingState ? "⏸" : "▶"
                    color: media.theme?.text ?? "white"
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 15
                    color: playButton.hovered ? "#40e2eaff" : (media.theme?.raised ?? "#30ffffff")
                }
            }
            Label {
                text: media.time(player.position)
                color: media.theme?.muted ?? "white"
                font.pixelSize: 11
            }
            Slider {
                id: seek
                Layout.fillWidth: true
                focusPolicy: Qt.NoFocus
                from: 0
                to: Math.max(1, player.duration)
                enabled: player.seekable
                onMoved: player.position = value
                Binding on value {
                    value: player.position
                    when: !seek.pressed
                }
            }
            Label {
                text: media.time(player.duration)
                color: media.theme?.muted ?? "white"
                font.pixelSize: 11
            }
        }
    }
}
