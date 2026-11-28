// Hot Corners, as on macOS: rest the pointer in a screen corner to run an
// action. Each corner is a tiny surface above everything else; the action
// fires after a short pause, so passing through a corner does nothing.
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: corners

    required property var screen
    required property var actions
    signal triggered(string action)

    Variants {
        model: [
            { name: "topLeft", top: true, left: true },
            { name: "topRight", top: true, left: false },
            { name: "bottomLeft", top: false, left: true },
            { name: "bottomRight", top: false, left: false }
        ].filter(corner => !!corners.actions[corner.name])

        PanelWindow {
            id: corner
            required property var modelData
            screen: corners.screen
            anchors {
                top: corner.modelData.top
                bottom: !corner.modelData.top
                left: corner.modelData.left
                right: !corner.modelData.left
            }
            implicitWidth: 2
            implicitHeight: 2
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "pmmac-hot-corner"
            WlrLayershell.layer: WlrLayer.Overlay

            HoverHandler {
                id: hover
            }

            Timer {
                interval: 280
                running: hover.hovered
                onTriggered: corners.triggered(corners.actions[corner.modelData.name])
            }
        }
    }
}
