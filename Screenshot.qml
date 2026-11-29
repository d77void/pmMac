// Screenshots the macOS way. Mod+Shift+5 shows a toolbar to capture the
// screen, the focused window, or a selection, optionally after a timer.
// After any screenshot, a thumbnail sits in the bottom-right corner for a
// few seconds; click it to open the picture. Niri does the capturing,
// saves the file, and copies it to the clipboard.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

Scope {
    id: shot

    required property var screen
    required property var compositor
    required property var theme

    property bool toolbarOpen: false
    property int delay: 0          // seconds before capturing
    property bool showPointer: false
    property int countdown: 0
    property string pending: ""
    property string lastPath: ""
    property bool thumbHovered: false

    function toggleToolbar(): void {
        toolbarOpen = !toolbarOpen
    }

    function capture(kind: string): void {
        toolbarOpen = false
        pending = kind
        countdown = delay
        // Give the toolbar a moment to leave the screen before capturing.
        startTimer.interval = delay > 0 ? 1000 : 250
        startTimer.restart()
    }

    function run(kind: string): void {
        const pointer = showPointer ? "true" : "false"
        if (kind === "screen")
            compositor.action("screenshot-screen", "--show-pointer", pointer)
        else if (kind === "window")
            compositor.action("screenshot-window")
        else
            compositor.action("screenshot", "--show-pointer", pointer)
    }

    Timer {
        id: startTimer
        repeat: true
        onTriggered: {
            if (shot.countdown > 1) {
                shot.countdown--
                return
            }
            stop()
            shot.countdown = 0
            // Let the countdown bubble disappear before capturing.
            runTimer.restart()
        }
    }

    Timer {
        id: runTimer
        interval: 150
        onTriggered: shot.run(shot.pending)
    }

    Connections {
        target: shot.compositor
        function onScreenshotCaptured(path) {
            if (path) {
                shot.lastPath = ""
                shot.lastPath = path
                thumbTimer.restart()
            }
        }
    }

    Timer {
        id: thumbTimer
        interval: 5000
        running: false
        onTriggered: {
            if (!shot.thumbHovered)
                shot.lastPath = ""
            else
                restart()
        }
    }

    // ── Toolbar ──────────────────────────────────────────
    LazyLoader {
        active: shot.toolbarOpen

        PanelWindow {
            id: bar
            screen: shot.screen
            anchors.bottom: true
            margins.bottom: 110
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: row.implicitWidth + 20
            implicitHeight: 64
            color: "transparent"
            WlrLayershell.namespace: "pmmac-screenshot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            BackgroundEffect.blurRegion: shot.theme.blur ? barRegion : null
            Region { id: barRegion; item: pane; radius: pane.radius }

            Shortcut {
                sequence: "Escape"
                onActivated: shot.toolbarOpen = false
            }
            Shortcut {
                sequences: ["Return", "Enter"]
                onActivated: shot.capture("area")
            }

            GlassPane {
                id: pane
                anchors.fill: parent
                radius: 18
                theme: shot.theme

                RowLayout {
                    id: row
                    anchors.centerIn: parent
                    spacing: 4

                    ToolbarButton { glyph: "×"; label: ""; tip: Texts.tr("Cancel"); onClicked: shot.toolbarOpen = false }
                    Separator {}
                    ToolbarButton { glyph: "▭"; label: Texts.tr("Screen"); tip: Texts.tr("Capture Entire Screen"); onClicked: shot.capture("screen") }
                    ToolbarButton { glyph: "❐"; label: Texts.tr("Window"); tip: Texts.tr("Capture Selected Window"); onClicked: shot.capture("window") }
                    ToolbarButton { glyph: "⬚"; label: Texts.tr("Selection"); tip: Texts.tr("Capture Selected Portion"); onClicked: shot.capture("area") }
                    Separator {}
                    ToolbarButton {
                        glyph: "⏱"
                        label: shot.delay ? Texts.tr("%1 s").arg(shot.delay) : Texts.tr("No Timer")
                        tip: Texts.tr("Timer")
                        onClicked: shot.delay = shot.delay === 0 ? 5 : shot.delay === 5 ? 10 : 0
                    }
                    ToolbarButton {
                        glyph: "➚"
                        label: Texts.tr("Pointer")
                        tip: Texts.tr("Show Mouse Pointer")
                        checked: shot.showPointer
                        onClicked: shot.showPointer = !shot.showPointer
                    }
                }
            }
        }
    }

    // ── Countdown ────────────────────────────────────────
    LazyLoader {
        active: shot.countdown > 0 && startTimer.running

        PanelWindow {
            screen: shot.screen
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 96
            implicitHeight: 96
            color: "transparent"
            WlrLayershell.namespace: "pmmac-screenshot-countdown"
            WlrLayershell.layer: WlrLayer.Overlay
            mask: Region {}

            GlassPane {
                anchors.fill: parent
                radius: 48
                theme: shot.theme
                Label {
                    anchors.centerIn: parent
                    text: shot.countdown
                    color: shot.theme.text
                    font.family: shot.theme.font
                    font.pixelSize: 40
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    // ── Thumbnail ────────────────────────────────────────
    LazyLoader {
        active: shot.lastPath !== ""

        PanelWindow {
            screen: shot.screen
            anchors { bottom: true; right: true }
            margins { bottom: 24; right: 24 }
            exclusionMode: ExclusionMode.Ignore
            implicitWidth: 220
            implicitHeight: thumb.implicitHeight > 0 ? Math.min(180, 220 * thumb.implicitHeight / Math.max(1, thumb.implicitWidth)) : 124
            color: "transparent"
            WlrLayershell.namespace: "pmmac-screenshot-thumbnail"
            WlrLayershell.layer: WlrLayer.Overlay

            ClippingRectangle {
                anchors.fill: parent
                radius: 10
                color: shot.theme.glassBase(1)
                border.color: shot.theme.outline
                border.width: 1

                Image {
                    id: thumb
                    anchors.fill: parent
                    source: shot.lastPath ? "file://" + shot.lastPath : ""
                    sourceSize.width: 440
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
            }

            HoverHandler { onHoveredChanged: shot.thumbHovered = hovered }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                Accessible.role: Accessible.Button
                Accessible.name: Texts.tr("Open Screenshot")
                onClicked: mouse => {
                    if (mouse.button === Qt.LeftButton)
                        Quickshell.execDetached(["xdg-open", shot.lastPath])
                    shot.lastPath = ""
                }
            }
        }
    }

    component Separator: Rectangle {
        implicitWidth: 1
        implicitHeight: 34
        Layout.leftMargin: 4
        Layout.rightMargin: 4
        color: "#24ffffff"
    }

    component ToolbarButton: Button {
        id: button
        property string glyph
        property string label
        property string tip
        checkable: false
        implicitWidth: label ? Math.max(60, labelText.implicitWidth + 16) : 34
        implicitHeight: 48
        padding: 0
        Accessible.name: tip
        WindowToolTip {
            visible: button.hovered
            text: button.tip
        }
        contentItem: ColumnLayout {
            spacing: 2
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: button.glyph
                color: shot.theme.text
                font.pixelSize: button.label ? 18 : 16
            }
            Label {
                id: labelText
                Layout.alignment: Qt.AlignHCenter
                visible: button.label !== ""
                text: button.label
                color: shot.theme.muted
                font.family: shot.theme.font
                font.pixelSize: 10
            }
        }
        background: Rectangle {
            radius: 10
            color: button.checked ? shot.theme.withAlpha(shot.theme.accent, 0.3)
                : button.hovered || button.down ? "#26ffffff" : "transparent"
        }
    }
}
