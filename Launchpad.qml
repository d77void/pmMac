// Full-screen app grid in the spirit of the macOS Launchpad: every app
// as a large icon on paged, blurred glass, with search as you type.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets

PanelWindow {
    id: pad

    required property var apps
    required property var theme
    signal finished()

    property int current: 0
    property bool closing: false
    property real wheelDelta: 0
    // Where the pointer last was, to tell its own moves from tiles sliding
    // under a still pointer while the pages change.
    property point lastPointer: Qt.point(-1, -1)

    readonly property var allApps: apps.entries.filter(entry => !entry.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var results: {
        const words = search.text.trim().toLowerCase().split(/\s+/).filter(Boolean)
        if (!words.length)
            return allApps
        return allApps.filter(entry => {
            const haystack = [entry.name, entry.genericName, entry.id, ...entry.keywords].join(" ").toLowerCase()
            return words.every(word => haystack.includes(word))
        })
    }

    // Grid size follows the screen, like macOS (7 × 5 on a laptop).
    readonly property int columns: Math.max(4, Math.min(8, Math.floor(pages.width / 150)))
    readonly property int rows: Math.max(3, Math.min(6, Math.floor(pages.height / 150)))
    readonly property int perPage: columns * rows
    readonly property int pageCount: Math.max(1, Math.ceil(results.length / perPage))
    readonly property real iconSize: Math.max(48, Math.min(96, Math.min(pages.width / columns, pages.height / rows) * 0.56))

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "pmmac-launchpad"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    BackgroundEffect.blurRegion: theme.blur ? fullRegion : null
    Region { id: fullRegion; item: backdrop }

    onResultsChanged: current = 0
    onCurrentChanged: {
        if (results.length)
            pages.currentIndex = Math.floor(current / perPage)
    }

    function launch(entry): void {
        if (!entry)
            return
        apps.launch(entry)
        dismiss()
    }

    // Fade out, then let the shell unload the window.
    function dismiss(): void {
        if (closing)
            return
        closing = true
        closeTimer.start()
    }

    function move(delta: int): void {
        if (results.length)
            current = Math.max(0, Math.min(results.length - 1, current + delta))
    }

    function showPage(page: int): void {
        page = Math.max(0, Math.min(pageCount - 1, page))
        pages.currentIndex = page
        if (Math.floor(current / perPage) !== page)
            current = Math.min(results.length - 1, page * perPage)
    }

    // Escape always works, wherever the focus is: it closes an open menu,
    // then clears the search, then closes Launchpad.
    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (tileMenu.opened) {
                tileMenu.close()
            } else if (search.text) {
                search.clear()
                search.forceActiveFocus()
            } else {
                pad.dismiss()
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 160
        onTriggered: pad.finished()
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: pad.theme.withAlpha(pad.theme.glassBottom(1), pad.theme.blur ? 0.42 : 0.9)
        opacity: content.opacity

        // A click on empty space closes, as on macOS.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: pad.dismiss()
        }
    }

    Item {
        id: content
        anchors.fill: parent
        // Opens by settling in from slightly larger, like Launchpad.
        property bool shown: false
        opacity: shown && !pad.closing ? 1 : 0
        scale: pad.closing ? 1.04 : shown ? 1 : 1.08
        Behavior on opacity { NumberAnimation { duration: 170; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Component.onCompleted: Qt.callLater(() => shown = true)

        TextField {
            id: search
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.max(36, parent.height * 0.05)
            width: Math.min(280, parent.width - 48)
            implicitHeight: 34
            focus: true
            placeholderText: Texts.tr("Search")
            placeholderTextColor: pad.theme.muted
            color: pad.theme.text
            font.family: pad.theme.font
            font.pixelSize: 14
            leftPadding: 30
            selectByMouse: true
            background: Rectangle {
                radius: height / 2
                color: pad.theme.raised
                border.color: search.activeFocus ? pad.theme.withAlpha(pad.theme.accent, 0.7) : pad.theme.outline

                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    text: "⌕"
                    color: pad.theme.muted
                    font.pixelSize: 16
                }
            }

            Keys.onReturnPressed: pad.launch(pad.results[pad.current])
            Keys.onEnterPressed: pad.launch(pad.results[pad.current])
            Keys.onLeftPressed: event => {
                if (text && cursorPosition > 0) event.accepted = false
                else pad.move(-1)
            }
            Keys.onRightPressed: event => {
                if (text && cursorPosition < length) event.accepted = false
                else pad.move(1)
            }
            Keys.onUpPressed: pad.move(-pad.columns)
            Keys.onDownPressed: pad.move(pad.columns)
            Keys.onTabPressed: pad.move(1)
            Keys.onBacktabPressed: pad.move(-1)
            Keys.onPressed: event => {
                if (event.key === Qt.Key_PageDown) {
                    pad.showPage(pages.currentIndex + 1)
                    event.accepted = true
                } else if (event.key === Qt.Key_PageUp) {
                    pad.showPage(pages.currentIndex - 1)
                    event.accepted = true
                }
            }
        }

        Label {
            anchors.centerIn: pages
            visible: pad.results.length === 0
            text: Texts.tr("No matching applications")
            color: pad.theme.muted
            font.family: pad.theme.font
            font.pixelSize: 16
        }

        ListView {
            id: pages
            anchors.top: search.bottom
            anchors.topMargin: 30
            anchors.bottom: dots.top
            anchors.bottomMargin: 18
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 96, 1320)
            orientation: ListView.Horizontal
            snapMode: ListView.SnapOneItem
            highlightRangeMode: ListView.StrictlyEnforceRange
            highlightMoveDuration: 260
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            // Build the pages once the size is known, so the grid isn't laid
            // out first at a placeholder size and then again.
            model: width > 0 && height > 0 ? pad.pageCount : 0
            onCurrentIndexChanged: {
                // Swiping to another page moves the keyboard selection along.
                if (Math.floor(pad.current / pad.perPage) !== currentIndex && pad.results.length)
                    pad.current = Math.min(pad.results.length - 1, currentIndex * pad.perPage)
            }

            delegate: Item {
                id: page
                required property int index
                width: pages.width
                height: pages.height

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: pad.dismiss()
                }

                Grid {
                    anchors.centerIn: parent
                    columns: pad.columns

                    Repeater {
                        model: pad.results.slice(page.index * pad.perPage, (page.index + 1) * pad.perPage)

                        delegate: Item {
                            id: tile
                            required property var modelData
                            required property int index
                            readonly property int position: page.index * pad.perPage + index
                            readonly property bool selected: position === pad.current
                            width: pages.width / pad.columns
                            height: pages.height / pad.rows

                            Rectangle {
                                anchors.centerIn: icon
                                width: pad.iconSize + 22
                                height: pad.iconSize + 22
                                radius: 22
                                color: pad.theme.raised
                                border.color: pad.theme.outline
                                visible: tile.selected && pad.results.length > 0
                            }

                            IconImage {
                                id: icon
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: name.top
                                anchors.bottomMargin: 10
                                implicitSize: pad.iconSize
                                // Loading dozens of SVG icons at once held up the
                                // first frame for seconds; load them in the background.
                                asynchronous: true
                                source: pad.apps.icon(tile.modelData)
                                scale: tileMouse.pressed ? 0.9 : tileMouse.containsMouse ? 1.06 : 1
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            }

                            Label {
                                id: name
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height / 2 + pad.iconSize / 2 - 4
                                width: parent.width - 16
                                horizontalAlignment: Text.AlignHCenter
                                text: tile.modelData.name
                                elide: Text.ElideRight
                                color: pad.theme.text
                                font.family: pad.theme.font
                                font.pixelSize: 13
                                style: Text.Raised
                                styleColor: "#40000000"
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.centerIn: parent
                                width: Math.min(parent.width, pad.iconSize + 40)
                                height: parent.height
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onPositionChanged: mouse => {
                                    const pointer = mapToGlobal(mouse.x, mouse.y)
                                    if (pointer === pad.lastPointer)
                                        return
                                    pad.lastPointer = pointer
                                    pad.current = tile.position
                                }
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        pad.current = tile.position
                                        tileMenu.entry = tile.modelData
                                        tileMenu.popup()
                                    } else {
                                        pad.launch(tile.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // The wheel or a two-finger scroll flips pages. This sits above the
        // pages, not inside them, since the ListView takes wheel events from
        // its children to scroll freely. It takes no clicks or hover.
        MouseArea {
            anchors.fill: pages
            acceptedButtons: Qt.NoButton
            onWheel: event => {
                pad.wheelDelta += event.angleDelta.y !== 0 ? -event.angleDelta.y : event.angleDelta.x
                if (Math.abs(pad.wheelDelta) >= 120) {
                    pad.showPage(pages.currentIndex + (pad.wheelDelta > 0 ? 1 : -1))
                    pad.wheelDelta = 0
                }
            }
        }

        // Page dots
        Row {
            id: dots
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.max(28, parent.height * 0.06)
            spacing: 10
            visible: pad.pageCount > 1
            height: visible ? 10 : 0

            Repeater {
                model: pad.pageCount
                delegate: Rectangle {
                    required property int index
                    width: 8
                    height: 8
                    radius: 4
                    color: pad.theme.text
                    opacity: index === pages.currentIndex ? 0.95 : 0.35
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                    Accessible.role: Accessible.Button
                    Accessible.name: Texts.tr("Page %1").arg(index + 1)

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        onClicked: pad.showPage(parent.index)
                    }
                }
            }
        }
    }

    Menu {
        id: tileMenu
        property var entry: null
        onClosed: search.forceActiveFocus()

        MenuItem {
            id: openItem
            text: Texts.tr("Open")
            onTriggered: pad.launch(tileMenu.entry)
            contentItem: Label { text: openItem.text; color: pad.theme.text; font.family: pad.theme.font; leftPadding: 6 }
            background: Rectangle { radius: 8; color: openItem.highlighted ? pad.theme.raised : "transparent" }
        }
        MenuItem {
            id: pinItem
            text: Texts.tr(pad.apps.isPinned(tileMenu.entry) ? "Unpin from Dock" : "Pin to Dock")
            onTriggered: pad.apps.togglePin(tileMenu.entry)
            contentItem: Label { text: pinItem.text; color: pad.theme.text; font.family: pad.theme.font; leftPadding: 6 }
            background: Rectangle { radius: 8; color: pinItem.highlighted ? pad.theme.raised : "transparent" }
        }

        background: Rectangle {
            implicitWidth: 190
            radius: 12
            color: pad.theme.glassBase(Math.min(1, pad.theme.opacity + 0.2))
            border.color: pad.theme.outline
        }
    }
}
