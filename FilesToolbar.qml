import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel

Item {
    id: toolbar

    required property var theme
    required property var files
    required property var ops
    property bool editing: false

    implicitHeight: 48

    // Path segments for the breadcrumb, starting at Home when inside it.
    readonly property var crumbs: {
        const path = files.path
        const home = files.home
        let base = ""
        let rest = path
        const list = []
        if (path === files.trashPath) {
            return [{ name: Texts.tr("Trash"), path: path }]
        } else if (path === home || path.startsWith(home + "/")) {
            list.push({ name: Texts.tr("Home"), path: home })
            base = home
            rest = path.slice(home.length)
        } else {
            list.push({ name: Texts.tr("Computer"), path: "/" })
        }
        for (const part of rest.split("/").filter(Boolean)) {
            base += "/" + part
            list.push({ name: part, path: base })
        }
        return list
    }

    function editPath(): void {
        editing = true
        pathField.text = files.path
        pathField.forceActiveFocus()
        pathField.selectAll()
    }

    // Clear the field when the window resets the search (for example on navigation).
    Connections {
        target: toolbar.files
        function onSearchTextChanged() {
            if (search.text !== toolbar.files.searchText)
                search.text = toolbar.files.searchText
        }
    }

    function focusSearch(): void {
        search.forceActiveFocus()
        search.selectAll()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        anchors.rightMargin: 10
        spacing: 4

        BarTool { glyph: "‹"; tip: Texts.tr("Back"); enabled: toolbar.files.back.length > 0; onClicked: toolbar.files.goBack() }
        BarTool { glyph: "›"; tip: Texts.tr("Forward"); enabled: toolbar.files.forward.length > 0; onClicked: toolbar.files.goForward() }
        BarTool { glyph: "⌃"; tip: Texts.tr("Enclosing Folder"); enabled: toolbar.files.path !== "/"; onClicked: toolbar.files.goUp() }

        // Breadcrumb, or a text field while editing the path.
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 6

            Flickable {
                id: crumbFlick
                anchors.fill: parent
                visible: !toolbar.editing
                contentWidth: crumbRow.implicitWidth
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                onContentWidthChanged: contentX = Math.max(0, contentWidth - width)

                // A click beside the breadcrumb edits the path.
                MouseArea {
                    z: -1
                    width: Math.max(crumbFlick.width, crumbFlick.contentWidth)
                    height: crumbFlick.height
                    onClicked: toolbar.editPath()
                }

                Row {
                    id: crumbRow
                    height: parent.height
                    spacing: 0

                    Repeater {
                        model: toolbar.crumbs
                        Row {
                            id: crumb
                            required property var modelData
                            required property int index
                            height: crumbRow.height

                            Label {
                                visible: crumb.index > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "›"
                                color: toolbar.theme.muted
                                font.family: toolbar.theme.font
                                font.pixelSize: 14
                                leftPadding: 2
                                rightPadding: 2
                            }
                            Button {
                                id: crumbButton
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property bool last: crumb.index === toolbar.crumbs.length - 1
                                horizontalPadding: 7
                                verticalPadding: 4
                                text: crumb.modelData.name
                                onClicked: toolbar.files.navigate(crumb.modelData.path, false)
                                contentItem: Label {
                                    text: crumbButton.text
                                    color: crumbButton.last ? toolbar.theme.text : toolbar.theme.muted
                                    font.family: toolbar.theme.font
                                    font.pixelSize: 13
                                    font.weight: crumbButton.last ? Font.DemiBold : Font.Normal
                                }
                                background: Rectangle {
                                    radius: 7
                                    color: crumbButton.hovered ? toolbar.theme.raised : "transparent"
                                }
                            }
                        }
                    }
                }
            }

            TextField {
                id: pathField
                anchors.fill: parent
                anchors.topMargin: 7
                anchors.bottomMargin: 7
                visible: toolbar.editing
                color: toolbar.theme.text
                font.family: toolbar.theme.font
                font.pixelSize: 13
                selectByMouse: true
                background: Rectangle {
                    radius: 9
                    color: toolbar.theme.raised
                    border.color: toolbar.theme.accent
                }
                Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape
                Keys.onEscapePressed: toolbar.editing = false
                onActiveFocusChanged: { if (!activeFocus) toolbar.editing = false }
                onAccepted: {
                    let target = text.trim().replace(/^~(?=\/|$)/, toolbar.files.home)
                    toolbar.editing = false
                    if (target)
                        toolbar.ops.checkPath(target)
                }
            }
        }

        Button {
            id: emptyTrash
            visible: toolbar.files.inTrash
            enabled: toolbar.files.entries.length > 0
            text: Texts.tr("Empty Trash")
            horizontalPadding: 12
            verticalPadding: 5
            onClicked: toolbar.files.askEmptyTrash()
            contentItem: Label {
                text: emptyTrash.text
                color: emptyTrash.enabled ? toolbar.theme.danger : toolbar.theme.muted
                font.family: toolbar.theme.font
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: height / 2
                color: emptyTrash.hovered ? toolbar.theme.raised : "transparent"
                border.color: "#16ffffff"
            }
        }

        BarTool {
            glyph: "▦"
            tip: Texts.tr("Icons")
            checked: !toolbar.files.listMode
            onClicked: toolbar.files.listMode = false
        }
        BarTool {
            glyph: "☰"
            tip: Texts.tr("List")
            checked: toolbar.files.listMode
            onClicked: toolbar.files.listMode = true
        }
        BarTool {
            id: optionsButton
            glyph: "⋯"
            tip: Texts.tr("View Options")
            onClicked: optionsMenu.popup(optionsButton, 0, optionsButton.height + 4)
        }

        TextField {
            id: search
            Layout.preferredWidth: 190
            implicitHeight: 30
            placeholderText: Texts.tr("Search")
            placeholderTextColor: toolbar.theme.muted
            color: toolbar.theme.text
            font.family: toolbar.theme.font
            font.pixelSize: 13
            leftPadding: 28
            selectByMouse: true
            onTextEdited: toolbar.files.searchText = text
            Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape && text !== ""
            Keys.onEscapePressed: toolbar.files.searchText = ""
            Keys.onDownPressed: toolbar.files.focusListing()
            onAccepted: toolbar.files.focusListing()
            background: Rectangle {
                radius: height / 2
                color: toolbar.theme.raised
                border.color: search.activeFocus ? toolbar.theme.accent : "#16ffffff"

                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⌕"
                    color: toolbar.theme.muted
                    font.pixelSize: 15
                }
            }
        }
    }

    Menu {
        id: optionsMenu
        OptionItem { text: Texts.tr("Show Hidden Files"); checkable: true; checked: toolbar.files.showHidden; onTriggered: toolbar.files.showHidden = !toolbar.files.showHidden }
        MenuSeparator {}
        OptionItem { text: Texts.tr("Sort by Name"); checkable: true; checked: toolbar.files.sortField === FolderListModel.Name; onTriggered: toolbar.files.sortField = FolderListModel.Name }
        OptionItem { text: Texts.tr("Sort by Date Modified"); checkable: true; checked: toolbar.files.sortField === FolderListModel.Time; onTriggered: toolbar.files.sortField = FolderListModel.Time }
        OptionItem { text: Texts.tr("Sort by Size"); checkable: true; checked: toolbar.files.sortField === FolderListModel.Size; onTriggered: toolbar.files.sortField = FolderListModel.Size }
        OptionItem { text: Texts.tr("Sort by Kind"); checkable: true; checked: toolbar.files.sortField === FolderListModel.Type; onTriggered: toolbar.files.sortField = FolderListModel.Type }
        MenuSeparator {}
        OptionItem { text: Texts.tr("Reverse Order"); checkable: true; checked: toolbar.files.sortReversed; onTriggered: toolbar.files.sortReversed = !toolbar.files.sortReversed }

        background: Rectangle {
            implicitWidth: 220
            radius: 12
            color: toolbar.theme.glassBase(Math.min(1, toolbar.theme.opacity + 0.2))
            border.color: toolbar.theme.outline
        }
    }

    component OptionItem: MenuItem {
        id: option
        implicitHeight: 30
        indicator: Label {
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            text: option.checked ? "✓" : ""
            color: toolbar.theme.accent
            font.pixelSize: 13
        }
        contentItem: Label {
            leftPadding: 22
            text: option.text
            color: toolbar.theme.text
            font.family: toolbar.theme.font
            font.pixelSize: 13
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 8
            color: option.highlighted ? toolbar.theme.raised : "transparent"
        }
    }

    component BarTool: Button {
        id: tool
        property string glyph
        property string tip
        implicitWidth: 30
        implicitHeight: 30
        padding: 0
        Accessible.name: tip
        ToolTip.visible: hovered && tip !== ""
        ToolTip.delay: 600
        ToolTip.text: tip
        contentItem: Label {
            text: tool.glyph
            color: tool.enabled ? toolbar.theme.text : toolbar.theme.muted
            opacity: tool.enabled ? 1 : 0.5
            font.pixelSize: tool.glyph === "‹" || tool.glyph === "›" ? 22 : 15
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 8
            color: tool.checked ? toolbar.theme.raised
                : tool.hovered || tool.down ? "#14ffffff" : "transparent"
        }
    }
}
