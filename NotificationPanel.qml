// Notification Center: a month calendar, Do Not Disturb, and every
// notification still kept, newest first, with Clear All.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: panel

    required property var service
    required property var theme
    required property var ui
    property real now: Date.now()

    spacing: 10

    Component.onCompleted: service.markRead()

    // Refresh the "5 min" labels while the panel is open.
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: panel.now = Date.now()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Label {
            Layout.fillWidth: true
            text: Texts.tr("Notifications")
            color: panel.theme.text
            font.family: panel.theme.font
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
        PillButton {
            visible: panel.service.history.length > 0
            text: Texts.tr("Clear All")
            onClicked: panel.service.clearAll()
        }
    }

    CalendarWidget {
        Layout.fillWidth: true
        theme: panel.theme
    }

    // Do Not Disturb
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 46
        radius: 14
        color: panel.service.doNotDisturb ? panel.theme.withAlpha(panel.theme.accent, 0.22) : panel.theme.raised
        border.color: dndMouse.activeFocus ? panel.theme.accent : "#12ffffff"
        Accessible.role: Accessible.CheckBox
        Accessible.name: Texts.tr("Do Not Disturb")
        Accessible.checked: panel.service.doNotDisturb

        MouseArea {
            id: dndMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: panel.service.setDoNotDisturb(!panel.service.doNotDisturb)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Label {
                text: "☾"
                color: panel.service.doNotDisturb ? panel.theme.accent : panel.theme.muted
                font.pixelSize: 18
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    text: Texts.tr("Do Not Disturb")
                    color: panel.theme.text
                    font.family: panel.theme.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    text: panel.service.doNotDisturb ? Texts.tr("Banners are silenced, except urgent ones")
                                                     : Texts.tr("Off")
                    elide: Text.ElideRight
                    color: panel.theme.muted
                    font.family: panel.theme.font
                    font.pixelSize: 11
                }
            }
            // Toggle, drawn in pmMac's colors.
            Rectangle {
                implicitWidth: 38
                implicitHeight: 22
                radius: 11
                color: panel.service.doNotDisturb ? panel.theme.accent : "#33ffffff"
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 18
                    height: 18
                    radius: 9
                    y: 2
                    x: panel.service.doNotDisturb ? parent.width - width - 2 : 2
                    color: "#ffffff"
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    Button {
        id: cornersButton
        Layout.fillWidth: true
        implicitHeight: 46
        leftPadding: 12
        rightPadding: 12
        text: Texts.tr("Hot Corners")
        onClicked: panel.ui.setPopup("hotCorners")

        background: Rectangle {
            radius: 14
            color: panel.ui.cornerPreferences.enabled
                ? panel.theme.withAlpha(panel.theme.accent, 0.22) : panel.theme.raised
            border.color: cornersButton.hovered || cornersButton.activeFocus
                ? panel.theme.accent : "#12ffffff"
        }

        contentItem: Item {
            HotCornersIcon {
                id: cornersIcon
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 17
                strokeColor: panel.ui.cornerPreferences.enabled ? panel.theme.accent : panel.theme.muted
            }

            ColumnLayout {
                anchors.left: cornersIcon.right
                anchors.leftMargin: 10
                anchors.right: cornersArrow.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                Label {
                    text: cornersButton.text
                    color: panel.theme.text
                    font.family: panel.theme.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }

                Label {
                    text: Texts.tr(panel.ui.cornerPreferences.enabled ? "On" : "Off")
                    color: panel.theme.muted
                    font.family: panel.theme.font
                    font.pixelSize: 11
                }
            }

            Label {
                id: cornersArrow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "›"
                color: panel.theme.muted
                font.pixelSize: 20
            }
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        ListView {
            id: list
            anchors.fill: parent
            clip: true
            spacing: 8
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: panel.service.history }
            ScrollBar.vertical: ScrollBar {}
            // Room for each card's close button, which sits over its corner.
            topMargin: 6
            leftMargin: 6

            delegate: NotificationCard {
                required property var modelData
                width: list.width - 8
                notification: modelData
                service: panel.service
                theme: panel.theme
                now: panel.now
            }
        }

        Label {
            anchors.centerIn: parent
            visible: panel.service.history.length === 0
            text: Texts.tr("No Notifications")
            color: panel.theme.muted
            font.family: panel.theme.font
            font.pixelSize: 14
        }
    }

    component PillButton: Button {
        id: button
        horizontalPadding: 11
        verticalPadding: 5
        contentItem: Label {
            text: button.text
            font.family: panel.theme.font
            font.pixelSize: 12
            color: panel.theme.text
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
