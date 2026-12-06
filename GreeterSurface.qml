import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets

// The login screen on one output. Only the first output is interactive;
// the others show the wallpaper and the clock.
Rectangle {
    id: surface
    required property var controller
    required property var theme
    property url wallpaper
    property url fallbackWallpaper
    property bool interactive: true

    gradient: Gradient {
        GradientStop { position: 0; color: "#162d33" }
        GradientStop { position: 0.58; color: "#365a54" }
        GradientStop { position: 1; color: "#15282c" }
    }

    Image {
        id: wallpaperImage
        anchors.fill: parent
        source: surface.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.height: 2160
        visible: false
        // No custom image: use the one pmMac ships.
        onStatusChanged: {
            if (status === Image.Error && source !== surface.fallbackWallpaper)
                source = surface.fallbackWallpaper
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: wallpaperImage
        visible: wallpaperImage.status === Image.Ready
        blurEnabled: true
        blur: 0.7
        blurMax: 48
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#76101923" }
            GradientStop { position: 0.50; color: "#24101923" }
            GradientStop { position: 1; color: "#a8101923" }
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(surface.height * 0.13)
        spacing: 3

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Texts.day(clock.date, false)
            color: surface.theme.text
            font.family: surface.theme.font
            font.pixelSize: Math.max(15, Math.min(25, surface.height * 0.036))
            font.weight: Font.Medium
        }

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: Texts.clock(clock.date, "")
            color: surface.theme.text
            font.family: surface.theme.font
            font.pixelSize: Math.max(56, Math.min(120, surface.height * 0.16))
            font.weight: Font.DemiBold
            font.letterSpacing: -3
        }
    }

    ColumnLayout {
        id: form
        visible: surface.interactive
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: powerRow.top
        anchors.bottomMargin: Math.max(18, parent.height * 0.06)
        width: Math.min(270, parent.width - 28)
        spacing: 10

        // AccountsService icon when the system has one, the initial otherwise.
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 72
            Layout.preferredHeight: 72
            radius: 36
            color: "#b42b4946"
            border.color: surface.theme.accent
            clip: true

            Label {
                anchors.centerIn: parent
                visible: avatar.status !== Image.Ready
                text: (surface.controller.userName || "?").slice(0, 1).toUpperCase()
                color: surface.theme.text
                font.family: surface.theme.font
                font.pixelSize: 32
                font.weight: Font.DemiBold
            }

            Image {
                id: avatar
                anchors.fill: parent
                anchors.margins: 1
                source: /^[a-z_][a-z0-9_.-]*\$?$/i.test(surface.controller.userName)
                    ? "file:///var/lib/AccountsService/icons/" + surface.controller.userName : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: false
            }

            MultiEffect {
                anchors.fill: avatar
                source: avatar
                visible: avatar.status === Image.Ready
                maskEnabled: true
                maskSource: avatarMask
            }

            Item {
                id: avatarMask
                anchors.fill: avatar
                layer.enabled: true
                visible: false
                Rectangle { anchors.fill: parent; radius: width / 2 }
            }
        }

        TextField {
            id: userField
            Layout.fillWidth: true
            implicitHeight: 42
            leftPadding: 14
            rightPadding: 14
            horizontalAlignment: TextInput.AlignHCenter
            color: surface.theme.text
            placeholderTextColor: surface.theme.muted
            placeholderText: Texts.tr("User name")
            font.family: surface.theme.font
            font.pixelSize: 15
            font.weight: Font.DemiBold
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            readOnly: surface.controller.busy
            text: surface.controller.userName
            onTextEdited: surface.controller.userName = text.trim()
            onAccepted: passwordField.forceActiveFocus()
            Keys.onDownPressed: passwordField.forceActiveFocus()
            KeyNavigation.tab: passwordField

            background: GlassPane {
                theme: surface.theme
                baseOpacity: 0.62
                radius: 19
                border.color: userField.activeFocus ? surface.theme.accent : surface.theme.outline
            }
        }

        TextField {
            id: passwordField
            Layout.fillWidth: true
            implicitHeight: 42
            leftPadding: 14
            rightPadding: 42
            color: surface.theme.text
            placeholderTextColor: surface.theme.muted
            placeholderText: Texts.tr("Enter password")
            font.family: surface.theme.font
            echoMode: TextInput.Password
            inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            readOnly: surface.controller.busy
            Keys.onEscapePressed: clear()
            Keys.onUpPressed: userField.forceActiveFocus()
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
            KeyNavigation.tab: sessionButton
            onAccepted: submit()

            function submit(): void {
                if (!surface.controller.userName) {
                    userField.forceActiveFocus()
                    return
                }
                const input = text
                if (input && !surface.controller.busy) {
                    clear()
                    surface.controller.logIn(input)
                }
            }

            background: GlassPane {
                theme: surface.theme
                baseOpacity: 0.62
                radius: 19
                border.color: passwordField.activeFocus ? surface.theme.accent : surface.theme.outline
            }

            Button {
                id: submitButton
                anchors.right: parent.right
                anchors.rightMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                focusPolicy: Qt.NoFocus
                enabled: !surface.controller.busy && passwordField.length > 0 && !!surface.controller.userName
                text: "→"
                Accessible.name: Texts.tr("Log in")
                onClicked: passwordField.submit()
                contentItem: Label {
                    text: submitButton.text
                    color: submitButton.enabled ? surface.theme.text : surface.theme.muted
                    font.family: surface.theme.font
                    font.pixelSize: 18
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 11
                    color: submitButton.enabled ? surface.theme.raised : "transparent"
                }
            }
        }

        // The session to start: click, or Left/Right while it has the focus.
        Button {
            id: sessionButton
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: form.width
            visible: surface.controller.sessions.length > 0
            enabled: !surface.controller.busy
            text: (surface.controller.sessions.length > 1 ? "‹  " : "")
                + (surface.controller.currentSession?.name ?? "")
                + (surface.controller.sessions.length > 1 ? "  ›" : "")
            Accessible.name: Texts.tr("Session") + ": " + (surface.controller.currentSession?.name ?? "")
            onClicked: surface.controller.nextSession()
            Keys.onLeftPressed: surface.controller.previousSession()
            Keys.onRightPressed: surface.controller.nextSession()
            Keys.onReturnPressed: passwordField.forceActiveFocus()
            Keys.onEnterPressed: passwordField.forceActiveFocus()
            KeyNavigation.tab: userField
            leftPadding: 12
            rightPadding: 12
            implicitHeight: 28

            contentItem: Label {
                text: sessionButton.text
                elide: Text.ElideMiddle
                color: sessionButton.activeFocus || sessionButton.hovered ? surface.theme.text : surface.theme.muted
                font.family: surface.theme.font
                font.pixelSize: 13
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 14
                color: sessionButton.activeFocus || sessionButton.hovered ? surface.theme.raised : "transparent"
                border.color: sessionButton.activeFocus ? surface.theme.accent : "transparent"
            }
        }

        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            color: surface.theme.text
            font.family: surface.theme.font
            text: surface.controller.message
            visible: text !== ""
            wrapMode: Text.WordWrap
        }
    }

    RowLayout {
        id: powerRow
        visible: surface.interactive
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.max(18, parent.height * 0.05)
        spacing: 34

        Repeater {
            model: [
                { action: "reboot", name: Texts.tr("Restart"), icon: "system-reboot" },
                { action: "poweroff", name: Texts.tr("Shut down"), icon: "system-shutdown" }
            ]

            ColumnLayout {
                id: powerItem
                required property var modelData
                spacing: 6

                Button {
                    id: powerButton
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 44
                    implicitHeight: 44
                    focusPolicy: Qt.NoFocus
                    Accessible.name: powerItem.modelData.name
                    onClicked: surface.controller.power(powerItem.modelData.action)
                    background: GlassPane {
                        theme: surface.theme
                        baseOpacity: powerButton.hovered ? 0.8 : 0.55
                        radius: 22
                    }
                    contentItem: Item {
                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: 20
                            source: Quickshell.iconPath(powerItem.modelData.icon + "-symbolic", powerItem.modelData.icon)
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                brightness: 1
                                colorization: 1
                                colorizationColor: surface.theme.text
                            }
                        }
                    }
                }

                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: powerItem.modelData.name
                    color: surface.theme.muted
                    font.family: surface.theme.font
                    font.pixelSize: 12
                }
            }
        }
    }

    // Start in the password field when the last user is known.
    function placeFocus(): void {
        if (!interactive)
            return
        if (controller.userName)
            passwordField.forceActiveFocus()
        else
            userField.forceActiveFocus()
    }

    Component.onCompleted: Qt.callLater(placeFocus)
    Connections {
        target: surface.controller
        function onBusyChanged() {
            if (!surface.controller.busy)
                Qt.callLater(surface.placeFocus)
        }
    }
    // The saved user arrives after the surface is shown.
    Timer {
        interval: 300
        running: surface.interactive
        onTriggered: if (!userField.activeFocus) surface.placeFocus()
    }
}
