import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Wayland

FloatingWindow {
    id: window

    required property var theme
    required property string startPath
    signal windowClosed()

    readonly property string home: Quickshell.env("HOME")
    readonly property string trashPath: (Quickshell.env("XDG_DATA_HOME") || home + "/.local/share") + "/Trash/files"
    property string path: startPath
    property var back: []
    property var forward: []
    property string searchText: ""
    property bool showHidden: false
    property bool listMode: false
    property int sortField: FolderListModel.Name
    property bool sortReversed: false
    property var entries: []
    property var selected: ({})
    property int anchorIndex: -1
    property var clipboard: ({ paths: [], move: false })
    property string message: ""
    readonly property bool inTrash: path === trashPath
    readonly property var selectedPaths: entries.filter(entry => selected[entry.path]).map(entry => entry.path)

    title: Texts.tr("Files") + " · " + displayName(path)
    implicitWidth: 980
    implicitHeight: 620
    color: "transparent"
    BackgroundEffect.blurRegion: theme.blur ? blurRegion : null
    Region { id: blurRegion; item: background; radius: background.radius }
    onVisibleChanged: { if (!visible) windowClosed() }

    function fileUrl(path: string): string {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    function displayName(path: string): string {
        if (path === home)
            return Texts.tr("Home")
        if (path === trashPath)
            return Texts.tr("Trash")
        if (path === "/")
            return Texts.tr("Computer")
        return path.slice(path.lastIndexOf("/") + 1)
    }

    function parentOf(path: string): string {
        const index = path.lastIndexOf("/")
        return index <= 0 ? "/" : path.slice(0, index)
    }

    function join(directory: string, name: string): string {
        return (directory === "/" ? "" : directory) + "/" + name
    }

    function navigate(target: string, keepHistory: bool): void {
        target = target.length > 1 ? target.replace(/\/+$/, "") : target
        if (!target || target === path)
            return
        if (!keepHistory) {
            back = back.concat([path])
            forward = []
        }
        path = target
        searchText = ""
        selected = {}
        anchorIndex = -1
    }

    function goBack(): void {
        if (!back.length)
            return
        forward = [path].concat(forward)
        const target = back[back.length - 1]
        back = back.slice(0, -1)
        navigate(target, true)
    }

    function goForward(): void {
        if (!forward.length)
            return
        back = back.concat([path])
        const target = forward[0]
        forward = forward.slice(1)
        navigate(target, true)
    }

    function goUp(): void {
        if (path !== "/")
            navigate(parentOf(path), false)
    }

    function activate(entry): void {
        if (!entry)
            return
        if (entry.isDir)
            navigate(entry.path, false)
        else
            ops.open(entry.path)
    }

    // Click, Ctrl+click and Shift+click selection, like a desktop file manager.
    function select(index: int, modifiers: int): void {
        const entry = entries[index]
        if (!entry)
            return
        let next = {}
        if (modifiers & Qt.ShiftModifier && anchorIndex >= 0) {
            if (modifiers & Qt.ControlModifier)
                next = Object.assign({}, selected)
            const from = Math.min(anchorIndex, index)
            const to = Math.max(anchorIndex, index)
            for (let i = from; i <= to; i++)
                next[entries[i].path] = true
        } else if (modifiers & Qt.ControlModifier) {
            next = Object.assign({}, selected)
            if (next[entry.path])
                delete next[entry.path]
            else
                next[entry.path] = true
            anchorIndex = index
        } else {
            next[entry.path] = true
            anchorIndex = index
        }
        selected = next
        listing.currentIndex = index
    }

    function selectAll(): void {
        const next = {}
        for (const entry of entries)
            next[entry.path] = true
        selected = next
    }

    function copySelection(move: bool): void {
        if (selectedPaths.length) {
            clipboard = { paths: selectedPaths, move: move }
            message = (move ? Texts.tr("%1 item(s) ready to move") : Texts.tr("%1 item(s) copied"))
                .arg(selectedPaths.length)
        }
    }

    function pasteHere(): void {
        if (!clipboard.paths.length || inTrash)
            return
        ops.paste(clipboard.paths, path, clipboard.move)
        if (clipboard.move)
            clipboard = { paths: [], move: false }
    }

    // Items already in the Trash can only be deleted for good.
    function trashSelection(): void {
        if (inTrash)
            askDelete()
        else if (selectedPaths.length) {
            ops.trash(selectedPaths)
            selected = {}
        }
    }

    function askDelete(): void {
        if (selectedPaths.length)
            confirm.ask("delete", selectedPaths)
    }

    function renameRequested(target: string): void {
        nameDialog.ask("rename", target)
    }

    function askEmptyTrash(): void {
        confirm.ask("empty", [])
    }

    function focusListing(): void {
        listing.forceActiveFocus()
    }

    function rebuild(): void {
        const items = []
        const needle = searchText.trim().toLowerCase()
        for (let i = 0; i < folder.count; i++) {
            const name = folder.get(i, "fileName")
            if (needle && !name.toLowerCase().includes(needle))
                continue
            items.push({
                name: name,
                path: folder.get(i, "filePath"),
                url: folder.get(i, "fileUrl"),
                isDir: folder.get(i, "fileIsDir"),
                size: folder.get(i, "fileSize"),
                modified: folder.get(i, "fileModified"),
                suffix: String(folder.get(i, "fileSuffix")).toLowerCase()
            })
        }
        entries = items
        // Drop selected paths that are gone.
        const next = {}
        for (const entry of items) {
            if (selected[entry.path])
                next[entry.path] = true
        }
        selected = next
    }

    onPathChanged: ops.updateFreeSpace(path)
    onSearchTextChanged: Qt.callLater(rebuild)
    Component.onCompleted: ops.updateFreeSpace(path)

    FolderListModel {
        id: folder
        folder: window.fileUrl(window.path)
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: window.showHidden
        sortField: window.sortField
        sortReversed: window.sortReversed
        sortCaseSensitive: false
        caseSensitive: false
        onCountChanged: Qt.callLater(window.rebuild)
        onStatusChanged: Qt.callLater(window.rebuild)
    }

    FilesOps {
        id: ops
        onFailed: message => window.message = message
        onPathChecked: (target, isDirectory) => {
            if (isDirectory)
                window.navigate(target, false)
            else
                window.message = Texts.tr("Folder not found: %1").arg(target)
        }
    }

    Timer {
        interval: 4500
        running: window.message !== ""
        onTriggered: window.message = ""
    }

    GlassPane {
        id: background
        anchors.fill: parent
        radius: 12
        theme: window.theme
        baseOpacity: Math.min(1, window.theme.opacity + 0.12)

        RowLayout {
            anchors.fill: parent
            spacing: 0

            FilesSidebar {
                Layout.preferredWidth: 206
                Layout.fillHeight: true
                theme: window.theme
                files: window
            }

            // The card: toolbar, listing and status bar.
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: 8
                Layout.leftMargin: 0
                radius: 10
                color: "#2e0b111c"
                border.color: "#12ffffff"

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0

                    FilesToolbar {
                        id: toolbar
                        Layout.fillWidth: true
                        theme: window.theme
                        files: window
                        ops: ops
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#14ffffff" }

                    FilesView {
                        id: listing
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        theme: window.theme
                        files: window
                        focus: true
                        onContextMenuRequested: (index, x, y) => {
                            if (index >= 0 && !window.selected[window.entries[index].path])
                                window.select(index, 0)
                            else if (index < 0)
                                window.selected = {}
                            contextMenu.popup()
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: "#14ffffff" }

                    // Status bar
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 28
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        spacing: 8

                        Label {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: window.message || ((window.selectedPaths.length
                                ? Texts.tr("%1 of %2 selected").arg(window.selectedPaths.length).arg(window.entries.length)
                                : Texts.tr("%1 items").arg(window.entries.length))
                                + (window.clipboard.paths.length ? "  ·  " + (window.clipboard.move
                                    ? Texts.tr("%1 to move").arg(window.clipboard.paths.length)
                                    : Texts.tr("%1 to copy").arg(window.clipboard.paths.length)) : ""))
                            color: window.message ? window.theme.accent : window.theme.muted
                            font.family: window.theme.font
                            font.pixelSize: 12
                        }
                        BusyIndicator {
                            visible: ops.busy
                            running: ops.busy
                            implicitWidth: 16
                            implicitHeight: 16
                        }
                        // In the Trash, the free space gives way to Empty Trash.
                        Button {
                            id: emptyTrash
                            visible: window.inTrash
                            enabled: window.entries.length > 0
                            text: Texts.tr("Empty Trash")
                            horizontalPadding: 10
                            verticalPadding: 2
                            onClicked: window.askEmptyTrash()
                            contentItem: Label {
                                text: emptyTrash.text
                                color: emptyTrash.enabled ? window.theme.danger : window.theme.muted
                                font.family: window.theme.font
                                font.pixelSize: 12
                            }
                            background: Rectangle {
                                radius: height / 2
                                color: emptyTrash.hovered ? window.theme.raised : "transparent"
                                border.color: "#16ffffff"
                            }
                        }
                        Label {
                            visible: ops.freeSpace !== "" && !window.inTrash
                            text: Texts.tr("%1 available").arg(ops.freeSpace)
                            color: window.theme.muted
                            font.family: window.theme.font
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }
    }

    // ── Context menu ─────────────────────────────────────
    Menu {
        id: contextMenu
        readonly property bool hasSelection: window.selectedPaths.length > 0
        readonly property var single: window.selectedPaths.length === 1
            ? window.entries.find(entry => entry.path === window.selectedPaths[0]) : null

        FilesMenuItem { text: Texts.tr("Open"); enabled: contextMenu.single !== null; onTriggered: window.activate(contextMenu.single) }
        MenuSeparator { visible: !window.inTrash }
        FilesMenuItem { text: Texts.tr("New Folder"); visible: !window.inTrash; onTriggered: nameDialog.ask("folder", "") }
        FilesMenuItem { text: Texts.tr("Rename…"); visible: !window.inTrash; enabled: contextMenu.single !== null; onTriggered: nameDialog.ask("rename", contextMenu.single.path) }
        FilesMenuItem { text: Texts.tr("Copy"); visible: !window.inTrash; enabled: contextMenu.hasSelection; onTriggered: window.copySelection(false) }
        FilesMenuItem { text: Texts.tr("Cut"); visible: !window.inTrash; enabled: contextMenu.hasSelection; onTriggered: window.copySelection(true) }
        FilesMenuItem { text: Texts.tr("Paste"); visible: !window.inTrash; enabled: window.clipboard.paths.length > 0; onTriggered: window.pasteHere() }
        FilesMenuItem { text: Texts.tr("Copy Path"); enabled: contextMenu.hasSelection; onTriggered: Quickshell.clipboardText = window.selectedPaths.join("\n") }
        MenuSeparator {}
        FilesMenuItem { text: Texts.tr("Open Terminal Here"); visible: !window.inTrash; onTriggered: ops.openTerminal(window.path) }
        FilesMenuItem { text: Texts.tr("Move to Trash"); visible: !window.inTrash; enabled: contextMenu.hasSelection; danger: true; onTriggered: window.trashSelection() }
        FilesMenuItem { text: Texts.tr("Delete Permanently…"); enabled: contextMenu.hasSelection; danger: true; onTriggered: window.askDelete() }
        FilesMenuItem { text: Texts.tr("Empty Trash"); visible: window.inTrash; enabled: window.entries.length > 0; danger: true; onTriggered: window.askEmptyTrash() }

        background: Rectangle {
            implicitWidth: 220
            radius: 12
            color: window.theme.glassBase(Math.min(1, window.theme.opacity + 0.2))
            border.color: window.theme.outline
        }
    }

    component FilesMenuItem: MenuItem {
        id: item
        property bool danger: false
        height: visible ? implicitHeight : 0
        implicitHeight: 30
        contentItem: Label {
            text: item.text
            color: !item.enabled ? window.theme.muted : item.danger ? window.theme.danger : window.theme.text
            opacity: item.enabled ? 1 : 0.6
            font.family: window.theme.font
            font.pixelSize: 13
            verticalAlignment: Text.AlignVCenter
            leftPadding: 6
        }
        background: Rectangle {
            radius: 8
            color: item.highlighted && item.enabled ? window.theme.raised : "transparent"
        }
    }

    // ── Name dialog (new folder, rename) ─────────────────
    Popup {
        id: nameDialog
        property string mode: "folder"
        property string target: ""
        x: (window.width - width) / 2
        y: (window.height - height) / 3
        width: 340
        modal: true
        focus: true
        padding: 16

        function ask(mode: string, target: string): void {
            nameDialog.mode = mode
            nameDialog.target = target
            nameField.text = mode === "rename" ? target.slice(target.lastIndexOf("/") + 1) : Texts.tr("New Folder")
            open()
            nameField.forceActiveFocus()
            const dot = nameField.text.lastIndexOf(".")
            nameField.select(0, mode === "rename" && dot > 0 ? dot : nameField.text.length)
        }

        function accept(): void {
            const name = nameField.text.trim()
            if (!name || name === "." || name === ".." || name.includes("/")) {
                window.message = Texts.tr("Use a name without \"/\".")
                return
            }
            if (mode === "rename")
                ops.rename(target, name)
            else
                ops.makeFolder(window.path, name)
            close()
        }

        onClosed: listing.forceActiveFocus()

        background: Rectangle {
            radius: 18
            color: window.theme.glassBase(Math.min(1, window.theme.opacity + 0.22))
            border.color: window.theme.outline
        }

        contentItem: ColumnLayout {
            spacing: 12
            Label {
                text: nameDialog.mode === "rename" ? Texts.tr("Rename") : Texts.tr("New Folder")
                color: window.theme.text
                font.family: window.theme.font
                font.pixelSize: 15
                font.bold: true
            }
            TextField {
                id: nameField
                Layout.fillWidth: true
                implicitHeight: 36
                color: window.theme.text
                font.family: window.theme.font
                selectByMouse: true
                background: Rectangle {
                    radius: 10
                    color: window.theme.raised
                    border.color: nameField.activeFocus ? window.theme.accent : window.theme.outline
                }
                onAccepted: nameDialog.accept()
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                FilesButton { text: Texts.tr("Cancel"); onClicked: nameDialog.close() }
                FilesButton { text: nameDialog.mode === "rename" ? Texts.tr("Rename") : Texts.tr("Create"); accent: true; onClicked: nameDialog.accept() }
            }
        }
    }

    // Confirmation before anything is deleted for good: emptying the
    // Trash, or Shift+Delete on a selection.
    Popup {
        id: confirm
        property string mode: "empty"
        property var paths: []

        function ask(mode: string, paths): void {
            confirm.mode = mode
            confirm.paths = paths
            open()
        }

        function accept(): void {
            if (mode === "empty")
                ops.emptyTrash()
            else {
                ops.remove(paths)
                window.selected = {}
            }
            close()
        }
        onOpened: confirmButton.forceActiveFocus()

        x: (window.width - width) / 2
        y: (window.height - height) / 3
        width: 340
        modal: true
        focus: true
        padding: 16
        onClosed: listing.forceActiveFocus()
        background: Rectangle {
            radius: 18
            color: window.theme.glassBase(Math.min(1, window.theme.opacity + 0.22))
            border.color: window.theme.outline
        }
        contentItem: ColumnLayout {
            spacing: 12
            Label {
                Layout.fillWidth: true
                text: confirm.mode === "empty" ? Texts.tr("Permanently delete all items in the Trash?")
                    : confirm.paths.length === 1
                    ? Texts.tr("Permanently delete “%1”? This can't be undone.").arg(window.displayName(confirm.paths[0] ?? ""))
                    : Texts.tr("Permanently delete %1 items? This can't be undone.").arg(confirm.paths.length)
                wrapMode: Text.WordWrap
                color: window.theme.text
                font.family: window.theme.font
                font.pixelSize: 14
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                FilesButton { text: Texts.tr("Cancel"); onClicked: confirm.close() }
                FilesButton {
                    id: confirmButton
                    text: confirm.mode === "empty" ? Texts.tr("Empty Trash") : Texts.tr("Delete")
                    danger: true
                    onClicked: confirm.accept()
                }
            }
        }
    }

    component FilesButton: Button {
        id: button
        property bool accent: false
        property bool danger: false
        horizontalPadding: 14
        verticalPadding: 6
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        contentItem: Label {
            text: button.text
            color: button.danger ? window.theme.danger : window.theme.text
            font.family: window.theme.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: button.hovered || button.down ? "#40e2eaff" : window.theme.raised
            border.color: button.accent || button.activeFocus ? window.theme.accent : "#16ffffff"
        }
    }

    // ── Keyboard shortcuts ───────────────────────────────
    Shortcut { sequences: ["Alt+Left", "Back"]; onActivated: window.goBack() }
    Shortcut { sequences: ["Alt+Right", "Forward"]; onActivated: window.goForward() }
    Shortcut { sequence: "Alt+Up"; onActivated: window.goUp() }
    Shortcut { sequence: "Alt+Home"; onActivated: window.navigate(window.home, false) }
    Shortcut { sequence: "Ctrl+L"; onActivated: toolbar.editPath() }
    Shortcut { sequence: "Ctrl+F"; onActivated: toolbar.focusSearch() }
    Shortcut { sequence: "Ctrl+H"; onActivated: window.showHidden = !window.showHidden }
    Shortcut { sequence: "Ctrl+1"; onActivated: window.listMode = false }
    Shortcut { sequence: "Ctrl+2"; onActivated: window.listMode = true }
    Shortcut { sequence: "Ctrl+Shift+N"; enabled: !window.inTrash; onActivated: nameDialog.ask("folder", "") }
    Shortcut { sequence: "Ctrl+W"; onActivated: Qt.quit() }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }
}
