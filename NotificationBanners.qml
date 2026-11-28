// Notification banners in the top-right corner, below the bar. Each one
// leaves after its timeout, which pauses while the pointer is over it.
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: banners

    required property var service
    required property var theme

    anchors { top: true; right: true }
    margins { top: 4; right: 4 }
    exclusionMode: ExclusionMode.Normal
    implicitWidth: 376
    implicitHeight: Math.max(1, column.implicitHeight + 16)
    color: "transparent"
    WlrLayershell.namespace: "pmmac-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    BackgroundEffect.blurRegion: theme.blur ? blur : null
    mask: Region { item: column }

    // One blur region per banner, so the gaps between them stay clear.
    Region {
        id: blur
        regions: cardRegions.instances
    }
    Variants {
        id: cardRegions
        model: banners.service.banners
        Region {
            required property var modelData
            item: {
                repeater.count // re-read when the Repeater adds or removes a card
                return repeater.itemAt(banners.service.banners.indexOf(modelData))
            }
            radius: 18
        }
    }

    Column {
        id: column
        x: 8
        y: 8
        width: parent.width - 16
        spacing: 8

        Repeater {
            id: repeater
            // Keeps existing banners (and their timers) when a new one arrives.
            model: ScriptModel { values: banners.service.banners }

            NotificationCard {
                id: card
                required property var modelData
                width: column.width
                notification: modelData
                service: banners.service
                theme: banners.theme
                banner: true

                // Slide in from the right.
                property bool shown: false
                opacity: shown ? 1 : 0
                transform: Translate {
                    x: card.shown ? 0 : 40
                    Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                }
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Component.onCompleted: Qt.callLater(() => shown = true)

                Timer {
                    interval: banners.service.timeout(card.modelData)
                    running: interval > 0 && !card.hovered
                    onTriggered: banners.service.hideBanner(card.modelData)
                }

            }
        }
    }
}
