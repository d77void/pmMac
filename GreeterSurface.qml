import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets

// The login screen on one output, as plain as macOS's: the picture, the
// name and a small password field in the middle, the power buttons at the
// bottom, the battery and the time at the top right. Only the first output
// is interactive; the others show the wallpaper.
Rectangle {
    id: surface
    required property var controller
    required property var theme
    property url wallpaper
    property url fallbackWallpaper
    property bool interactive: true
    // Typing a user name: there is no saved user, or the name was clicked.
    property bool choosingUser: false
    readonly property bool askUser: choosingUser || !controller.userName

    color: "#162d33"

    Image {
        anchors.fill: parent
        source: surface.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.height: 2160
        // No custom image: use the one pmMac ships.
        onStatusChanged: {
            if (status === Image.Error && source !== surface.fallbackWallpaper)
                source = surface.fallbackWallpaper
        }
    }

    // Just enough shade for white text on any wallpaper.
    Rectangle {
        anchors.fill: parent
        color: "#26000000"
    }

    // ── Battery and time, top right ─────────────────────────────────────
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false

    RowLayout {
        visible: surface.interactive
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 14
        spacing: 14

        Label {
            visible: surface.hasBattery
            text: Math.round(Math.min(1, Math.max(0, surface.battery?.percentage ?? 0)) * 100) + "%"
            color: "white"
            font.family: surface.theme.font
            font.pixelSize: 14
            font.weight: Font.Medium
        }

        Label {
            text: Texts.clock(clock.date, "")
            color: "white"
            font.family: surface.theme.font
            font.pixelSize: 14
            font.weight: Font.Medium
        }
    }

    // ── Who is logging in ───────────────────────────────────────────────
    ColumnLayout {
        id: form
        visible: surface.interactive
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: Math.round(parent.height * 0.08)
        spacing: 12

        // The greeter can't read home folders, so only AccountsService's copy.
        UserAvatar {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 96
            Layout.preferredHeight: 96
            theme: surface.theme
            border.color: "#66ffffff"
            userName: surface.controller.userName
            sources: /^[a-z_][a-z0-9_.-]*\$?$/i.test(surface.controller.userName)
                ? ["/var/lib/AccountsService/icons/" + surface.controller.userName] : []
        }

        // The name; click it to log in as someone else.
        Label {
            Layout.alignment: Qt.AlignHCenter
            visible: !surface.askUser
            text: surface.controller.realName
            color: "white"
            font.family: surface.theme.font
            font.pixelSize: 18
            font.weight: Font.DemiBold
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.5; shadowOpacity: 0.45; shadowVerticalOffset: 1 }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: !surface.controller.busy
                onClicked: {
                    surface.choosingUser = true
                    Qt.callLater(() => { userField.selectAll(); userField.forceActiveFocus() })
                }
            }
        }

        SmallField {
            id: userField
            visible: surface.askUser
            placeholderText: Texts.tr("User name")
            horizontalAlignment: TextInput.AlignHCenter
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            text: surface.controller.userName
            // Typing keeps the field open, even before a name is saved.
            onTextEdited: {
                surface.choosingUser = true
                surface.controller.userName = text.trim()
            }
            onAccepted: {
                if (!surface.controller.userName)
                    return
                surface.choosingUser = false
                passwordField.forceActiveFocus()
            }
            Keys.onEscapePressed: {
                if (surface.controller.userName) {
                    surface.choosingUser = false
                    passwordField.forceActiveFocus()
                }
            }
            KeyNavigation.tab: passwordField
        }

        SmallField {
            id: passwordField
            placeholderText: Texts.tr("Password")
            echoMode: TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            Keys.onEscapePressed: clear()
            // Ctrl + arrows change the session without leaving the field.
            Keys.onLeftPressed: event => {
                if (event.modifiers & Qt.ControlModifier)
                    surface.controller.previousSession()
                else
                    event.accepted = false
            }
            Keys.onRightPressed: event => {
                if (event.modifiers & Qt.ControlModifier)
                    surface.controller.nextSession()
                else
                    event.accepted = false
            }
            KeyNavigation.tab: surface.askUser ? userField : passwordField
            onAccepted: {
                if (!surface.controller.userName) {
                    surface.choosingUser = true
                    userField.forceActiveFocus()
                    return
                }
                const input = text
                if (input && !surface.controller.busy) {
                    clear()
                    surface.choosingUser = false
                    surface.controller.logIn(input)
                }
            }
        }

        // Only a message, or the session when there's a choice: small and quiet.
        Label {
            id: note
            readonly property bool showSession: !surface.controller.message && surface.controller.sessions.length > 1
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: 320
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            visible: text !== ""
            text: surface.controller.message
                || (showSession ? "‹  " + (surface.controller.currentSession?.name ?? "") + "  ›" : "")
            color: surface.controller.message ? "white" : "#ccffffff"
            font.family: surface.theme.font
            font.pixelSize: 12
            layer.enabled: true
            layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.4; shadowOpacity: 0.4 }

            MouseArea {
                anchors.fill: parent
                enabled: note.showSession && !surface.controller.busy
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: mouse => mouse.x < width / 2 ? surface.controller.previousSession() : surface.controller.nextSession()
            }
        }
    }

    // ── Suspend, Restart, Shut down ────────────────────────────────────
    RowLayout {
        visible: surface.interactive
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(24, parent.height * 0.06)
        spacing: 40

        Repeater {
            model: [
                { action: "suspend", name: Texts.tr("Suspend"), icon: "system-suspend" },
                { action: "reboot", name: Texts.tr("Restart"), icon: "system-reboot" },
                { action: "poweroff", name: Texts.tr("Shut down"), icon: "system-shutdown" }
            ]

            ColumnLayout {
                id: powerItem
                required property var modelData
                spacing: 7

                AbstractButton {
                    id: powerButton
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 38
                    implicitHeight: 38
                    focusPolicy: Qt.NoFocus
                    Accessible.name: powerItem.modelData.name
                    onClicked: surface.controller.power(powerItem.modelData.action)
                    background: Rectangle {
                        radius: width / 2
                        color: powerButton.pressed ? "#40ffffff" : powerButton.hovered ? "#26ffffff" : "transparent"
                        border.width: 1.5
                        border.color: "#ccffffff"
                    }
                    contentItem: Item {
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: 18
                            source: Quickshell.iconPath(powerItem.modelData.icon + "-symbolic", powerItem.modelData.icon)
                            layer.enabled: true
                            layer.effect: MultiEffect { brightness: 1; colorization: 1; colorizationColor: "white" }
                        }
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: powerItem.modelData.name
                    color: "white"
                    font.family: surface.theme.font
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    layer.enabled: true
                    layer.effect: MultiEffect { shadowEnabled: true; shadowBlur: 0.4; shadowOpacity: 0.4 }
                }
            }
        }
    }

    // A small, pale field like macOS's.
    component SmallField: TextField {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 210
        implicitHeight: 30
        leftPadding: 11
        rightPadding: 11
        color: "white"
        placeholderTextColor: "#d9ffffff"
        font.family: surface.theme.font
        font.pixelSize: 13
        readOnly: surface.controller.busy
        background: Rectangle {
            radius: 8
            color: parent.activeFocus ? "#59ffffff" : "#40ffffff"
            border.color: parent.activeFocus ? "#99ffffff" : "#33ffffff"
        }
    }

    // Start in the password field when the last user is known.
    function placeFocus(): void {
        if (!interactive)
            return
        if (askUser)
            userField.forceActiveFocus()
        else
            passwordField.forceActiveFocus()
    }

    Component.onCompleted: Qt.callLater(placeFocus)
    Connections {
        target: surface.controller
        function onBusyChanged() {
            if (!surface.controller.busy)
                Qt.callLater(surface.placeFocus)
        }
    }
    // The saved user is read after the surface is shown: when it arrives,
    // the name field hides and the password field takes the keyboard.
    // Switching user stays a click on the name.
    onAskUserChanged: Qt.callLater(placeFocus)
    // In case the window gets the keyboard only after the first try.
    Timer {
        interval: 300
        running: surface.interactive
        onTriggered: if (!userField.activeFocus && !passwordField.activeFocus) surface.placeFocus()
    }
}
