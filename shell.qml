//@ pragma IconTheme WhiteSur-pmMac
//@ pragma StateDir $BASE/pmmac
//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: shell

    readonly property bool onSpitfire: !Quickshell.env("NIRI_SOCKET")
        && (Quickshell.env("XDG_CURRENT_DESKTOP") ?? "").toLowerCase().split(":").includes("spitfire")

    readonly property var screen: Quickshell.screens.find(screen => screen.name === shellSettings.outputName)
        ?? Quickshell.screens[0] ?? null
    readonly property var activeWindow: compositor.focusedWindow
    readonly property string applicationName: activeWindow
        ? applicationService.forWindow(activeWindow)?.name || activeWindow.app_id || activeWindow.title || ""
        : ""
    property string popup: ""
    property bool launchpadOpen: false
    readonly property var cornerPreferences: {
        const defaults = shellSettings.hotCorners ?? {}
        const contents = cornerPreferencesFile.text()
        try {
            const saved = JSON.parse(contents)
            return { enabled: saved.enabled === true, actions: Object.assign({}, defaults, saved.actions) }
        } catch (error) {
            return { enabled: false, actions: defaults }
        }
    }

    function saveCornerPreferences(enabled: bool, actions: var): void {
        cornerPreferencesFile.setText(JSON.stringify({ enabled, actions }, null, 2) + "\n")
    }

    FileView {
        id: cornerPreferencesFile
        path: Quickshell.statePath("hot-corners.json")
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save Hot Corners:", error)
    }

    function toggleLaunchpad(): void {
        setLaunchpad(!launchpadOpen)
    }

    // Closing fades the grid out first; the Loader unloads it afterwards.
    function setLaunchpad(open: bool): void {
        if (open) {
            setPopup("")
            launchpadOpen = true
        } else if (launchpadLoader.item) {
            launchpadLoader.item.dismiss()
        }
    }

    // The assistant clears its conversation and unloads the model on close.
    onPopupChanged: {
        if (popup === "assistant")
            assistantService.open()
        else
            assistantService.hide()
    }

    function togglePopup(name): void {
        setPopup(popup === name ? "" : name)
    }

    function setPopup(name): void {
        if (name && launchpadOpen)
            setLaunchpad(false)
        if (name === "notifications")
            notificationService.markRead()
        if (name && dockLoader.item)
            dockLoader.item.selectedGroup = ""
        popup = name
    }

    function cornerAction(action: string): void {
        if (action === "overview")
            overview()
        else if (action === "lock")
            sessionAction("lock")
        else if (action === "launchpad")
            toggleLaunchpad()
        else if (["launcher", "dashboard", "notifications", "assistant", "wallpaper"].includes(action))
            togglePopup(action)
    }

    function overview(): void {
        popup = ""
        compositor.action("toggle-overview")
    }

    function sessionAction(action): void {
        popup = ""
        if (action === "lock") {
            Quickshell.execDetached(["qs", "--no-duplicate", "--path", Quickshell.shellPath("locker.qml")])
        } else if (action === "logout") {
            compositor.action("quit")
        } else if (["suspend", "reboot", "poweroff"].includes(action)) {
            Quickshell.execDetached(["loginctl", action])
        }
    }

    Settings { id: shellSettings }
    Theme {
        id: shellTheme
        opacity: shellSettings.surfaceOpacity
        blur: shellSettings.backgroundBlur
        mix: wallpaperService.state.mix ?? 0.5
        palette: wallpaperService.state.palette ?? null
    }
    // The compositor backend: spitfire's when pmMac runs there, Niri's
    // otherwise. Both have the interface Niri.qml defines.
    readonly property var compositor: (onSpitfire ? spitfireBackend : niriBackend).createObject(shell)
    Component { id: niriBackend; Niri {} }
    Component { id: spitfireBackend; Spitfire {} }
    Applications { id: applicationService; settings: shellSettings; windows: compositor.windows }
    Controls { id: controlService }
    Assistant { id: assistantService }
    Notifications { id: notificationService }
    Wallpaper { id: wallpaperService }

    Loader {
        id: dockLoader
        active: !!shell.screen
        sourceComponent: Dock {
            screen: shell.screen
            compositor: shell.compositor
            apps: applicationService
            settings: shellSettings
            theme: shellTheme
            onLaunchpadRequested: shell.toggleLaunchpad()
            Connections {
                target: dockLoader.item
                function onChoosingChanged() {
                    if (dockLoader.item?.choosing)
                        shell.popup = ""
                }
            }
        }
    }

    Loader {
        active: !!shell.screen
        sourceComponent: TopBar {
            screen: shell.screen
            controls: controlService
            assistant: assistantService
            notifications: notificationService
            ui: shell
            theme: shellTheme
            applicationName: shell.applicationName
        }
    }

    HotCorners {
        screen: shell.screen
        actions: shell.screen && shell.cornerPreferences.enabled && shell.popup !== "hotCorners"
            ? shell.cornerPreferences.actions : ({})
        onTriggered: action => shell.cornerAction(action)
    }

    Loader {
        id: launchpadLoader
        active: !!shell.screen && shell.launchpadOpen
        sourceComponent: Launchpad {
            screen: shell.screen
            apps: applicationService
            theme: shellTheme
            onFinished: shell.launchpadOpen = false
        }
    }

    Loader {
        active: !!shell.screen && notificationService.banners.length > 0
        sourceComponent: NotificationBanners {
            screen: shell.screen
            service: notificationService
            theme: shellTheme
        }
    }

    Screenshot {
        id: screenshotService
        screen: shell.screen
        compositor: shell.compositor
        theme: shellTheme
    }

    Loader {
        active: !!shell.screen && controlService.osdVisible
        sourceComponent: Osd {
            screen: shell.screen
            controls: controlService
            theme: shellTheme
        }
    }

    // A click anywhere outside an open popup closes it. This sits on the
    // Top layer, under the popup's Overlay one.
    Loader {
        active: !!shell.screen && shell.popup !== ""
        sourceComponent: PanelWindow {
            screen: shell.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "pmmac-dismiss"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: shell.popup = ""
            }
        }
    }

    Loader {
        active: !!shell.screen && shell.popup !== ""
        sourceComponent: PopupSurface {
            id: popupSurface
            screen: shell.screen
            theme: shellTheme
            corner: shell.popup !== "launcher" && shell.popup !== "wallpaper" && shell.popup !== "emoji" && shell.popup !== "hotCorners"
            onLeft: shell.popup === "session"
            topOffset: shell.popup === "launcher" ? Math.round((shell.screen?.height ?? 0) * 0.2) : 0
            padding: shell.popup === "launcher" ? 0 : 17
            paneRadius: shell.popup === "launcher" ? 16 : 28
            paneOpacity: shell.popup === "launcher" ? shellTheme.barOpacity : shellTheme.opacity
            implicitWidth: Math.max(1, Math.min(shell.screen?.width - 28 || 260,
                shell.popup === "wallpaper" ? 706 : shell.popup === "launcher" ? 680 : shell.popup === "emoji" ? 440 : shell.popup === "assistant" ? 560
                : shell.popup === "notifications" ? 384
                : shell.popup === "hotCorners" ? 450
                : ["dashboard", "network", "bluetooth"].includes(shell.popup) ? 390 : 326))
            implicitHeight: {
                // Control Center grows when Now Playing is visible.
                const dashboard = 494 + (controlService.player ? 112 : 0)
                const heights = { launcher: 520, dashboard, session: 290, wallpaper: 496, network: 475, bluetooth: 475,
                                  assistant: 620, notifications: 800, emoji: 520, hotCorners: 300, nightLightSchedule: 210 }
                const defaultHeight = heights[shell.popup] ?? 200
                // Search starts as one line and follows its results.
                const preferredHeight = shell.popup === "launcher" ? Math.min(defaultHeight, popupSurface.bodyImplicitHeight)
                    : shell.popup === "dashboard" || shell.popup === "nightLightSchedule"
                    ? Math.max(defaultHeight, popupSurface.bodyImplicitHeight) : defaultHeight
                return Math.max(1, Math.min(shell.screen?.height - 60 || 200, preferredHeight))
            }
            body: {
                const panels = { launcher, dashboard, session, wallpaper, network, bluetooth, assistant, notifications, emoji, hotCorners, nightLightSchedule }
                return panels[shell.popup] ?? null
            }
            onDismissed: shell.popup = ""
        }
    }

    Component {
        id: launcher
        LauncherPanel {
            apps: applicationService
            theme: shellTheme
            ui: shell
            onLaunched: shell.popup = ""
        }
    }
    Component {
        id: nightLightSchedule
        NightLightSchedulePanel { controls: controlService; ui: shell; theme: shellTheme }
    }
    Component { id: hotCorners; HotCornersPanel { ui: shell; theme: shellTheme } }
    Component { id: network; NetworkPanel { ui: shell; theme: shellTheme } }
    Component { id: bluetooth; BluetoothPanel { ui: shell; theme: shellTheme } }
    Component { id: emoji; EmojiPanel { theme: shellTheme; onPicked: shell.popup = "" } }
    Component { id: assistant; AssistantPanel { assistant: assistantService; theme: shellTheme } }
    Component { id: dashboard; ControlPanel { controls: controlService; notifications: notificationService; ui: shell; theme: shellTheme } }
    Component { id: notifications; NotificationPanel { service: notificationService; theme: shellTheme; ui: shell } }
    Component { id: session; SessionPanel { ui: shell; theme: shellTheme } }
    Component {
        id: wallpaper
        WallpaperPanel {
            wallpaper: wallpaperService
            theme: shellTheme
            wallpaperDirectory: shellSettings.wallpaperDirectory
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { shell.togglePopup("launcher") }
        function open(): void { shell.setPopup("launcher") }
        function close(): void { if (shell.popup === "launcher") shell.setPopup("") }
    }
    IpcHandler {
        target: "dashboard"
        function toggle(): void { shell.togglePopup("dashboard") }
        function open(): void { shell.setPopup("dashboard") }
        function close(): void { if (shell.popup === "dashboard") shell.setPopup("") }
    }
    IpcHandler {
        target: "session"
        function toggle(): void { shell.togglePopup("session") }
        function open(): void { shell.setPopup("session") }
        function close(): void { if (shell.popup === "session") shell.setPopup("") }
    }
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { shell.togglePopup("wallpaper") }
        function open(): void { shell.setPopup("wallpaper") }
        function close(): void { if (shell.popup === "wallpaper") shell.setPopup("") }
    }
    // Media keys control whichever player Now Playing shows.
    IpcHandler {
        target: "media"
        function playPause(): void { controlService.playPause() }
        function next(): void { controlService.nextTrack() }
        function previous(): void { controlService.previousTrack() }
    }
    IpcHandler {
        target: "launchpad"
        function toggle(): void { shell.toggleLaunchpad() }
        function open(): void { shell.setLaunchpad(true) }
        function close(): void { shell.setLaunchpad(false) }
    }
    IpcHandler {
        target: "notifications"
        function toggle(): void { shell.togglePopup("notifications") }
        function open(): void { shell.setPopup("notifications") }
        function close(): void { if (shell.popup === "notifications") shell.setPopup("") }
        function clear(): void { notificationService.clearAll() }
        function doNotDisturbToggle(): void { notificationService.setDoNotDisturb(!notificationService.doNotDisturb) }
    }
    IpcHandler {
        target: "screenshot"
        function toolbar(): void { shell.setPopup(""); shell.setLaunchpad(false); screenshotService.toggleToolbar() }
        function screen(): void { screenshotService.capture("screen") }
        function window(): void { screenshotService.capture("window") }
        function selection(): void { screenshotService.capture("area") }
    }
    IpcHandler {
        target: "emoji"
        function toggle(): void { shell.togglePopup("emoji") }
        function open(): void { shell.setPopup("emoji") }
        function close(): void { if (shell.popup === "emoji") shell.setPopup("") }
    }
    IpcHandler {
        target: "assistant"
        function toggle(): void { shell.togglePopup("assistant") }
        function open(): void { shell.setPopup("assistant") }
        function close(): void { if (shell.popup === "assistant") shell.setPopup("") }
    }
    IpcHandler {
        target: "hot-corners"
        function toggle(): void { shell.togglePopup("hotCorners") }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { shell.overview() }
    }
    IpcHandler {
        target: "lockscreen"
        function lock(): void { shell.sessionAction("lock") }
    }
    IpcHandler {
        target: "osd"
        function volumeUp(): void { controlService.setVolume((controlService.audio?.volume ?? 0) + 0.05) }
        function volumeDown(): void { controlService.setVolume((controlService.audio?.volume ?? 0) - 0.05) }
        function volumeMuteToggle(): void { controlService.mute() }
        function brightnessUp(): void { controlService.setBrightness(controlService.brightness + 5) }
        function brightnessDown(): void { controlService.setBrightness(controlService.brightness - 5) }
        function powerProfileCycle(): void { controlService.cyclePowerProfile() }
    }
}
