import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

ColumnLayout {
    id: panel
    required property var ui
    required property var theme
    property string confirmAction: ""

    // PopupSurface calls this when the panel opens.
    function takeFocus(): void {
        rows.itemAt(0)?.forceActiveFocus()
    }

    function focusRow(index: int): void {
        rows.itemAt((index + rows.count) % rows.count)?.forceActiveFocus()
    }

    Label {
        text: Texts.tr("Session")
        color: panel.theme.text
        font.family: panel.theme.font
        font.pixelSize: 17
        font.bold: true
    }

    Repeater {
        id: rows
        model: [
            { action: "lock", name: Texts.tr("Lock screen"), icon: "system-lock-screen" },
            { action: "suspend", name: Texts.tr("Suspend"), icon: "system-suspend" },
            { action: "logout", name: Texts.tr("Log out"), icon: "system-log-out" },
            { action: "reboot", name: Texts.tr("Restart"), icon: "system-reboot" },
            { action: "poweroff", name: Texts.tr("Shut down"), icon: "system-shutdown" }
        ]

        delegate: ItemDelegate {
            id: row
            required property var modelData
            required property int index
            focusPolicy: Qt.StrongFocus
            Keys.onUpPressed: panel.focusRow(index - 1)
            Keys.onDownPressed: panel.focusRow(index + 1)
            Keys.onTabPressed: panel.focusRow(index + 1)
            Keys.onBacktabPressed: panel.focusRow(index - 1)
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            // Moving on cancels a restart or shutdown waiting for confirmation.
            onActiveFocusChanged: {
                if (activeFocus && panel.confirmAction !== "" && panel.confirmAction !== modelData.action)
                    panel.confirmAction = ""
            }
            Layout.fillWidth: true
            implicitHeight: 40
            text: panel?.confirmAction === modelData.action
                ? Texts.tr(modelData.action === "reboot" ? "Confirm restart" : "Confirm shutdown")
                : modelData.name
            onClicked: {
                if (["lock", "logout", "suspend"].includes(modelData.action) || panel.confirmAction === modelData.action)
                    panel.ui.sessionAction(modelData.action)
                else
                    panel.confirmAction = modelData.action
            }
            background: Rectangle {
                radius: 8
                color: row.hovered || row.activeFocus || panel?.confirmAction === row.modelData.action
                    ? (panel?.theme.raised ?? "transparent") : "transparent"
            }
            contentItem: RowLayout {
                spacing: 9

                IconImage {
                    implicitSize: 18
                    source: Quickshell.iconPath(row.modelData.icon + "-symbolic", row.modelData.icon)
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        brightness: 1
                        colorization: 1
                        colorizationColor: panel.theme.text
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: row.text
                    color: panel.theme.text
                    font.family: panel.theme.font
                }
            }
        }
    }
}
