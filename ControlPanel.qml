import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Bluetooth

ColumnLayout {
    id: panel

    required property var controls
    required property var notifications
    required property var ui
    required property var theme

    spacing: 9

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var connectedDevices: adapter ? adapter.devices.values.filter(device => device.connected) : []

    PanelLabel {
        text: Texts.tr("Control Center")
        color: panel.theme.text
        font.pixelSize: 18
        font.weight: Font.DemiBold
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 8
        rowSpacing: 8

        StatusTile {
            caption: Texts.tr("Network")
            detail: Texts.tr(panel.controls.network)
            note: Texts.tr("Click to configure")
            onClicked: panel.ui.setPopup("network")
        }
        StatusTile {
            caption: "Bluetooth"
            detail: !panel.adapter ? Texts.tr("Unavailable")
                : !panel.adapter.enabled ? Texts.tr("Off")
                : panel.connectedDevices.length ? panel.connectedDevices.map(device => device.name).join(", ")
                : Texts.tr("On")
            note: Texts.tr("Click to configure")
            selected: panel.connectedDevices.length > 0
            onClicked: panel.ui.setPopup("bluetooth")
        }
        StatusTile {
            visible: panel.controls.hasBattery
            caption: Texts.tr("Battery") + " · " + panel.controls.batteryPercent + "%"
            detail: panel.controls.batteryStatus
            note: panel.controls.profileName(panel.controls.powerProfile)
            onClicked: panel.controls.cyclePowerProfile()
        }
        StatusTile {
            Layout.columnSpan: panel.controls.hasBattery ? 1 : 2
            caption: Texts.tr("Hot Corners")
            detail: Texts.tr(selected ? "On" : "Off")
            selected: panel.ui.cornerPreferences.enabled
            onClicked: panel.ui.saveCornerPreferences(!selected, panel.ui.cornerPreferences.actions)
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        StatusTile {
            caption: "☾  " + Texts.tr("Do Not Disturb")
            detail: panel.notifications.doNotDisturb ? Texts.tr("On") : Texts.tr("Off")
            selected: panel.notifications.doNotDisturb
            onClicked: panel.notifications.setDoNotDisturb(!panel.notifications.doNotDisturb)
        }
        StatusTile {
            caption: Texts.tr("Notifications")
            detail: panel.notifications.history.length
                ? Texts.tr("%1 kept").arg(panel.notifications.history.length) : Texts.tr("None")
            onClicked: panel.ui.setPopup("notifications")
        }
    }

    NowPlaying {
        Layout.fillWidth: true
        visible: !!panel.controls.player
        player: panel.controls.player
        theme: panel.theme
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        PanelLabel {
            text: panel.controls.audio ? Texts.tr("Volume") : Texts.tr("Volume unavailable")
            color: panel.theme.text
            font.weight: Font.DemiBold
        }

        RowLayout {
            Layout.fillWidth: true

            LevelSlider {
                Layout.fillWidth: true
                enabled: !!panel.controls.audio
                Accessible.name: Texts.tr("Volume")
                value: panel.controls.audio?.volume ?? 0
                onMoved: panel.controls.setVolume(value)
            }
            PillButton {
                enabled: !!panel.controls.audio
                text: panel.controls.audio?.muted ? Texts.tr("Unmute") : Texts.tr("Mute")
                onClicked: panel.controls.mute()
            }
        }
    }

    ColumnLayout {
        visible: panel.controls.brightness >= 0
        Layout.fillWidth: true
        spacing: 4

        PanelLabel {
            text: Texts.tr("Brightness")
            color: panel.theme.text
            font.weight: Font.DemiBold
        }
        LevelSlider {
            Layout.fillWidth: true
            Accessible.name: Texts.tr("Brightness")
            from: 1
            to: 100
            stepSize: 1
            value: panel.controls.brightness
            onPressedChanged: { if (!pressed && visible) panel.controls.setBrightness(value) }
        }
    }

    RowLayout {
        Layout.fillWidth: true

        PanelLabel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: implicitHeight
            text: Texts.tr("Night Light")
            color: panel.theme.text
            font.weight: Font.DemiBold
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
        }

        PillButton {
            text: Texts.tr("Schedule")
            Accessible.name: Texts.tr("Night Light") + ", " + text
            onClicked: panel.ui.setPopup("nightLightSchedule")
        }

        PillButton {
            enabled: panel.controls.nightLightAvailable
            text: Texts.tr(!enabled || panel.controls.nightLightFailed ? "Unavailable"
                : panel.controls.nightLightEnabled ? "On" : "Off")
            Accessible.name: Texts.tr("Night Light") + ", " + text
            onClicked: panel.controls.toggleNightLight()
        }
    }

    Item { Layout.fillHeight: true }

    RowLayout {
        Layout.fillWidth: true
        PillButton { Layout.fillWidth: true; text: Texts.tr("Wallpaper"); onClicked: panel.ui.togglePopup("wallpaper") }
        PillButton { Layout.fillWidth: true; text: Texts.tr("Session"); onClicked: panel.ui.togglePopup("session") }
    }

    component PanelLabel: Label {
        font.family: panel.theme.font
        font.pixelSize: 13
    }

    component StatusTile: Rectangle {
        id: status
        required property string caption
        required property string detail
        property string note: ""
        property bool selected: false
        signal clicked()
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1 // equal columns
        implicitHeight: 68
        radius: 16
        color: selected ? panel.theme.withAlpha(panel.theme.accent, tileMouse.containsMouse ? 0.32 : 0.24)
            : tileMouse.containsMouse ? "#40e2eaff" : panel.theme.raised
        border.color: tileMouse.activeFocus ? panel.theme.accent : "#12ffffff"
        Accessible.role: Accessible.Button
        Accessible.name: caption + ", " + detail

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: status.clicked()
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 9
            spacing: 1
            PanelLabel {
                Layout.fillWidth: true
                text: status.caption
                color: panel.theme.text
                font.weight: Font.DemiBold
            }
            PanelLabel {
                Layout.fillWidth: true
                text: status.detail
                color: panel.theme.muted
                elide: Text.ElideRight
            }
            PanelLabel {
                visible: status.note !== ""
                Layout.fillWidth: true
                text: status.note
                color: panel.theme.accent
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    component LevelSlider: Slider {
        id: level
        implicitHeight: 30
        leftPadding: 0
        rightPadding: 0
        background: Rectangle {
            x: level.leftPadding
            y: (level.height - height) / 2
            width: level.availableWidth
            height: 25
            radius: 13
            color: panel.theme.raised
            border.color: level.activeFocus ? panel.theme.accent : "#16ffffff"
            opacity: level.enabled ? 1 : 0.60

            Rectangle {
                width: parent.width * level.position
                height: parent.height
                radius: parent.radius
                color: panel.theme.accent
            }
        }
        handle: Rectangle {
            x: level.leftPadding + level.visualPosition * (level.availableWidth - width)
            y: (level.height - height) / 2
            width: 15
            height: 15
            radius: 8
            color: panel.theme.text
            visible: level.enabled
        }
    }

    component PillButton: Button {
        id: button
        horizontalPadding: 11
        verticalPadding: 6
        contentItem: Label {
            text: button.text
            font.family: panel.theme.font
            color: button.enabled ? panel.theme.text : panel.theme.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: button.hovered || button.down ? "#40e2eaff" : panel.theme.raised
            border.color: button.activeFocus ? panel.theme.accent : "#16ffffff"
        }
    }
}
