import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: panel
    required property var ui
    required property var theme
    spacing: 12

    readonly property var choices: [
        { value: "", label: Texts.tr("Off") },
        { value: "overview", label: Texts.tr("Overview") },
        { value: "launchpad", label: Texts.tr("Launchpad") },
        { value: "launcher", label: Texts.tr("Search") },
        { value: "dashboard", label: Texts.tr("Controls") },
        { value: "notifications", label: Texts.tr("Notifications") },
        { value: "assistant", label: Texts.tr("Assistant") },
        { value: "wallpaper", label: Texts.tr("Wallpaper") },
        { value: "lock", label: Texts.tr("Lock screen") }
    ]

    RowLayout {
        Label {
            Layout.fillWidth: true
            text: Texts.tr("Hot Corners")
            color: panel.theme.text
            font.family: panel.theme.font
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }

        Switch {
            text: Texts.tr(panel.ui.cornerPreferences.enabled ? "On" : "Off")
            Accessible.name: Texts.tr("Hot Corners")
            checked: panel.ui.cornerPreferences.enabled
            onToggled: panel.ui.saveCornerPreferences(checked, panel.ui.cornerPreferences.actions)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 14
        color: panel.theme.glassBase(0.6)
        border.color: panel.theme.outline

        GridLayout {
            anchors.fill: parent
            anchors.margins: 12
            columns: 2
            columnSpacing: 18

            Repeater {
                model: [
                    { key: "topLeft", label: Texts.tr("Top left") },
                    { key: "topRight", label: Texts.tr("Top right") },
                    { key: "bottomLeft", label: Texts.tr("Bottom left") },
                    { key: "bottomRight", label: Texts.tr("Bottom right") }
                ]

                ColumnLayout {
                    required property int index
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    spacing: 4

                    Item { Layout.fillHeight: index >= 2 }

                    Label {
                        text: modelData.label
                        color: panel.theme.muted
                        font.family: panel.theme.font
                        font.pixelSize: 12
                    }

                    ComboBox {
                        Layout.fillWidth: true
                        Accessible.name: modelData.label
                        model: panel.choices
                        textRole: "label"
                        valueRole: "value"
                        currentIndex: Math.max(0, panel.choices.findIndex(choice =>
                            choice.value === panel.ui.cornerPreferences.actions[modelData.key]))
                        onActivated: {
                            const actions = Object.assign({}, panel.ui.cornerPreferences.actions)
                            actions[modelData.key] = currentValue
                            panel.ui.saveCornerPreferences(panel.ui.cornerPreferences.enabled, actions)
                        }
                    }

                    Item { Layout.fillHeight: index < 2 }
                }
            }
        }
    }
}
