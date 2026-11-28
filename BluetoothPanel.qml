// Bluetooth settings from Control Center: power, your devices with
// battery levels, and nearby devices to pair. Looks for new devices
// only while the panel is open, and acts as the pairing agent meanwhile.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Widgets

ColumnLayout {
    id: panel

    required property var theme
    required property var ui
    readonly property var adapter: Bluetooth.defaultAdapter
    // The radio's real state: BlueZ can report Powered while the controller
    // failed to switch on, and then nothing else works.
    readonly property bool powered: adapter?.state === BluetoothAdapterState.Enabled
    readonly property var devices: adapter ? adapter.devices.values : []
    // Paired devices first (connected on top), then named nearby devices.
    readonly property var myDevices: devices.filter(device => device.paired || device.bonded)
        .sort((a, b) => Number(b.connected) - Number(a.connected) || a.name.localeCompare(b.name))
    readonly property var nearby: devices.filter(device => !device.paired && !device.bonded && device.deviceName)
        .sort((a, b) => a.name.localeCompare(b.name))
    property string message: ""

    spacing: 9

    // Scan for nearby devices while the panel is open.
    Component.onCompleted: {
        if (powered)
            adapter.discovering = true
    }
    Component.onDestruction: {
        if (adapter && adapter.discovering)
            adapter.discovering = false
    }
    onPoweredChanged: {
        if (powered)
            adapter.discovering = true
    }

    // BlueZ needs a pairing agent, or most devices fail to pair with
    // Authentication Failed. bluetoothctl acts as one while the panel is
    // open, accepting devices that pair without a PIN.
    Process {
        command: ["bluetoothctl"]
        running: true
        stdinEnabled: true
        onStarted: write("agent NoInputNoOutput\ndefault-agent\n")
    }

    RowLayout {
        Layout.fillWidth: true

        Pill {
            text: Texts.tr("Back")
            onClicked: panel.ui.setPopup("dashboard")
        }

        Label {
            Layout.fillWidth: true
            text: "Bluetooth"
            color: panel.theme.text
            font.family: panel.theme.font
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }

        Switch {
            id: power
            visible: !!panel.adapter
            enabled: panel.adapter?.state !== BluetoothAdapterState.Blocked
            checked: panel.powered
            padding: 0
            // Size the switch to its track, since it has no label to size it.
            implicitWidth: implicitIndicatorWidth
            implicitHeight: implicitIndicatorHeight
            Accessible.name: "Bluetooth"
            onToggled: {
                // Stuck reporting Powered while off: switch off and on again.
                if (checked && panel.adapter.enabled) {
                    panel.adapter.enabled = false
                    powerAgain.restart()
                } else {
                    panel.adapter.enabled = checked
                }
                // Toggling replaces the binding; follow the adapter again.
                checked = Qt.binding(() => panel.powered)
            }

            Timer {
                id: powerAgain
                interval: 800
                onTriggered: panel.adapter.enabled = true
            }

            indicator: Rectangle {
                x: 0
                y: (power.height - height) / 2
                implicitWidth: 40
                implicitHeight: 24
                radius: height / 2
                color: power.checked ? panel.theme.accent : panel.theme.raised
                border.color: power.visualFocus ? panel.theme.accent : "#24ffffff"
                opacity: power.enabled ? 1 : 0.5
                Behavior on color { ColorAnimation { duration: 140 } }

                Rectangle {
                    x: power.checked ? parent.width - width - 2 : 2
                    y: 2
                    width: parent.height - 4
                    height: width
                    radius: width / 2
                    color: "#ffffff"
                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
            contentItem: Item {}
        }
    }

    Label {
        Layout.fillWidth: true
        visible: !!panel.message
        text: panel.message
        wrapMode: Text.WordWrap
        color: panel.theme.accent
        font.family: panel.theme.font
    }

    ScrollView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth

        ColumnLayout {
            width: parent.width
            spacing: 5

            Section { text: Texts.tr("My Devices"); visible: panel.powered && panel.myDevices.length > 0 }
            Repeater {
                model: ScriptModel { values: panel.powered ? panel.myDevices : [] }
                DeviceRow {}
            }

            Section {
                text: panel.adapter?.discovering ? Texts.tr("Nearby Devices") + "  ·  " + Texts.tr("Searching…")
                                                 : Texts.tr("Nearby Devices")
                visible: panel.powered
            }
            Repeater {
                model: ScriptModel { values: panel.powered ? panel.nearby : [] }
                DeviceRow {}
            }
            Label {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: panel.powered && panel.nearby.length === 0
                text: Texts.tr("Put the device in pairing mode to see it here.")
                wrapMode: Text.WordWrap
                color: panel.theme.muted
                font.family: panel.theme.font
                font.pixelSize: 12
            }

            Label {
                Layout.fillWidth: true
                Layout.topMargin: 30
                visible: !panel.powered
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: panel.theme.muted
                font.family: panel.theme.font
                text: !panel.adapter ? Texts.tr("No Bluetooth adapter")
                    : panel.adapter.state === BluetoothAdapterState.Blocked ? Texts.tr("Bluetooth is blocked by a hardware or software switch")
                    : Texts.tr("Bluetooth is off")
            }
        }
    }

    component Section: Label {
        Layout.fillWidth: true
        Layout.topMargin: 6
        color: panel.theme.muted
        font.family: panel.theme.font
        font.pixelSize: 12
        font.weight: Font.DemiBold
    }

    component DeviceRow: Rectangle {
        id: row
        required property var modelData
        readonly property var device: modelData
        readonly property bool known: device.paired || device.bonded
        readonly property bool busy: device.pairing || device.state === BluetoothDeviceState.Connecting
            || device.state === BluetoothDeviceState.Disconnecting
        Layout.fillWidth: true
        implicitHeight: 49
        radius: 11
        color: panel.theme.raised

        // After pairing a new device, trust it and connect.
        Connections {
            target: row.device
            function onPairedChanged() {
                if (row.device.paired) {
                    row.device.trusted = true
                    row.device.connect()
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 7
            spacing: 8

            IconImage {
                implicitSize: 22
                source: Quickshell.iconPath(row.device.icon || "bluetooth", "bluetooth")
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: row.device.name || row.device.address
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: panel.theme.text
                    font.family: panel.theme.font
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: row.device.pairing ? Texts.tr("Pairing…")
                        : row.device.state === BluetoothDeviceState.Connecting ? Texts.tr("Connecting…")
                        : row.device.state === BluetoothDeviceState.Disconnecting ? Texts.tr("Disconnecting…")
                        : row.device.connected ? Texts.tr("Connected")
                            + (row.device.batteryAvailable ? " · " + Math.round(row.device.battery * 100) + "%" : "")
                        : row.known ? Texts.tr("Not connected") : Texts.tr("Not paired")
                    elide: Text.ElideRight
                    color: row.device.connected ? panel.theme.accent : panel.theme.muted
                    font.family: panel.theme.font
                    font.pixelSize: 12
                }
            }
            Pill {
                enabled: !row.busy
                text: row.device.connected ? Texts.tr("Disconnect") : row.known ? Texts.tr("Connect") : Texts.tr("Pair")
                onClicked: {
                    panel.message = ""
                    if (row.device.connected)
                        row.device.disconnect()
                    else if (row.known)
                        row.device.connect()
                    else {
                        // The controller refuses to bond while not pairable.
                        panel.adapter.pairable = true
                        row.device.pair()
                    }
                }
            }
            Pill {
                visible: row.known
                enabled: !row.busy
                text: "×"
                Accessible.name: Texts.tr("Forget This Device")
                ToolTip.visible: hovered
                ToolTip.delay: 600
                ToolTip.text: Texts.tr("Forget This Device")
                onClicked: row.device.forget()
            }
        }
    }

    component Pill: Button {
        id: button
        horizontalPadding: 9
        verticalPadding: 5

        contentItem: Label {
            text: button.text
            color: button.enabled ? panel.theme.text : panel.theme.muted
            font.family: panel.theme.font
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
