import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: dock
    required property var compositor
    required property var apps
    required property var settings
    required property var theme
    signal launchpadRequested()

    property string selectedGroup: ""
    property int selectedRow: 0
    property bool contextMenu: false
    readonly property var group: apps.groups.find(item => item.key === selectedGroup) ?? null
    readonly property var choices: menuItems()
    readonly property bool choosing: selectedGroup !== "" && !!group
    // The folder of the open stack, or "".
    property string openStack: ""
    readonly property bool stacking: openStack !== ""
    // Stacks at the end of the Dock: XDG folder names such as "DOWNLOAD",
    // or paths. Settings.qml files from before stacks fall back to Downloads.
    readonly property var stacks: (settings.dockStacks ?? ["DOWNLOAD"]).map(stackPath).filter(Boolean)
    readonly property int dockHeight: settings.dockHeight
    property bool revealed: false
    readonly property bool shown: !settings.autoHideDock || revealed || choosing || stacking
    readonly property int availableWidth: Math.max(1, (screen?.width ?? 800) - 20)

    anchors.bottom: true
    margins.bottom: settings.autoHideDock ? 0 : 10
    implicitWidth: Math.min(availableWidth, Math.max(dockFrame.width, choosing ? 336 : 0, stacking ? 420 : 0))
    implicitHeight: shown ? dockHeight + (choosing ? picker.height + 8 : stacking ? stackLoader.height + 8 : 0) : 4
    color: "transparent"
    exclusiveZone: settings.autoHideDock ? 0 : dockHeight
    WlrLayershell.namespace: "pmmac-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: choosing || stacking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    BackgroundEffect.blurRegion: theme.blur && shown ? paneBlur : null
    Region {
        id: paneBlur
        item: dockFrame
        radius: dockFrame.radius
        Region { item: dock.choosing ? picker : null; radius: picker.radius }
        Region { item: dock.stacking ? stackLoader.item : null; radius: 22 }
    }

    mask: Region {
        item: dock.shown ? dockFrame : revealStrip
        radius: dock.shown ? dockFrame.radius : 0
        Region { item: dock.choosing ? picker : null; radius: picker.radius }
        Region { item: dock.stacking ? stackLoader.item : null; radius: 22 }
    }

    // Only one of the window picker and a stack is open at a time.
    onSelectedGroupChanged: { if (selectedGroup) openStack = "" }
    onOpenStackChanged: {
        if (openStack)
            selectedGroup = ""
        else if (settings.autoHideDock && !dockHover.hovered)
            hideDelay.restart()
    }

    function stackPath(value: string): string {
        if (value.startsWith("/"))
            return value
        if (value.startsWith("~/"))
            return Quickshell.env("HOME") + value.slice(1)
        const fallback = { DOWNLOAD: "Downloads", DOCUMENTS: "Documents", DESKTOP: "Desktop",
                           PICTURES: "Pictures", MUSIC: "Music", VIDEOS: "Videos" }[value]
        return userDirs[value] || (fallback ? Quickshell.env("HOME") + "/" + fallback : "")
    }

    // xdg-user-dirs, so localized folders such as "Transferências" work.
    readonly property var userDirs: {
        const dirs = {}
        for (const line of userDirsFile.text().split("\n")) {
            const match = /^XDG_([A-Z]+)_DIR="(.*)"$/.exec(line.trim())
            if (match)
                dirs[match[1]] = match[2].replace(/^\$HOME/, Quickshell.env("HOME"))
        }
        return dirs
    }

    FileView {
        id: userDirsFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/user-dirs.dirs"
        blockLoading: true
        printErrors: false
    }

    onChoosingChanged: {
        if (!choosing && settings.autoHideDock && !dockHover.hovered)
            hideDelay.restart()
    }

    Timer {
        id: hideDelay
        interval: 520
        onTriggered: { if (!dockHover.hovered && !dock.choosing && !dock.stacking) dock.revealed = false }
    }

    Item {
        id: revealStrip
        anchors.fill: parent
        visible: !dock.shown

        HoverHandler {
            onHoveredChanged: {
                if (hovered) {
                    dock.revealed = true
                    hideDelay.restart()
                }
            }
        }
    }

    onChoicesChanged: Qt.callLater(reconcilePicker)

    function reconcilePicker(): void {
        const count = choices.length
        if (selectedGroup && count === 0)
            selectedGroup = ""
        selectedRow = Math.max(0, Math.min(selectedRow, count - 1))
    }

    function menuItems(): var {
        if (!group)
            return []
        const items = group.windows.map(window => ({
            key: "window:" + window.id,
            text: window.title || Texts.tr("Untitled window"),
            windowId: window.id
        }))
        if (group.entry) {
            items.push({ key: "launch", text: Texts.tr("Open new instance") })
            if (contextMenu)
                items.push({ key: "pin", text: Texts.tr(apps.isPinned(group.entry)
                    ? "Unpin from Dock" : "Pin to Dock") })
        }
        return items
    }

    function openPicker(item, showContext): void {
        apps.pinError = ""
        contextMenu = showContext
        selectedRow = 0
        selectedGroup = item.key
        picker.forceActiveFocus()
    }

    function activate(item, secondary): void {
        if (selectedGroup === item.key) {
            selectedGroup = ""
        } else if (secondary && (item.entry || item.windows.length > 0)) {
            openPicker(item, true)
        } else if (item.windows.length === 0) {
            selectedGroup = ""
            apps.launch(item.entry)
        } else if (item.windows.every(window => compositor.hidden(window))) {
            compositor.windowAction("restore", item.windows)
        } else if (item.focused) {
            const windows = item.windows.slice().sort((a, b) => Number(b.is_focused) - Number(a.is_focused))
            compositor.windowAction("hide", windows)
        } else if (item.windows.length > 1) {
            openPicker(item, false)
        } else {
            selectedGroup = ""
            if (!item.focused)
                compositor.focusWindow(item.windows[0].id)
        }
    }

    function perform(choice): void {
        if (!choice)
            return
        if (choice.key === "pin") {
            apps.togglePin(group?.entry)
        } else {
            const entry = group?.entry
            selectedGroup = ""
            if (choice.key === "launch")
                apps.launch(entry)
            else
                compositor.focusWindow(choice.windowId)
        }
    }

    GlassPane {
        id: dockFrame
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(dock.availableWidth, Math.max(106, appsRow.implicitWidth + 22))
        height: dock.dockHeight
        visible: dock.shown
        radius: Math.min(28, height / 2)
        theme: dock.theme
        baseOpacity: Math.max(0, dock.theme.opacity - 0.10)

        HoverHandler {
            id: dockHover
            blocking: false
            onHoveredChanged: {
                if (hovered)
                    hideDelay.stop()
                else if (settings.autoHideDock)
                    hideDelay.restart()
            }
        }

        Flickable {
            id: dockScroll
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            contentWidth: Math.max(width, appsRow.implicitWidth)
            contentHeight: height
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }

            Row {
                id: appsRow
                x: Math.max(0, (dockScroll.width - width) / 2)
                height: dockScroll.height
                spacing: 6

                // Launchpad, first in the Dock as on macOS.
                Control {
                    id: launchpadTile
                    visible: dock.settings.showLaunchpadInDock !== false
                    padding: 0
                    topInset: 4
                    bottomInset: 8
                    width: Math.max(40, Math.round(appsRow.height * 0.94))
                    height: appsRow.height
                    hoverEnabled: true
                    Accessible.role: Accessible.Button
                    Accessible.name: Texts.tr("Launchpad")
                    WindowToolTip {
                        visible: launchpadTile.hovered
                        text: Texts.tr("Launchpad")
                    }

                    background: Rectangle {
                        radius: 18
                        color: launchpadTile.hovered ? theme.raised : "transparent"
                    }

                    contentItem: Item {
                        IconImage {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Math.max(0, parent.height - implicitSize - 9)
                            implicitSize: Math.min(44, Math.max(16,
                                Math.floor((parent.height - 11) / Math.max(1, settings.dockHoverScale))))
                            transformOrigin: Item.Bottom
                            scale: launchpadTile.hovered ? settings.dockHoverScale : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            source: Quickshell.iconPath("view-app-grid", "applications-all")
                        }
                    }

                    TapHandler {
                        onTapped: dock.launchpadRequested()
                    }
                }

                Label {
                    visible: !compositor.available || apps.groups.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    leftPadding: 8
                    rightPadding: 8
                    text: !compositor.available ? Texts.tr("Niri disconnected") : Texts.tr("No open applications")
                    color: theme.muted
                    font.family: theme.font
                }

                Repeater {
                    model: ScriptModel { values: apps.groups.map(item => item.key) }

                    delegate: Control {
                        id: tile
                        required property string modelData
                        readonly property var app: apps.groups.find(item => item.key === modelData)
                        padding: 0
                        topInset: 4
                        bottomInset: 8
                        width: Math.max(40, Math.round(appsRow.height * 0.94))
                        height: appsRow.height
                        hoverEnabled: true
                        Accessible.role: Accessible.Button
                        Accessible.name: app?.name ?? ""

                        background: Rectangle {
                            radius: 18
                            color: tile.hovered
                                || dock.selectedGroup === tile.modelData
                                ? theme.raised : "transparent"
                        }

                        contentItem: Item {
                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                // Keep room above the icon for the hover magnification.
                                y: Math.max(0, parent.height - implicitSize - 9)
                                implicitSize: Math.min(44, Math.max(16,
                                    Math.floor((parent.height - 11) / Math.max(1, settings.dockHoverScale))))
                                transformOrigin: Item.Bottom
                                scale: tile.hovered ? settings.dockHoverScale : 1
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                source: apps.icon(tile.app?.entry)
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 1
                                height: 4
                                width: tile.app?.focused ? 12 : 4
                                radius: 2
                                color: tile.app?.focused ? theme.accent : theme.muted
                                visible: (tile.app?.windows.length ?? 0) > 0
                            }
                        }

                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: tile.app && dock.activate(tile.app, false)
                        }
                        TapHandler {
                            acceptedButtons: Qt.RightButton
                            onTapped: tile.app && dock.activate(tile.app, true)
                        }
                    }
                }

                // Divider before the stacks, as in the macOS Dock.
                Item {
                    visible: dock.stacks.length > 0
                    width: 9
                    height: appsRow.height
                    Rectangle {
                        anchors.centerIn: parent
                        width: 1
                        height: parent.height * 0.55
                        color: "#33ffffff"
                    }
                }

                Repeater {
                    model: dock.stacks

                    delegate: Control {
                        id: stackTile
                        required property string modelData
                        readonly property bool open: dock.openStack === modelData
                        padding: 0
                        topInset: 4
                        bottomInset: 8
                        width: Math.max(40, Math.round(appsRow.height * 0.94))
                        height: appsRow.height
                        hoverEnabled: true
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.slice(modelData.lastIndexOf("/") + 1)
                        WindowToolTip {
                            visible: stackTile.hovered && !stackTile.open
                            text: stackTile.Accessible.name
                        }

                        background: Rectangle {
                            radius: 18
                            color: stackTile.hovered || stackTile.open ? theme.raised : "transparent"
                        }

                        contentItem: Item {
                            IconImage {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: Math.max(0, parent.height - implicitSize - 9)
                                implicitSize: Math.min(44, Math.max(16,
                                    Math.floor((parent.height - 11) / Math.max(1, settings.dockHoverScale))))
                                transformOrigin: Item.Bottom
                                scale: stackTile.hovered ? settings.dockHoverScale : 1
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                source: Quickshell.iconPath(stackTile.modelData === dock.userDirs.DOWNLOAD
                                    || stackTile.modelData.endsWith("/Downloads") ? "folder-download" : "folder", "folder")
                            }
                        }

                        TapHandler {
                            onTapped: dock.openStack = stackTile.open ? "" : stackTile.modelData
                        }
                    }
                }
            }
        }
    }

    Loader {
        id: stackLoader
        active: dock.stacking
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: dockFrame.top
        anchors.bottomMargin: 8
        width: Math.min(parent.width, 420)
        sourceComponent: DockStack {
            width: stackLoader.width
            path: dock.openStack
            theme: dock.theme
            onDone: dock.openStack = ""
            Component.onCompleted: forceActiveFocus()
        }
    }

    GlassPane {
        id: picker
        visible: dock.choosing
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: dockFrame.top
        anchors.bottomMargin: 8
        width: Math.min(parent.width, 336)
        height: pickerLayout.implicitHeight + 20
        radius: 22
        theme: dock.theme
        focus: visible

        Keys.onEscapePressed: dock.selectedGroup = ""
        Keys.onUpPressed: dock.selectedRow = Math.max(0, dock.selectedRow - 1)
        Keys.onDownPressed: dock.selectedRow = Math.min(dock.choices.length - 1, dock.selectedRow + 1)
        Keys.onReturnPressed: dock.perform(dock.choices[dock.selectedRow])
        Keys.onEnterPressed: dock.perform(dock.choices[dock.selectedRow])

        ColumnLayout {
            id: pickerLayout
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            Label {
                Layout.fillWidth: true
                leftPadding: 8
                text: dock.group?.name ?? ""
                elide: Text.ElideRight
                color: theme.accent
                font.family: theme.font
                font.bold: true
            }

            ListView {
                id: windowList
                Layout.fillWidth: true
                implicitHeight: Math.min(240, count * 36)
                clip: true
                model: ScriptModel { values: dock.choices.map(choice => choice.key) }
                currentIndex: dock.selectedRow
                ScrollBar.vertical: ScrollBar {}

                delegate: ItemDelegate {
                    id: choice
                    required property int index
                    required property string modelData
                    readonly property var option: dock.choices.find(item => item.key === modelData)
                    width: ListView.view.width
                    height: 36
                    text: option?.text ?? ""
                    onClicked: dock.perform(option)
                    contentItem: Label {
                        text: choice.text
                        color: theme.text
                        font.family: theme.font
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 8
                        color: choice.hovered || choice.index === dock.selectedRow
                            ? theme.raised : "transparent"
                    }
                }
            }

            Label {
                Layout.fillWidth: true
                visible: !!apps.pinError
                text: apps.pinError
                color: theme.accent
                font.family: theme.font
                wrapMode: Text.WordWrap
            }
        }
    }
}
