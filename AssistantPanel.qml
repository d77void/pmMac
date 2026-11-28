// pmMac view of the Ollama chat transcribed from Utumno's OllamaChat.qml.
// State and processes live in Assistant.qml.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: panel

    required property var assistant
    required property var theme

    spacing: 8

    function takeFocus(): void {
        prompt.forceActiveFocus()
    }

    Connections {
        target: panel.assistant
        function onFocusPrompt() { prompt.forceActiveFocus() }
        function onFocusInstallField() { Qt.callLater(() => installInput.forceActiveFocus()) }
    }

    // ── Header ───────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            implicitWidth: 8
            implicitHeight: 8
            radius: 4
            color: panel.assistant.ollamaUp ? panel.theme.accent : panel.theme.danger
            Accessible.role: Accessible.StaticText
            Accessible.name: panel.assistant.ollamaUp ? Texts.tr("Ollama is running") : Texts.tr("Ollama is not running")
        }
        Label {
            text: "Ollama"
            color: panel.theme.text
            font.family: panel.theme.font
            font.pixelSize: 17
            font.bold: true
        }

        Item { Layout.fillWidth: true }

        // ── Model picker ─────────────────────────────────
        Button {
            id: modelButton
            enabled: !panel.assistant.installing
            Layout.maximumWidth: 220
            horizontalPadding: 11
            verticalPadding: 6
            Accessible.name: Texts.tr("Model") + ", " + panel.assistant.model
            onClicked: panel.assistant.modelMenuOpen = !panel.assistant.modelMenuOpen
            contentItem: RowLayout {
                spacing: 6
                Label {
                    Layout.fillWidth: true
                    text: panel.assistant.model
                    elide: Text.ElideRight
                    color: modelButton.enabled ? panel.theme.text : panel.theme.muted
                    font.family: panel.theme.font
                    font.pixelSize: 12
                }
                Label {
                    text: panel.assistant.modelMenuOpen ? "▲" : "▼"
                    color: panel.theme.muted
                    font.family: panel.theme.font
                    font.pixelSize: 9
                }
            }
            background: Rectangle {
                radius: height / 2
                color: modelButton.hovered || modelButton.down ? "#40e2eaff" : panel.theme.raised
                border.color: panel.assistant.modelMenuOpen || modelButton.activeFocus
                    ? panel.theme.accent : "#16ffffff"
            }
        }
    }

    // ── Hardware / suggested model size ──────────────────
    Label {
        Layout.fillWidth: true
        visible: panel.assistant.hwSummary.length > 0
        text: panel.assistant.hwSummary + (panel.assistant.suggestedLabel.length > 0
            ? "  ·  " + Texts.tr("suggested models: %1").arg(panel.assistant.suggestedLabel) : "")
        elide: Text.ElideRight
        color: panel.theme.muted
        font.family: panel.theme.font
        font.pixelSize: 11
    }

    // ── Model list ───────────────────────────────────────
    Rectangle {
        visible: panel.assistant.modelMenuOpen
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(160, modelList.contentHeight + 8)
        radius: 14
        color: panel.theme.raised
        border.color: panel.theme.outline
        clip: true

        ListView {
            id: modelList
            anchors.fill: parent
            anchors.margins: 4
            model: panel.assistant.availableModels.concat([panel.assistant.installSentinel])
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}

            delegate: ItemDelegate {
                id: modelRow
                required property var modelData
                readonly property bool sentinel: modelData === panel.assistant.installSentinel
                width: ListView.view.width
                height: 30
                text: sentinel ? Texts.tr("+ install new model...")
                    : (panel.assistant.isRecommended(modelData) ? "★ " : "") + modelData
                onClicked: panel.assistant.selectModel(modelData)
                contentItem: Label {
                    text: modelRow.text
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    color: modelRow.sentinel ? panel.theme.accent : panel.theme.text
                    font.family: panel.theme.font
                    font.pixelSize: 12
                }
                background: Rectangle {
                    radius: 10
                    color: modelRow.hovered || modelRow.activeFocus ? "#40e2eaff" : "transparent"
                }
            }
        }
    }

    // ── Install a new model ──────────────────────────────
    TextField {
        id: installInput
        visible: panel.assistant.installFieldOpen
        Layout.fillWidth: true
        implicitHeight: 36
        placeholderText: panel.assistant.suggestedLabel.length > 0
            ? Texts.tr("model-name:tag (suggested for this machine: %1)").arg(panel.assistant.suggestedLabel)
            : Texts.tr("model-name:tag (e.g. llama3.2:3b)")
        placeholderTextColor: panel.theme.muted
        color: panel.theme.text
        font.family: panel.theme.font
        font.pixelSize: 13
        selectByMouse: true
        background: Rectangle {
            radius: 12
            color: panel.theme.raised
            border.color: installInput.activeFocus ? panel.theme.accent : panel.theme.outline
        }
        // Escape closes this field first instead of the whole panel.
        Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape
        Keys.onEscapePressed: {
            panel.assistant.installFieldOpen = false
            text = ""
            prompt.forceActiveFocus()
        }
        onAccepted: {
            panel.assistant.installModel(text)
            text = ""
            prompt.forceActiveFocus()
        }
    }

    // ── Info / progress ──────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        visible: panel.assistant.infoText.length > 0
        spacing: 8

        Label {
            Layout.fillWidth: true
            text: panel.assistant.infoText
            wrapMode: Text.WordWrap
            color: panel.theme.accent
            font.family: panel.theme.font
            font.italic: true
            font.pixelSize: 12
        }
        Button {
            id: cancelButton
            visible: panel.assistant.installing
            text: Texts.tr("Cancel")
            horizontalPadding: 11
            verticalPadding: 4
            onClicked: panel.assistant.cancelInstall()
            contentItem: Label {
                text: cancelButton.text
                color: panel.theme.danger
                font.family: panel.theme.font
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: height / 2
                color: cancelButton.hovered || cancelButton.down ? "#40e2eaff" : panel.theme.raised
                border.color: cancelButton.activeFocus ? panel.theme.accent : "#16ffffff"
            }
        }
    }

    // ── Conversation ─────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: 17
        color: panel.theme.raised
        border.color: "#12ffffff"
        clip: true

        Flickable {
            id: historyFlick
            anchors.fill: parent
            anchors.margins: 12
            clip: true
            contentWidth: width
            contentHeight: historyText.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {}

            // Keeps the newest output in view while the model streams.
            onContentHeightChanged: contentY = Math.max(0, contentHeight - height)

            TextEdit {
                id: historyText
                width: historyFlick.width
                wrapMode: TextEdit.WordWrap
                textFormat: TextEdit.PlainText
                text: panel.assistant.history.replace(/^\n/, "")
                color: panel.theme.text
                font.family: panel.theme.font
                font.pixelSize: 13
                readOnly: true
                selectByMouse: true
                selectByKeyboard: true
                persistentSelection: true
                selectionColor: panel.theme.accent
                selectedTextColor: "#101825"
            }
        }

        Label {
            anchors.centerIn: parent
            visible: panel.assistant.history.length === 0
            text: Texts.tr("Chat with a model running on this computer.")
            color: panel.theme.muted
            font.family: panel.theme.font
            font.pixelSize: 12
        }
    }

    // ── Prompt ───────────────────────────────────────────
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        TextField {
            id: prompt
            Layout.fillWidth: true
            implicitHeight: 42
            focus: true
            placeholderText: panel.assistant.generating ? Texts.tr("Generating... (Esc to stop)") : Texts.tr("Ask the AI...")
            placeholderTextColor: panel.theme.muted
            color: panel.theme.text
            font.family: panel.theme.font
            font.pixelSize: 14
            selectByMouse: true
            background: Rectangle {
                radius: 17
                color: panel.theme.raised
                border.color: prompt.activeFocus ? panel.theme.accent : panel.theme.outline
            }
            // While a reply streams, Escape stops it instead of closing the panel.
            Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape && panel.assistant.generating
            Keys.onEscapePressed: panel.assistant.stopGeneration()
            onAccepted: {
                if (panel.assistant.send(text))
                    text = ""
            }
        }

        Button {
            id: stopButton
            visible: panel.assistant.generating
            text: Texts.tr("Stop")
            implicitHeight: 42
            horizontalPadding: 14
            onClicked: panel.assistant.stopGeneration()
            contentItem: Label {
                text: stopButton.text
                color: panel.theme.danger
                font.family: panel.theme.font
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            background: Rectangle {
                radius: 17
                color: stopButton.hovered || stopButton.down ? "#40e2eaff" : panel.theme.raised
                border.color: panel.theme.danger
            }
        }
    }
}
