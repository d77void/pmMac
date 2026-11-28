import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Widgets

FocusScope {
    id: view

    required property var theme
    required property var files
    property int currentIndex: -1
    property string typed: ""

    signal contextMenuRequested(int index, real x, real y)
    // From the Menu key or Shift+F10: x and y are in this item, at the
    // focused entry.
    signal keyboardMenuRequested(int index, real x, real y)

    readonly property var imageSuffixes: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif", "jxl"]
    readonly property var kinds: ({
        image: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg", "avif", "jxl", "tif", "tiff", "heic", "ico"],
        audio: ["mp3", "flac", "ogg", "opus", "wav", "m4a", "aac"],
        video: ["mp4", "mkv", "webm", "avi", "mov", "m4v"],
        archive: ["zip", "tar", "gz", "xz", "zst", "bz2", "7z", "rar", "tgz"],
        pdf: ["pdf"],
        script: ["sh", "py", "js", "qml", "c", "h", "cpp", "rs", "go", "lua", "kdl", "toml", "json", "yml", "yaml", "nix"],
        document: ["odt", "doc", "docx", "rtf"],
        spreadsheet: ["ods", "xls", "xlsx", "csv"],
        presentation: ["odp", "ppt", "pptx"]
    })

    onCurrentIndexChanged: {
        grid.currentIndex = currentIndex
        list.currentIndex = currentIndex
    }

    function iconName(entry): string {
        if (entry.isDir)
            return "folder"
        const s = entry.suffix
        if (kinds.image.includes(s)) return "image-x-generic"
        if (kinds.audio.includes(s)) return "audio-x-generic"
        if (kinds.video.includes(s)) return "video-x-generic"
        if (kinds.archive.includes(s)) return "package-x-generic"
        if (kinds.pdf.includes(s)) return "application-pdf"
        if (kinds.script.includes(s)) return "text-x-script"
        if (kinds.document.includes(s)) return "x-office-document"
        if (kinds.spreadsheet.includes(s)) return "x-office-spreadsheet"
        if (kinds.presentation.includes(s)) return "x-office-presentation"
        if (s === "desktop") return "application-x-desktop"
        return "text-x-generic"
    }

    function hasThumbnail(entry): bool {
        return !entry.isDir && imageSuffixes.includes(entry.suffix) && entry.size < 25 * 1000 * 1000
    }

    function formatSize(bytes: real): string {
        if (bytes < 1000)
            return Texts.tr("%1 bytes").arg(bytes)
        const units = ["KB", "MB", "GB", "TB"]
        let value = bytes
        let unit = -1
        do {
            value /= 1000
            unit++
        } while (value >= 1000 && unit < units.length - 1)
        return Number(value).toLocaleString(Texts.dateLocale, "f", value < 10 ? 1 : 0) + " " + units[unit]
    }

    function formatDate(date): string {
        return date ? date.toLocaleString(Texts.dateLocale, Locale.ShortFormat) : ""
    }

    function pressed(index: int, mouse): void {
        view.forceActiveFocus()
        if (mouse.button === Qt.RightButton) {
            contextMenuRequested(index, mouse.x, mouse.y)
        } else if (index < 0) {
            if (!(mouse.modifiers & Qt.ControlModifier))
                files.selected = {}
        } else if (!(files.selected[files.entries[index].path]
                     && !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))) {
            files.select(index, mouse.modifiers)
        } else {
            currentIndex = index
        }
    }

    function released(index: int, mouse): void {
        // A plain click on an item that was already part of a selection
        // narrows the selection to it; a drag of the selection doesn't.
        if (!dragged && mouse.button === Qt.LeftButton && index >= 0 && !(mouse.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                && files.selectedPaths.length > 1 && files.selected[files.entries[index].path])
            files.select(index, 0)
    }

    // Arrow keys move the selection. Shift extends it from the anchor,
    // and Ctrl moves only the focus, so Ctrl+Space can add items one by one.
    function move(delta: int, modifiers: int): void {
        if (!files.entries.length)
            return
        const start = currentIndex < 0 ? (delta > 0 ? -1 : files.entries.length) : currentIndex
        goTo(Math.max(0, Math.min(files.entries.length - 1, start + delta)), modifiers)
    }

    function goTo(index: int, modifiers: int): void {
        if (modifiers & Qt.ShiftModifier) {
            if (files.anchorIndex < 0)
                files.anchorIndex = Math.max(0, currentIndex)
            files.select(index, Qt.ShiftModifier)
        } else if (modifiers & Qt.ControlModifier) {
            currentIndex = index
        } else {
            files.select(index, 0)
        }
    }

    // ── Drag and drop ────────────────────────────────────
    // Dragging items hands their URIs to the compositor, so they can be
    // dropped here or in any other app. Drops land in the folder under
    // the pointer, or in this folder.
    property var dragUrls: []
    property bool dragged: false

    function beginDrag(index: int): void {
        const entry = files.entries[index]
        if (!entry || files.inTrash)
            return
        if (!files.selected[entry.path])
            files.select(index, 0)
        dragged = true
        dragUrls = files.selectedPaths.map(path => files.fileUrl(path))
        dragSource.iconName = iconName(entry)
        dragSource.Drag.active = true
    }

    function dropped(drop, target: string): void {
        files.dropInto(drop.urls, target, drop.proposedAction)
        // Report a copy, so the source never deletes anything itself.
        drop.accept(Qt.CopyAction)
    }

    Item {
        id: dragSource
        property string iconName: ""
        width: 1
        height: 1
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        Drag.mimeData: ({ "text/uri-list": view.dragUrls.join("\r\n") })
        Drag.imageSource: iconName ? Quickshell.iconPath(iconName, "text-x-generic") : ""
        Drag.onDragFinished: dragSource.Drag.active = false
    }

    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: drop => view.dropped(drop, view.files.path)
    }

    // ── Rubber band selection ────────────────────────────
    // Selects the items a dragged rectangle touches, in the coordinates
    // of the grid or list content. Ctrl adds to the selection.
    function band(a, b, base): void {
        const left = Math.min(a.x, b.x), right = Math.max(a.x, b.x)
        const top = Math.min(a.y, b.y), bottom = Math.max(a.y, b.y)
        const next = Object.assign({}, base)
        const entries = files.entries
        if (files.listMode) {
            const first = Math.max(0, Math.floor(top / 28))
            const last = Math.min(entries.length - 1, Math.floor(bottom / 28))
            for (let i = first; i <= last; i++)
                next[entries[i].path] = true
        } else {
            const columns = Math.max(1, Math.floor(grid.width / grid.cellWidth))
            for (let i = 0; i < entries.length; i++) {
                const x = (i % columns) * grid.cellWidth + 4
                const y = Math.floor(i / columns) * grid.cellHeight + 4
                if (x < right && x + grid.cellWidth - 8 > left && y < bottom && y + grid.cellHeight - 8 > top)
                    next[entries[i].path] = true
            }
        }
        files.setSelection(next)
    }

    Timer {
        id: typedReset
        interval: 900
        onTriggered: view.typed = ""
    }

    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier
        const extend = event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier)
        const columns = files.listMode ? 1 : Math.max(1, Math.floor(grid.width / grid.cellWidth))
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (files.selectedPaths.length === 1)
                files.activate(files.entries.find(entry => entry.path === files.selectedPaths[0]))
            else
                files.activate(files.entries[currentIndex])
        } else if (event.key === Qt.Key_Backspace) {
            files.goUp()
        } else if (event.key === Qt.Key_Delete && event.modifiers & Qt.ShiftModifier) {
            files.askDelete()
        } else if (event.key === Qt.Key_Delete) {
            files.trashSelection()
        } else if (event.key === Qt.Key_F2) {
            if (files.selectedPaths.length === 1)
                files.renameRequested(files.selectedPaths[0])
        } else if (ctrl && event.key === Qt.Key_A) {
            files.selectAll()
        } else if (ctrl && event.key === Qt.Key_C) {
            files.copySelection(false)
        } else if (ctrl && event.key === Qt.Key_X) {
            files.copySelection(true)
        } else if (ctrl && event.key === Qt.Key_V) {
            files.pasteHere()
        } else if (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier)) {
            const item = currentIndex >= 0 ? (files.listMode ? list : grid).itemAtIndex(currentIndex) : null
            const point = item ? item.mapToItem(view, item.width / 2, item.height / 2) : Qt.point(24, 24)
            keyboardMenuRequested(currentIndex, point.x, point.y)
        } else if (ctrl && event.key === Qt.Key_Space && currentIndex >= 0) {
            files.select(currentIndex, Qt.ControlModifier)
        } else if (event.key === Qt.Key_Space && !event.modifiers) {
            // Quick Look, as in Finder.
            if (files.quickLookOpen)
                files.quickLookOpen = false
            else if (currentIndex >= 0 || files.selectedPaths.length)
                files.quickLookOpen = true
        } else if (event.key === Qt.Key_Escape && files.quickLookOpen) {
            files.quickLookOpen = false
        } else if (event.key === Qt.Key_Right && !files.listMode) {
            move(1, extend)
        } else if (event.key === Qt.Key_Left && !files.listMode) {
            move(-1, extend)
        } else if (event.key === Qt.Key_Down) {
            move(columns, extend)
        } else if (event.key === Qt.Key_Up) {
            move(-columns, extend)
        } else if (event.key === Qt.Key_Home && files.entries.length) {
            goTo(0, extend)
        } else if (event.key === Qt.Key_End && files.entries.length) {
            goTo(files.entries.length - 1, extend)
        } else if (event.key === Qt.Key_Escape && files.selectedPaths.length) {
            files.selected = {}
        } else if (!ctrl && event.text.length === 1 && event.text.trim() !== "") {
            // Type to jump to a name.
            typed += event.text.toLowerCase()
            typedReset.restart()
            const index = files.entries.findIndex(entry => entry.name.toLowerCase().startsWith(typed))
            if (index >= 0)
                files.select(index, 0)
        } else {
            return
        }
        event.accepted = true
    }

    // Esc only clears a selection here; with nothing selected it closes nothing.
    Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape
        && (files.selectedPaths.length > 0 || files.quickLookOpen)

    Label {
        anchors.centerIn: parent
        visible: files.entries.length === 0
        text: files.searchText ? Texts.tr("No results") : Texts.tr("This folder is empty")
        color: view.theme.muted
        font.family: view.theme.font
        font.pixelSize: 14
    }

    // ── Icons ────────────────────────────────────────────
    GridView {
        id: grid
        anchors.fill: parent
        anchors.margins: 10
        visible: !view.files.listMode
        clip: true
        model: view.files.entries
        cellWidth: 112
        cellHeight: 118
        boundsBehavior: Flickable.StopAtBounds
        currentIndex: -1
        highlightFollowsCurrentItem: false
        ScrollBar.vertical: ScrollBar {}
        onCurrentIndexChanged: { if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain) }


        delegate: Item {
            id: tile
            required property var modelData
            required property int index
            readonly property bool chosen: !!view.files.selected[modelData.path]
            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 10
                color: tile.chosen || tileDrop.containsDrag ? view.theme.withAlpha(view.theme.accent, 0.28)
                    : tileMouse.containsMouse ? "#12ffffff" : "transparent"
                border.color: view.currentIndex === tile.index && view.activeFocus
                    ? view.theme.withAlpha(view.theme.accent, 0.7) : "transparent"
            }

            Item {
                id: iconBox
                anchors.horizontalCenter: parent.horizontalCenter
                y: 10
                width: 60
                height: 60

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 56
                    visible: thumb.status !== Image.Ready
                    source: Quickshell.iconPath(view.iconName(tile.modelData), "text-x-generic")
                }
                Image {
                    id: thumb
                    anchors.centerIn: parent
                    width: 60
                    height: 60
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    sourceSize: Qt.size(120, 120)
                    source: view.hasThumbnail(tile.modelData) ? tile.modelData.url : ""
                    visible: status === Image.Ready
                }
            }

            Label {
                anchors.top: iconBox.bottom
                anchors.topMargin: 6
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 14
                horizontalAlignment: Text.AlignHCenter
                text: tile.modelData.name
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                elide: Text.ElideMiddle
                color: view.theme.text
                font.family: view.theme.font
                font.pixelSize: 12
            }

            DropArea {
                id: tileDrop
                anchors.fill: parent
                enabled: tile.modelData.isDir
                keys: ["text/uri-list"]
                onDropped: drop => view.dropped(drop, tile.modelData.path)
            }

            MouseArea {
                id: tileMouse
                anchors.fill: parent
                anchors.margins: 4
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                drag.target: pressedButtons & Qt.LeftButton ? dragSource : null
                drag.threshold: 8
                drag.onActiveChanged: { if (drag.active) view.beginDrag(tile.index) }
                onPressed: mouse => { view.dragged = false; view.pressed(tile.index, mouse) }
                onReleased: mouse => view.released(tile.index, mouse)
                onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) view.files.activate(tile.modelData) }
            }
        }
    }

    // ── List ─────────────────────────────────────────────
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 6
        visible: view.files.listMode
        spacing: 0

        // The header cells fill its height, which would otherwise make the
        // header itself claim the free height and squeeze the list.
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 26
            spacing: 0
            HeaderCell { Layout.fillWidth: true; text: Texts.tr("Name"); field: FolderListModel.Name; leftPadding: 36 }
            HeaderCell { Layout.preferredWidth: 100; text: Texts.tr("Size"); field: FolderListModel.Size }
            HeaderCell { Layout.preferredWidth: 160; text: Texts.tr("Date Modified"); field: FolderListModel.Time }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: view.files.entries
            boundsBehavior: Flickable.StopAtBounds
            currentIndex: -1
            highlightFollowsCurrentItem: false
            ScrollBar.vertical: ScrollBar {}
            onCurrentIndexChanged: { if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain) }


            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool chosen: !!view.files.selected[modelData.path]
                width: list.width
                height: 28
                radius: 7
                color: chosen || rowDrop.containsDrag ? view.theme.withAlpha(view.theme.accent, 0.28)
                    : rowMouse.containsMouse ? "#12ffffff"
                    : index % 2 ? "#08ffffff" : "transparent"
                border.color: view.currentIndex === index && view.activeFocus
                    ? view.theme.withAlpha(view.theme.accent, 0.7) : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    spacing: 0

                    // Loaded large and scaled down: the theme's small
                    // icons are dark outlines made for light backgrounds.
                    Image {
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                        Layout.rightMargin: 8
                        sourceSize: Qt.size(64, 64)
                        smooth: true
                        mipmap: true
                        source: Quickshell.iconPath(view.iconName(row.modelData), "text-x-generic")
                    }
                    Label {
                        Layout.fillWidth: true
                        text: row.modelData.name
                        elide: Text.ElideMiddle
                        color: view.theme.text
                        font.family: view.theme.font
                        font.pixelSize: 13
                    }
                    Label {
                        Layout.preferredWidth: 100
                        leftPadding: 8
                        text: row.modelData.isDir ? "—" : view.formatSize(row.modelData.size)
                        color: view.theme.muted
                        font.family: view.theme.font
                        font.pixelSize: 12
                    }
                    Label {
                        Layout.preferredWidth: 160
                        leftPadding: 8
                        text: view.formatDate(row.modelData.modified)
                        elide: Text.ElideRight
                        color: view.theme.muted
                        font.family: view.theme.font
                        font.pixelSize: 12
                    }
                }

                DropArea {
                    id: rowDrop
                    anchors.fill: parent
                    enabled: row.modelData.isDir
                    keys: ["text/uri-list"]
                    onDropped: drop => view.dropped(drop, row.modelData.path)
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    drag.target: pressedButtons & Qt.LeftButton ? dragSource : null
                    drag.threshold: 8
                    drag.onActiveChanged: { if (drag.active) view.beginDrag(row.index) }
                    onPressed: mouse => { view.dragged = false; view.pressed(row.index, mouse) }
                    onReleased: mouse => view.released(row.index, mouse)
                    onDoubleClicked: mouse => { if (mouse.button === Qt.LeftButton) view.files.activate(row.modelData) }
                }
            }
        }
    }

    // Clicks on empty space, and the rubber band. It lies over the grid or
    // list and lets presses on items, the header, and the scroll bar
    // through to them.
    MouseArea {
        id: bandArea
        readonly property var target: view.files.listMode ? list : grid
        property point origin
        property point point
        property var base: ({})
        property bool banding: false
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
            const local = mapToItem(target, mouse.x, mouse.y)
            const content = mapToItem(target.contentItem, mouse.x, mouse.y)
            if (local.x < 0 || local.y < 0 || local.x > target.width - 14 || local.y > target.height
                    || target.indexAt(content.x, content.y) >= 0) {
                mouse.accepted = false
                return
            }
            view.pressed(-1, mouse)
            banding = mouse.button === Qt.LeftButton
            origin = point = content
            base = mouse.modifiers & Qt.ControlModifier ? Object.assign({}, view.files.selected) : {}
        }
        onPositionChanged: mouse => {
            if (!banding)
                return
            point = mapToItem(target.contentItem, mouse.x, mouse.y)
            view.band(origin, point, base)
        }
        onReleased: banding = false
        onCanceled: banding = false

        Rectangle {
            readonly property point a: bandArea.mapFromItem(bandArea.target.contentItem, bandArea.origin)
            readonly property point b: bandArea.mapFromItem(bandArea.target.contentItem, bandArea.point)
            visible: bandArea.banding && (Math.abs(b.x - a.x) > 3 || Math.abs(b.y - a.y) > 3)
            x: Math.min(a.x, b.x)
            y: Math.min(a.y, b.y)
            width: Math.abs(b.x - a.x)
            height: Math.abs(b.y - a.y)
            radius: 4
            color: view.theme.withAlpha(view.theme.accent, 0.15)
            border.color: view.theme.withAlpha(view.theme.accent, 0.6)
        }
    }

    component HeaderCell: Button {
        id: header
        property int field
        readonly property bool active: view.files.sortField === field
        Layout.fillHeight: true
        leftPadding: 8
        rightPadding: 8
        onClicked: {
            if (active)
                view.files.sortReversed = !view.files.sortReversed
            else {
                view.files.sortField = field
                view.files.sortReversed = false
            }
        }
        contentItem: Label {
            text: header.text + (header.active ? (view.files.sortReversed ? "  ▴" : "  ▾") : "")
            color: header.active ? view.theme.text : view.theme.muted
            font.family: view.theme.font
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: 6
            color: header.hovered ? "#12ffffff" : "transparent"
        }
    }
}
