// One notification, laid out like macOS: app icon, title and time, body,
// an optional picture, and action buttons. Used by the banners and by
// Notification Center.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

Rectangle {
    id: card

    required property var notification
    required property var service
    required property var theme
    property bool banner: false
    property real now: Date.now()
    readonly property bool hovered: hover.hovered
    readonly property var buttons: (notification?.actions ?? []).filter(action => action.identifier !== "default" && action.text)
    readonly property string body: (notification?.body ?? "").replace(/<[^>]*>/g, "")
        .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").trim()

    implicitHeight: content.implicitHeight + 24
    radius: 18
    color: banner ? theme.glassBase(Math.min(1, theme.opacity + 0.12)) : theme.raised
    border.color: banner ? theme.outline : "#12ffffff"
    Accessible.role: Accessible.AlertMessage
    Accessible.name: (notification?.appName ?? "") + ": " + (notification?.summary ?? "") + ". " + body

    HoverHandler { id: hover }

    // Below the content, so action and close buttons get their own clicks.
    MouseArea {
        anchors.fill: parent
        z: -1
        cursorShape: card.service.defaultAction(card.notification) ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: card.service.activate(card.notification)
    }

    RowLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 10

        IconImage {
            Layout.alignment: Qt.AlignTop
            implicitSize: 34
            source: card.service.iconSource(card.notification)
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    Layout.fillWidth: true
                    text: card.notification?.summary || card.notification?.appName || ""
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    color: card.theme.text
                    font.family: card.theme.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Label {
                    text: card.notification ? card.service.age(card.notification, card.now) : ""
                    color: card.theme.muted
                    font.family: card.theme.font
                    font.pixelSize: 11
                }
            }

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: card.body
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: card.banner ? 3 : 6
                elide: Text.ElideRight
                color: card.theme.muted
                font.family: card.theme.font
                font.pixelSize: 12
            }

            Flow {
                Layout.fillWidth: true
                Layout.topMargin: 6
                visible: card.buttons.length > 0
                spacing: 6

                Repeater {
                    model: card.buttons
                    Button {
                        id: actionButton
                        required property var modelData
                        text: modelData.text
                        horizontalPadding: 12
                        verticalPadding: 4
                        onClicked: modelData.invoke()
                        contentItem: Label {
                            text: actionButton.text
                            color: card.theme.text
                            font.family: card.theme.font
                            font.pixelSize: 12
                        }
                        background: Rectangle {
                            radius: height / 2
                            color: actionButton.hovered || actionButton.down ? "#40e2eaff" : card.theme.raised
                            border.color: "#16ffffff"
                        }
                    }
                }
            }
        }

        Image {
            Layout.alignment: Qt.AlignTop
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            visible: source !== "" && status === Image.Ready
            source: card.service.imageSource(card.notification)
            sourceSize: Qt.size(80, 80)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    // Close button in the top-left corner, shown on hover as on macOS.
    Button {
        id: closeButton
        x: -6
        y: -6
        width: 20
        height: 20
        padding: 0
        visible: card.hovered || closeButton.hovered
        Accessible.name: Texts.tr("Clear")
        onClicked: card.service.dismiss(card.notification)
        contentItem: Label {
            text: "×"
            color: card.theme.text
            font.pixelSize: 14
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 10
            color: card.theme.glassBase(1)
            border.color: card.theme.outline
        }
    }
}
