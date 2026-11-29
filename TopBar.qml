import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Quickshell.Wayland

PanelWindow {
    id: bar

    required property var ui
    required property var controls
    required property var assistant
    required property var notifications
    required property var theme
    required property string applicationName
    readonly property string clockMode: clockFile.text().trim()
    readonly property bool twelveHourClock: clockMode === "12"
        || (clockMode !== "24" && /AP|ap/.test(Texts.dateLocale.timeFormat(Locale.ShortFormat)))

    anchors { top: true; left: true; right: true }
    implicitHeight: 39
    color: "transparent"
    WlrLayershell.namespace: "pmmac-bar"
    BackgroundEffect.blurRegion: theme.blur ? barRegion : null

    Region {
        id: barRegion
        item: appIsland
        radius: appIsland.radius
        Region { item: statusIsland; radius: statusIsland.radius }
    }
    mask: Region {
        item: appIsland
        radius: appIsland.radius
        Region { item: statusIsland; radius: statusIsland.radius }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    FileView {
        id: clockFile
        path: Quickshell.statePath("clock-format")
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save clock format:", error)
    }

    GlassPane {
        id: appIsland
        anchors { top: parent.top; left: parent.left; topMargin: 5; leftMargin: 10 }
        height: 29
        width: Math.min(appItems.implicitWidth + 8, Math.max(80, bar.width - statusIsland.width - 30))
        radius: 14
        theme: bar.theme
        baseOpacity: theme.barOpacity

        RowLayout {
            id: appItems
            anchors.fill: parent
            anchors.margins: 3
            spacing: 4

            BarButton {
                Accessible.name: "pmMac · " + Texts.tr("Session")
                onClicked: bar.ui.togglePopup("session")
                contentItem: Item {
                    implicitWidth: 17
                    implicitHeight: 15

                    Shape {
                        anchors.centerIn: parent
                        width: 17
                        height: 15

                        ShapePath {
                            strokeColor: bar.theme.text
                            strokeWidth: 2.3
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            startX: 2
                            startY: 12.5
                            PathLine { x: 5.3; y: 3.5 }
                            PathLine { x: 8.5; y: 8.1 }
                            PathLine { x: 11.7; y: 3.5 }
                            PathLine { x: 15; y: 12.5 }
                        }
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.rightMargin: 8
                visible: text !== ""
                text: bar.applicationName
                color: bar.theme.muted
                font.family: bar.theme.font
                font.pixelSize: 13
                elide: Text.ElideRight
            }
        }
    }

    GlassPane {
        id: statusIsland
        anchors { top: parent.top; right: parent.right; topMargin: 5; rightMargin: 10 }
        height: 29
        width: statusItems.implicitWidth + 8
        radius: 14
        theme: bar.theme
        baseOpacity: theme.barOpacity

        RowLayout {
            id: statusItems
            anchors.fill: parent
            anchors.margins: 3
            spacing: 2

            BarButton {
                text: Texts.tr("Overview")
                visible: bar.width > 535
                onClicked: bar.ui.overview()
            }
            BarButton { text: Texts.tr("Search"); onClicked: bar.ui.togglePopup("launcher") }
            BarButton { text: Texts.tr("Controls"); onClicked: bar.ui.togglePopup("dashboard") }
            // Background apps' icons (system tray), like the macOS menu bar extras.
            // Passive items stay hidden until they need attention.
            Repeater {
                model: ScriptModel {
                    values: SystemTray.items.values.filter(item => item.status !== Status.Passive)
                }
                TrayButton {}
            }

            Item {
                visible: bar.controls.networkKind !== ""
                implicitWidth: networkContents.implicitWidth
                Layout.fillHeight: true
                Layout.leftMargin: 4
                Layout.rightMargin: 2

                RowLayout {
                    id: networkContents
                    anchors.fill: parent
                    spacing: 4

                    NetworkIcon {}

                    Label {
                        text: bar.controls.networkKind === "wifi"
                            ? (bar.controls.wifiNetwork?.name || Texts.tr("Connected"))
                            : Texts.tr(bar.controls.networkKind === "wired" ? "Connected" : "Disconnected")
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        Layout.maximumWidth: 144
                        color: bar.theme.text
                        font.family: bar.theme.font
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    onClicked: bar.ui.togglePopup("network")
                }
            }
            VolumeStatus {
                visible: !!bar.controls.audio
                Layout.leftMargin: 4
                Layout.rightMargin: 2
            }
            RowLayout {
                visible: bar.controls.hasBattery
                spacing: 4
                Layout.leftMargin: 4
                Layout.rightMargin: 2
                Accessible.role: Accessible.StaticText
                Accessible.name: Texts.tr("Battery") + ", " + bar.controls.batteryPercent
                    + "%, " + bar.controls.batteryStatus

                Item {
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 12

                    Rectangle {
                        id: batteryCase
                        anchors.verticalCenter: parent.verticalCenter
                        width: 19
                        height: 11
                        radius: 3
                        color: "transparent"
                        border.color: bar.theme.muted

                        Rectangle {
                            x: 2
                            anchors.verticalCenter: parent.verticalCenter
                            height: 7
                            width: Math.round((batteryCase.width - 4) * bar.controls.batteryPercent / 100)
                            radius: 1
                            color: bar.controls.charging ? bar.theme.accent : bar.theme.text
                            opacity: bar.controls.charging ? 0.4 : 1
                        }

                        Shape {
                            visible: bar.controls.charging
                            anchors.centerIn: parent
                            width: 7
                            height: 10

                            ShapePath {
                                fillColor: bar.theme.text
                                strokeColor: "transparent"
                                startX: 4.2
                                startY: 0
                                PathLine { x: 0.7; y: 5.7 }
                                PathLine { x: 3.1; y: 5.7 }
                                PathLine { x: 2.7; y: 10 }
                                PathLine { x: 6.3; y: 4.1 }
                                PathLine { x: 3.9; y: 4.1 }
                                PathLine { x: 4.2; y: 0 }
                            }
                        }
                    }

                    Rectangle {
                        anchors.left: batteryCase.right
                        anchors.leftMargin: 1
                        anchors.verticalCenter: batteryCase.verticalCenter
                        width: 2
                        height: 5
                        radius: 1
                        color: bar.theme.muted
                    }
                }

                Label {
                    text: bar.controls.batteryPercent + "%"
                    color: bar.theme.text
                    font.family: bar.theme.font
                    font.pixelSize: 12
                }
            }

            // Do Not Disturb is on.
            Label {
                visible: bar.notifications.doNotDisturb
                Layout.leftMargin: 4
                text: "☾"
                color: bar.theme.text
                font.pixelSize: 13
                Accessible.role: Accessible.StaticText
                Accessible.name: Texts.tr("Do Not Disturb")
            }
            BarButton {
                id: clockButton
                readonly property string time: Texts.clock(clock.date, bar.clockMode)
                text: bar.width > 680 ? Texts.day(clock.date, true) + "  " + time : time
                Accessible.name: text + ". " + Texts.tr("Click for Notification Center, right-click to switch time format")
                // As on macOS, the date and time open Notification Center.
                onClicked: bar.ui.togglePopup("notifications")

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: clockFile.setText(bar.twelveHourClock ? "24" : "12")
                }

                // A dot for unread notifications.
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 1
                    anchors.top: parent.top
                    anchors.topMargin: 3
                    width: 6
                    height: 6
                    radius: 3
                    color: bar.theme.accent
                    visible: bar.notifications.unread > 0 && !bar.notifications.doNotDisturb
                    Accessible.role: Accessible.StaticText
                    Accessible.name: Texts.tr("%1 unread notifications").arg(bar.notifications.unread)
                }
            }

            Item {
                visible: bar.ui.cornerPreferences.enabled
                implicitWidth: 28
                Layout.fillHeight: true
                Accessible.role: Accessible.Button
                Accessible.name: Texts.tr("Hot Corners")
                Accessible.onPressAction: bar.ui.togglePopup("hotCorners")

                Shape {
                    anchors.centerIn: parent
                    width: 16
                    height: 20
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: bar.theme.accent
                        strokeWidth: 1.8
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        startX: 2
                        startY: 8
                        PathLine { x: 2; y: 6.5 }
                        PathQuad { x: 4; y: 4.5; controlX: 2; controlY: 4.5 }
                        PathLine { x: 6; y: 4.5 }

                        PathMove { x: 10; y: 4.5 }
                        PathLine { x: 12; y: 4.5 }
                        PathQuad { x: 14; y: 6.5; controlX: 14; controlY: 4.5 }
                        PathLine { x: 14; y: 8 }

                        PathMove { x: 2; y: 12 }
                        PathLine { x: 2; y: 13.5 }
                        PathQuad { x: 4; y: 15.5; controlX: 2; controlY: 15.5 }
                        PathLine { x: 6; y: 15.5 }

                        PathMove { x: 10; y: 15.5 }
                        PathLine { x: 12; y: 15.5 }
                        PathQuad { x: 14; y: 13.5; controlX: 14; controlY: 15.5 }
                        PathLine { x: 14; y: 12 }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.ui.togglePopup("hotCorners")
                }
            }

            // Right-most, where macOS places Siri.
            BarButton {
                id: assistantButton
                horizontalPadding: 6
                Accessible.name: Texts.tr("Assistant")
                onClicked: bar.ui.togglePopup("assistant")
                contentItem: Item {
                    implicitWidth: 20
                    implicitHeight: 20

                    AssistantOrb {
                        anchors.centerIn: parent
                        busy: bar.assistant.generating || bar.assistant.installing
                        scale: assistantButton.hovered ? 1.1 : 1
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    component NetworkIcon: Item {
        id: network
        readonly property string kind: bar.controls.networkKind
        readonly property bool wired: kind === "wired" || kind === "wired-off"
        readonly property bool online: kind === "wired" || kind === "wifi"
        // Wi-Fi arcs lit for the signal strength, from the inner arc out.
        readonly property int bars: kind !== "wifi" ? 0
            : bar.controls.wifiStrength >= 0.66 ? 3 : bar.controls.wifiStrength >= 0.33 ? 2 : 1
        implicitWidth: 18
        implicitHeight: 14
        Layout.alignment: Qt.AlignVCenter
        Accessible.role: Accessible.StaticText
        Accessible.name: (wired ? Texts.tr("Ethernet") : Texts.tr("Wi-Fi")) + ", "
            + Texts.tr(online ? "connected" : "disconnected")
            + (kind === "wifi" ? ", " + Math.round(bar.controls.wifiStrength * 100) + "%" : "")

        Item {
            anchors.fill: parent
            visible: !network.wired

            Rectangle {
                x: 9 - width / 2
                y: 12.4 - height / 2
                width: 2.8
                height: 2.8
                radius: 1.4
                color: bar.theme.text
                opacity: network.bars > 0 ? 1 : 0.35
            }

            Repeater {
                model: [4.2, 7.6, 11]

                Shape {
                    id: arc
                    required property int index
                    required property real modelData
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    opacity: network.bars > index ? 1 : 0.35

                    ShapePath {
                        strokeColor: bar.theme.text
                        strokeWidth: 1.8
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: 9
                            centerY: 12.4
                            radiusX: arc.modelData
                            radiusY: arc.modelData
                            startAngle: 225
                            sweepAngle: 90
                        }
                    }
                }
            }
        }

        Shape {
            anchors.fill: parent
            visible: network.wired
            preferredRendererType: Shape.CurveRenderer
            opacity: network.online ? 1 : 0.35

            ShapePath {
                strokeColor: bar.theme.text
                strokeWidth: 1.4
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                startX: 6.5
                startY: 0.8
                PathLine { x: 11.5; y: 0.8 }
                PathLine { x: 11.5; y: 4.8 }
                PathLine { x: 6.5; y: 4.8 }
                PathLine { x: 6.5; y: 0.8 }
                PathMove { x: 9; y: 4.8 }
                PathLine { x: 9; y: 7 }
                PathMove { x: 3.5; y: 9.2 }
                PathLine { x: 3.5; y: 7 }
                PathLine { x: 14.5; y: 7 }
                PathLine { x: 14.5; y: 9.2 }
                PathMove { x: 1; y: 9.2 }
                PathLine { x: 6; y: 9.2 }
                PathLine { x: 6; y: 13.2 }
                PathLine { x: 1; y: 13.2 }
                PathLine { x: 1; y: 9.2 }
                PathMove { x: 12; y: 9.2 }
                PathLine { x: 17; y: 9.2 }
                PathLine { x: 17; y: 13.2 }
                PathLine { x: 12; y: 13.2 }
                PathLine { x: 12; y: 9.2 }
            }
        }

        // Slash across the icon while offline.
        Shape {
            anchors.fill: parent
            visible: !network.online
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: bar.theme.text
                strokeWidth: 1.6
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                startX: 2.5
                startY: 1
                PathLine { x: 15.5; y: 13.5 }
            }
        }
    }

    // Colorful orb in the spirit of the Siri button. It spins while the
    // assistant is generating a reply or downloading a model.
    component AssistantOrb: Item {
        id: orb
        property bool busy: false
        width: 18
        height: 18

        // Change speed from the current angle, without a jump.
        onBusyChanged: {
            spin.stop()
            spin.from = swirl.rotation % 360
            spin.to = spin.from + 360
            spin.duration = busy ? 1400 : 9000
            spin.start()
        }

        // Soft glow behind the orb.
        Rectangle {
            anchors.centerIn: parent
            width: 22
            height: 22
            radius: 11
            color: "#ff5bd7"
            opacity: orb.busy ? 0.32 : 0.16
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }

        Shape {
            id: swirl
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            RotationAnimation on rotation {
                id: spin
                from: 0
                to: 360
                duration: 9000
                loops: Animation.Infinite
            }

            ShapePath {
                strokeColor: "transparent"
                fillGradient: ConicalGradient {
                    centerX: 9
                    centerY: 9
                    angle: 0
                    GradientStop { position: 0; color: "#ff4fd8" }
                    GradientStop { position: 0.22; color: "#8b5cff" }
                    GradientStop { position: 0.45; color: "#2fa8ff" }
                    GradientStop { position: 0.68; color: "#4ef0d0" }
                    GradientStop { position: 0.85; color: "#ff9a5c" }
                    GradientStop { position: 1; color: "#ff4fd8" }
                }
                PathAngleArc {
                    centerX: 9
                    centerY: 9
                    radiusX: 8.5
                    radiusY: 8.5
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        // Glassy highlight and dark core, like the Siri orb.
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "#59ffffff"
                strokeWidth: 0.8
                fillGradient: RadialGradient {
                    centerX: 9
                    centerY: 9
                    centerRadius: 8.5
                    focalX: 9
                    focalY: 9
                    GradientStop { position: 0; color: "#f0ffffff" }
                    GradientStop { position: 0.22; color: "#99ffffff" }
                    GradientStop { position: 0.5; color: "#1affffff" }
                    GradientStop { position: 0.85; color: "#00ffffff" }
                    GradientStop { position: 1; color: "#33000000" }
                }
                PathAngleArc {
                    centerX: 9
                    centerY: 9
                    radiusX: 8.5
                    radiusY: 8.5
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }
    }

    component VolumeStatus: RowLayout {
        id: volume

        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: bar.controls.mute()
        }
        readonly property bool muted: bar.controls.audio?.muted ?? false
        readonly property int percent: Math.round((bar.controls.audio?.volume ?? 0) * 100)
        // Sound waves shown for the level, from the inner wave out.
        readonly property int waves: muted || percent === 0 ? 0 : percent < 34 ? 1 : percent < 67 ? 2 : 3
        spacing: 4
        Accessible.role: Accessible.StaticText
        Accessible.name: Texts.tr("Volume") + ", " + percent + "%"
            + (muted ? ", " + Texts.tr("Muted") : "")

        Item {
            Layout.preferredWidth: 18
            Layout.preferredHeight: 14

            // Speaker
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                opacity: volume.muted ? 0.6 : 1

                ShapePath {
                    fillColor: bar.theme.text
                    strokeColor: bar.theme.text
                    strokeWidth: 1
                    joinStyle: ShapePath.RoundJoin
                    startX: 1
                    startY: 5
                    PathLine { x: 4; y: 5 }
                    PathLine { x: 8; y: 1.5 }
                    PathLine { x: 8; y: 12.5 }
                    PathLine { x: 4; y: 9 }
                    PathLine { x: 1; y: 9 }
                    PathLine { x: 1; y: 5 }
                }
            }

            Repeater {
                model: [3.4, 6.2, 9]

                Shape {
                    id: wave
                    required property int index
                    required property real modelData
                    anchors.fill: parent
                    visible: !volume.muted
                    preferredRendererType: Shape.CurveRenderer
                    opacity: volume.waves > index ? 1 : 0.3

                    ShapePath {
                        strokeColor: bar.theme.text
                        strokeWidth: 1.6
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: 8
                            centerY: 7
                            radiusX: wave.modelData
                            radiusY: wave.modelData
                            startAngle: -45
                            sweepAngle: 90
                        }
                    }
                }
            }

            // Cross while muted
            Shape {
                anchors.fill: parent
                visible: volume.muted
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: bar.theme.text
                    strokeWidth: 1.6
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    startX: 11
                    startY: 4.5
                    PathLine { x: 16; y: 9.5 }
                    PathMove { x: 16; y: 4.5 }
                    PathLine { x: 11; y: 9.5 }
                }
            }
        }

        Label {
            text: volume.percent + "%"
            color: volume.muted ? bar.theme.muted : bar.theme.text
            font.family: bar.theme.font
            font.pixelSize: 12
        }
    }

    // One tray icon. Click activates the app (or opens its menu when that
    // is all it has), right-click opens its menu, middle-click is the
    // app's secondary action, and scrolling is passed on.
    component TrayButton: Item {
        id: tray
        required property var modelData
        implicitWidth: 24
        Layout.fillHeight: true
        Accessible.role: Accessible.Button
        Accessible.name: modelData.tooltipTitle || modelData.title || modelData.id

        Rectangle {
            anchors.centerIn: parent
            width: 24
            height: 22
            radius: 8
            color: trayMouse.containsMouse || menu.visible ? bar.theme.raised : "transparent"
        }

        IconImage {
            anchors.centerIn: parent
            implicitSize: 16
            source: tray.modelData.icon
        }

        QsMenuAnchor {
            id: menu
            menu: tray.modelData.menu
            anchor.item: tray
            anchor.edges: Edges.Bottom
            anchor.gravity: Edges.Bottom
            anchor.margins.top: 6
        }

        MouseArea {
            id: trayMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton)
                    tray.modelData.secondaryActivate()
                else if ((mouse.button === Qt.RightButton || tray.modelData.onlyMenu) && tray.modelData.hasMenu)
                    menu.open()
                else
                    tray.modelData.activate()
            }
            onWheel: wheel => {
                const horizontal = wheel.angleDelta.x !== 0
                tray.modelData.scroll(horizontal ? wheel.angleDelta.x : wheel.angleDelta.y, horizontal)
            }
        }

        WindowToolTip {
            visible: trayMouse.containsMouse && !menu.visible && text !== ""
            text: tray.modelData.tooltipTitle || tray.modelData.title
        }
    }

    component BarButton: Button {
        id: control
        Layout.fillHeight: true
        horizontalPadding: 8
        verticalPadding: 2
        contentItem: Label {
            text: control.text
            color: bar.theme.text
            font.family: bar.theme.font
            font.pixelSize: 13
            font.weight: Font.Medium
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            radius: 10
            color: control.hovered || control.activeFocus || control.down ? bar.theme.raised : "transparent"
        }
    }
}
