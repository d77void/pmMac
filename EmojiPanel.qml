// Emoji & Symbols, like macOS's Control-Command-Space viewer: search in
// Portuguese or English, browse by category, and pick with a click or
// Enter. The emoji is copied to the clipboard and, when wtype is
// installed, typed into the app you were using.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "EmojiData.js" as EmojiData

ColumnLayout {
    id: picker

    required property var theme
    signal picked()

    // Category icons, in the order of EmojiData.groups.
    readonly property var groupIcons: ["😀", "👋", "🐻", "🍔", "✈️", "⚽", "💡", "❤️", "🏁"]
    readonly property var groupNames: [Texts.tr("Smileys & Emotion"), Texts.tr("People & Body"),
        Texts.tr("Animals & Nature"), Texts.tr("Food & Drink"), Texts.tr("Travel & Places"),
        Texts.tr("Activities"), Texts.tr("Objects"), Texts.tr("Symbols"), Texts.tr("Flags")]
    property int group: recent.length ? -1 : 0
    readonly property bool portuguese: Texts.messageLanguage === "pt"

    // Recently used emoji, most recent first.
    readonly property var recent: {
        try {
            const saved = JSON.parse(recentFile.text() || "[]")
            return Array.isArray(saved) ? saved.filter(item => typeof item === "string").slice(0, 24) : []
        } catch (error) {
            return []
        }
    }

    readonly property var shown: {
        const words = search.text.trim().toLowerCase().split(/\s+/).filter(Boolean)
        if (words.length)
            return EmojiData.emoji.filter(entry => words.every(word => entry[4].includes(word))).slice(0, 400)
        if (group < 0)
            return recent.map(char => EmojiData.emoji.find(entry => entry[0] === char)).filter(Boolean)
        return EmojiData.emoji.filter(entry => entry[1] === group)
    }
    readonly property var current: shown[grid.currentIndex] ?? null

    spacing: 10

    function takeFocus(): void {
        search.forceActiveFocus()
    }

    function choose(entry): void {
        if (!entry)
            return
        const char = entry[0]
        recentFile.setText(JSON.stringify([char].concat(recent.filter(item => item !== char)).slice(0, 24)) + "\n")
        Quickshell.clipboardText = char
        // Type it into the previous app once this panel has let go of the keyboard.
        Quickshell.execDetached(["sh", "-c", 'command -v wtype >/dev/null 2>&1 || exit 0; sleep 0.2; wtype -- "$1"', "sh", char])
        picked()
    }

    onShownChanged: grid.currentIndex = shown.length ? 0 : -1

    FileView {
        id: recentFile
        path: Quickshell.statePath("emoji-recent.json")
        blockLoading: true
        blockWrites: true
        printErrors: false
    }

    TextField {
        id: search
        Layout.fillWidth: true
        implicitHeight: 40
        focus: true
        placeholderText: Texts.tr("Search emoji")
        placeholderTextColor: picker.theme.muted
        color: picker.theme.text
        font.family: picker.theme.font
        font.pixelSize: 15
        selectByMouse: true
        background: Rectangle {
            radius: 14
            color: picker.theme.raised
            border.color: search.activeFocus ? picker.theme.withAlpha(picker.theme.accent, 0.7) : picker.theme.outline
        }
        onAccepted: picker.choose(picker.current)
        Keys.onPressed: event => {
            const columns = Math.max(1, Math.floor(grid.width / grid.cellWidth))
            const last = picker.shown.length - 1
            if (event.key === Qt.Key_Down)
                grid.currentIndex = Math.min(last, grid.currentIndex + columns)
            else if (event.key === Qt.Key_Up)
                grid.currentIndex = Math.max(0, grid.currentIndex - columns)
            else if (event.key === Qt.Key_Right && (!search.text || search.cursorPosition === search.length))
                grid.currentIndex = Math.min(last, grid.currentIndex + 1)
            else if (event.key === Qt.Key_Left && (!search.text || search.cursorPosition === 0))
                grid.currentIndex = Math.max(0, grid.currentIndex - 1)
            else if (event.key === Qt.Key_Tab)
                picker.group = (picker.group + 1) % EmojiData.groups.length
            else if (event.key === Qt.Key_Backtab)
                picker.group = (picker.group + EmojiData.groups.length - 1) % EmojiData.groups.length
            else
                return
            event.accepted = true
        }
    }

    // Categories, with Recent first when there is any.
    RowLayout {
        Layout.fillWidth: true
        visible: !search.text
        spacing: 2

        CategoryButton {
            visible: picker.recent.length > 0
            glyph: "🕘"
            tip: Texts.tr("Frequently Used")
            categoryIndex: -1
        }
        Repeater {
            model: picker.groupIcons
            CategoryButton {
                required property string modelData
                required property int index
                glyph: modelData
                tip: picker.groupNames[index]
                categoryIndex: index
            }
        }
    }

    Label {
        Layout.fillWidth: true
        text: search.text ? Texts.tr("%1 results").arg(picker.shown.length)
            : picker.group < 0 ? Texts.tr("Frequently Used") : picker.groupNames[picker.group]
        color: picker.theme.muted
        font.family: picker.theme.font
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }

    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: 42
        cellHeight: 42
        model: picker.shown
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        ScrollBar.vertical: ScrollBar {}
        onCurrentIndexChanged: { if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain) }

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            width: grid.cellWidth
            height: grid.cellHeight
            Accessible.role: Accessible.Button
            Accessible.name: picker.portuguese ? modelData[2] : modelData[3]

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: 10
                color: GridView.isCurrentItem ? picker.theme.withAlpha(picker.theme.accent, 0.3)
                    : cellMouse.containsMouse ? picker.theme.raised : "transparent"
            }
            Text {
                anchors.centerIn: parent
                text: cell.modelData[0]
                font.pixelSize: 24
            }
            MouseArea {
                id: cellMouse
                anchors.fill: parent
                hoverEnabled: true
                onEntered: grid.currentIndex = cell.index
                onClicked: picker.choose(cell.modelData)
            }
        }

        Label {
            anchors.centerIn: parent
            visible: picker.shown.length === 0
            text: Texts.tr("No results")
            color: picker.theme.muted
            font.family: picker.theme.font
        }
    }

    // The highlighted emoji, large, with its name.
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Text {
            text: picker.current ? picker.current[0] : ""
            font.pixelSize: 30
        }
        Label {
            Layout.fillWidth: true
            text: picker.current ? (picker.portuguese ? picker.current[2] : picker.current[3]) : ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: picker.theme.text
            font.family: picker.theme.font
            font.pixelSize: 13
        }
        Label {
            text: Texts.tr("Enter to insert")
            color: picker.theme.muted
            font.family: picker.theme.font
            font.pixelSize: 11
        }
    }

    component CategoryButton: Button {
        id: button
        property string glyph
        property string tip
        property int categoryIndex: 0
        readonly property bool active: !search.text && picker.group === categoryIndex
        implicitWidth: 34
        implicitHeight: 32
        padding: 0
        focusPolicy: Qt.NoFocus
        Accessible.name: tip
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: tip
        onClicked: {
            picker.group = categoryIndex
            search.forceActiveFocus()
        }
        contentItem: Text {
            text: button.glyph
            font.pixelSize: 18
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: button.active ? 1 : 0.65
        }
        background: Rectangle {
            radius: 9
            color: button.active ? picker.theme.raised : button.hovered ? "#14ffffff" : "transparent"
        }
    }
}
