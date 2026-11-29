import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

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
    property bool quickLookOpen: false
    // The item Quick Look shows: the focused one, else the first selected.
    readonly property var quickLookEntry: entries[listing.currentIndex]
        ?? entries.find(entry => selected[entry.path]) ?? null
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

    // Copy and Cut put the files on the system clipboard, so other apps
    // can paste them. Whether they were cut is only known here.
    function copySelection(move: bool): void {
        if (selectedPaths.length) {
            clipboard = { paths: selectedPaths, move: move }
            ops.copyToClipboard(selectedPaths)
            message = (move ? Texts.tr("%1 item(s) ready to move") : Texts.tr("%1 item(s) copied"))
                .arg(selectedPaths.length)
        }
    }

    function pasteHere(): void {
        if (!inTrash)
            ops.readClipboard()
    }

    // Paste what's on the clipboard, whichever app put it there. Files cut
    // here are moved as long as the clipboard still holds them.
    function pasteFromClipboard(action: string, paths): void {
        if (!paths.length) {
            message = Texts.tr("There are no files to paste.")
            return
        }
        const sameAsCut = clipboard.move && clipboard.paths.length === paths.length
            && clipboard.paths.every((p, i) => p === paths[i])
        const move = action === "cut" || sameAsCut
        if (move)
            clipboard = { paths: [], move: false }
        transfer(paths, move ? "move" : "copy", path)
    }

    // Copy or move into a folder ("copy", "move", or "auto"). Only this
    // folder's names are known, so only drops here ask about conflicts;
    // elsewhere both are kept.
    function transfer(paths, mode: string, target: string): void {
        paths = paths.filter(p => p !== target && !target.startsWith(p + "/"))
        if (!paths.length)
            return
        const names = {}
        if (target === path) {
            for (const entry of entries)
                names[entry.name] = true
        }
        const conflicts = paths.filter(p => parentOf(p) !== target && names[p.slice(p.lastIndexOf("/") + 1)])
        if (conflicts.length)
            conflict.ask(paths, mode, conflicts)
        else
            ops.paste(paths, target, mode, "both")
    }

    // Files dropped from this or another app. Drags that propose a move
    // (ours do) move within a filesystem and copy across; drags from
    // other apps usually propose a copy.
    function dropInto(urls, target: string, proposedAction: int): void {
        const paths = []
        for (const url of urls) {
            const text = String(url)
            if (!text.startsWith("file://"))
                continue
            try {
                paths.push(decodeURIComponent(text.slice(7).replace(/^[^/]*/, "")).replace(/(.)\/+$/, "$1"))
            } catch (error) {}
        }
        if (!paths.length) {
            message = Texts.tr("Only files can be dropped here.")
            return
        }
        // Dropping on the Trash throws away, except what's already there.
        if (target === trashPath) {
            ops.trash(paths.filter(p => !p.startsWith(trashPath + "/")))
            return
        }
        transfer(paths, proposedAction === Qt.CopyAction ? "copy" : "auto", target)
    }

    function setSelection(next): void {
        selected = next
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

    function restoreSelection(): void {
        if (inTrash && selectedPaths.length) {
            ops.restore(selectedPaths)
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

    onPathChanged: {
        quickLookOpen = false
        ops.updateFreeSpace(path)
    }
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
        onAppsFound: (mime, defaultId, ids) => openWith.show(mime, defaultId, ids)
        onClipboardRead: (action, paths) => window.pasteFromClipboard(action, paths)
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
                ops: ops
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
                        onKeyboardMenuRequested: (index, x, y) => {
                            if (index >= 0 && !window.selected[window.entries[index].path])
                                window.select(index, 0)
                            contextMenu.popup(listing, x, y)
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
                                : window.entries.length === 1 ? Texts.tr("1 item") : Texts.tr("%1 items").arg(window.entries.length))
                                + (window.clipboard.paths.length ? "  ·  " + (window.clipboard.move
                                    ? Texts.tr("%1 to move").arg(window.clipboard.paths.length)
                                    : Texts.tr("%1 to copy").arg(window.clipboard.paths.length)) : ""))
                            color: window.message ? window.theme.accent : window.theme.muted
                            font.family: window.theme.font
                            font.pixelSize: 12
                        }
                        BusyIndicator {
                            visible: ops.busy && ops.progress < 0
                            running: visible
                            implicitWidth: 16
                            implicitHeight: 16
                        }
                        // Copy or move in progress, with a way to stop it.
                        Label {
                            visible: ops.progress >= 0
                            text: Texts.tr("%1: %2 of %3").arg(ops.currentJob)
                                .arg(listing.formatSize(ops.progressDone + ops.progressCurrent))
                                .arg(listing.formatSize(ops.progressTotal))
                            color: window.theme.muted
                            font.family: window.theme.font
                            font.pixelSize: 12
                        }
                        ProgressBar {
                            id: progressBar
                            visible: ops.progress >= 0
                            Layout.preferredWidth: 110
                            value: Math.max(0, ops.progress)
                            background: Rectangle {
                                implicitHeight: 5
                                radius: 3
                                color: window.theme.raised
                            }
                            contentItem: Item {
                                implicitHeight: 5
                                Rectangle {
                                    width: progressBar.visualPosition * parent.width
                                    height: parent.height
                                    radius: 3
                                    color: window.theme.accent
                                }
                            }
                        }
                        ToolButton {
                            visible: ops.busy && ops.currentJob !== ""
                            implicitWidth: 22
                            implicitHeight: 22
                            text: "✕"
                            ToolTip.visible: hovered
                            ToolTip.text: Texts.tr("Cancel")
                            onClicked: ops.cancel()
                            contentItem: Label {
                                text: parent.text
                                color: window.theme.muted
                                font.pixelSize: 11
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Rectangle {
                                radius: height / 2
                                color: parent.hovered ? window.theme.raised : "transparent"
                            }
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

        FilesMenuItem { text: Texts.tr("Open"); allowed: contextMenu.single !== null; onTriggered: window.activate(contextMenu.single) }
        FilesMenuItem { text: Texts.tr("Open With…"); shown: !window.inTrash; allowed: contextMenu.hasSelection; onTriggered: openWith.ask(window.selectedPaths) }
        FilesMenuItem { text: Texts.tr("Put Back"); shown: window.inTrash; allowed: contextMenu.hasSelection; onTriggered: window.restoreSelection() }
        MenuSeparator { visible: !window.inTrash }
        FilesMenuItem { text: Texts.tr("New Folder"); shown: !window.inTrash; onTriggered: nameDialog.ask("folder", "") }
        FilesMenuItem { text: Texts.tr("Rename…"); shown: !window.inTrash; allowed: contextMenu.single !== null; onTriggered: nameDialog.ask("rename", contextMenu.single.path) }
        FilesMenuItem { text: Texts.tr("Copy"); shown: !window.inTrash; allowed: contextMenu.hasSelection; onTriggered: window.copySelection(false) }
        FilesMenuItem { text: Texts.tr("Cut"); shown: !window.inTrash; allowed: contextMenu.hasSelection; onTriggered: window.copySelection(true) }
        FilesMenuItem { text: Texts.tr("Paste"); shown: !window.inTrash; onTriggered: window.pasteHere() }
        FilesMenuItem { text: Texts.tr("Copy Path"); allowed: contextMenu.hasSelection; onTriggered: Quickshell.clipboardText = window.selectedPaths.join("\n") }
        MenuSeparator {}
        FilesMenuItem { text: Texts.tr("Open Terminal Here"); shown: !window.inTrash; onTriggered: ops.openTerminal(window.path) }
        FilesMenuItem { text: Texts.tr("Move to Trash"); shown: !window.inTrash; allowed: contextMenu.hasSelection; danger: true; onTriggered: window.trashSelection() }
        FilesMenuItem { text: Texts.tr("Delete Permanently…"); allowed: contextMenu.hasSelection; danger: true; onTriggered: window.askDelete() }
        FilesMenuItem { text: Texts.tr("Empty Trash"); shown: window.inTrash; allowed: window.entries.length > 0; danger: true; onTriggered: window.askEmptyTrash() }

        background: Rectangle {
            implicitWidth: 220
            radius: 12
            color: window.theme.glassBase(Math.min(1, window.theme.opacity + 0.2))
            border.color: window.theme.outline
        }
    }

    // Hidden items are also disabled, so the arrow keys skip them.
    component FilesMenuItem: MenuItem {
        id: item
        property bool danger: false
        property bool shown: true
        property bool allowed: true
        visible: shown
        enabled: shown && allowed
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

    // ── Open With ────────────────────────────────────────
    // Lists the applications registered for the first selected item's
    // type, with the default first. "Always use" makes the choice the
    // default for that type through xdg-mime.
    Popup {
        id: openWith
        property var paths: []
        property string mime: ""
        property var apps: []
        property int choice: 0

        function ask(paths): void {
            openWith.paths = paths
            ops.findApps(paths[0])
        }

        function show(mime, defaultId, ids): void {
            const list = []
            const seen = {}
            for (const id of [defaultId].concat(ids)) {
                const entry = id && !seen[id] ? DesktopEntries.byId(id.replace(/\.desktop$/, "")) : null
                seen[id] = true
                if (entry && !entry.noDisplay)
                    list.push({ id: id.endsWith(".desktop") ? id : id + ".desktop", name: entry.name, icon: entry.icon, isDefault: id === defaultId })
            }
            openWith.mime = mime
            openWith.apps = list
            openWith.choice = 0
            alwaysUse.checked = false
            if (list.length)
                open()
            else
                window.message = Texts.tr("No applications open %1 files.").arg(mime || "?")
        }

        function accept(): void {
            const app = apps[choice]
            if (app)
                ops.openWith(app.id, paths, alwaysUse.checked && !app.isDefault, mime)
            close()
        }

        x: (window.width - width) / 2
        y: (window.height - height) / 4
        width: 360
        modal: true
        focus: true
        padding: 16
        onOpened: appList.forceActiveFocus()
        onClosed: listing.forceActiveFocus()
        background: Rectangle {
            radius: 18
            color: window.theme.glassBase(Math.min(1, window.theme.opacity + 0.22))
            border.color: window.theme.outline
        }

        contentItem: ColumnLayout {
            spacing: 10
            Label {
                Layout.fillWidth: true
                text: Texts.tr("Open “%1” with").arg(window.displayName(openWith.paths[0] ?? ""))
                    + (openWith.paths.length > 1 ? " " + Texts.tr("(+%1 more)").arg(openWith.paths.length - 1) : "")
                elide: Text.ElideMiddle
                color: window.theme.text
                font.family: window.theme.font
                font.pixelSize: 15
                font.bold: true
            }
            ListView {
                id: appList
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(contentHeight, 280)
                clip: true
                model: openWith.apps
                currentIndex: openWith.choice
                onCurrentIndexChanged: openWith.choice = currentIndex
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}
                delegate: ItemDelegate {
                    id: appRow
                    required property var modelData
                    required property int index
                    width: appList.width
                    height: 36
                    onClicked: openWith.choice = index
                    onDoubleClicked: { openWith.choice = index; openWith.accept() }
                    contentItem: RowLayout {
                        spacing: 10
                        IconImage {
                            implicitSize: 22
                            source: Quickshell.iconPath(appRow.modelData.icon, "application-x-executable")
                        }
                        Label {
                            Layout.fillWidth: true
                            text: appRow.modelData.name
                            elide: Text.ElideRight
                            color: window.theme.text
                            font.family: window.theme.font
                            font.pixelSize: 13
                            font.weight: appRow.index === openWith.choice ? Font.DemiBold : Font.Normal
                        }
                        Label {
                            visible: appRow.modelData.isDefault
                            text: Texts.tr("Default")
                            color: window.theme.muted
                            font.family: window.theme.font
                            font.pixelSize: 11
                        }
                    }
                    background: Rectangle {
                        radius: 9
                        color: appRow.index === openWith.choice ? window.theme.withAlpha(window.theme.accent, 0.28)
                            : appRow.hovered ? "#12ffffff" : "transparent"
                    }
                }
            }
            CheckBox {
                id: alwaysUse
                visible: openWith.mime !== "" && !(openWith.apps[openWith.choice]?.isDefault ?? true)
                text: Texts.tr("Always use for %1 files").arg(openWith.mime)
                font.family: window.theme.font
                font.pixelSize: 12
                contentItem: Label {
                    leftPadding: alwaysUse.indicator.width + 6
                    text: alwaysUse.text
                    elide: Text.ElideMiddle
                    color: window.theme.muted
                    font: alwaysUse.font
                    verticalAlignment: Text.AlignVCenter
                }
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                FilesButton { text: Texts.tr("Cancel"); onClicked: openWith.close() }
                FilesButton { text: Texts.tr("Open"); accent: true; onClicked: openWith.accept() }
            }
            Shortcut {
                sequences: ["Return", "Enter"]
                enabled: openWith.opened
                onActivated: openWith.accept()
            }
        }
    }

    // ── Name conflicts on paste or drop ──────────────────
    Popup {
        id: conflict
        property var paths: []
        property string mode: "copy"
        property var conflicts: []

        function ask(paths, mode: string, conflicts): void {
            conflict.paths = paths
            conflict.mode = mode
            conflict.conflicts = conflicts
            open()
        }

        function choose(policy: string): void {
            ops.paste(paths, window.path, mode, policy)
            close()
        }

        x: (window.width - width) / 2
        y: (window.height - height) / 3
        width: 380
        modal: true
        focus: true
        padding: 16
        onOpened: keepBoth.forceActiveFocus()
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
                text: conflict.conflicts.length === 1
                    ? Texts.tr("“%1” already exists in this folder.").arg(window.displayName(conflict.conflicts[0] ?? ""))
                    : Texts.tr("%1 items already exist in this folder.").arg(conflict.conflicts.length)
                wrapMode: Text.WordWrap
                color: window.theme.text
                font.family: window.theme.font
                font.pixelSize: 14
            }
            Label {
                Layout.fillWidth: true
                text: Texts.tr("Replacing deletes what's there now.")
                wrapMode: Text.WordWrap
                color: window.theme.muted
                font.family: window.theme.font
                font.pixelSize: 12
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                FilesButton { text: Texts.tr("Skip"); onClicked: conflict.choose("skip") }
                FilesButton { text: Texts.tr("Replace"); danger: true; onClicked: conflict.choose("replace") }
                FilesButton { id: keepBoth; text: Texts.tr("Keep Both"); accent: true; onClicked: conflict.choose("both") }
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
    FilesQuickLook {
        anchors.fill: parent
        z: 50
        theme: window.theme
        files: window
        ops: ops
        view: listing
        entry: window.quickLookEntry
        open: window.quickLookOpen
        onCloseRequested: {
            window.quickLookOpen = false
            listing.forceActiveFocus()
        }
    }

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
