import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property var controls
    required property var ui
    required property var theme

    readonly property bool valid: controls.validNightLightSchedule(sunrise.text, sunset.text)
    spacing: 12

    Label {
        text: Texts.tr("Night Light") + " · " + Texts.tr("Schedule")
        color: panel.theme.text
        font.family: panel.theme.font
        font.pixelSize: 18
        font.weight: Font.DemiBold
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 14

        ColumnLayout {
            Layout.fillWidth: true
            Label { text: Texts.tr("Day starts"); color: panel.theme.text }
            TextField {
                id: sunrise
                Layout.fillWidth: true
                Accessible.name: Texts.tr("Day starts")
                text: panel.controls.nightLightSchedule[0]
                placeholderText: "HH:MM"
                maximumLength: 5
                selectByMouse: true
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Label { text: Texts.tr("Night starts"); color: panel.theme.text }
            TextField {
                id: sunset
                Layout.fillWidth: true
                Accessible.name: Texts.tr("Night starts")
                text: panel.controls.nightLightSchedule[1]
                placeholderText: "HH:MM"
                maximumLength: 5
                selectByMouse: true
            }
        }
    }

    Label {
        Layout.fillWidth: true
        text: Texts.tr("Enter times in HH:MM format, with day before night.")
        color: panel.valid ? panel.theme.muted : panel.theme.danger
        wrapMode: Text.WordWrap
    }

    Item { Layout.fillHeight: true }

    RowLayout {
        Layout.alignment: Qt.AlignRight
        Button {
            text: Texts.tr("Cancel")
            onClicked: panel.ui.setPopup("dashboard")
        }
        Button {
            text: Texts.tr("Save")
            enabled: panel.valid
            onClicked: {
                panel.controls.saveNightLightSchedule(sunrise.text, sunset.text)
                panel.ui.setPopup("dashboard")
            }
        }
    }
}
