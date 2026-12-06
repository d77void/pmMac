//@ pragma IconTheme WhiteSur-pmMac
//@ pragma AppId pmmac-greeter
// pmMac's login screen for greetd, adapted from Utumno's greeter.
// greetd runs it through `pmmac greeter`, which starts a throwaway dwl to
// host it; the greeter quits once greetd has the session to launch.
// Try the look under a running session (without logging in) with
//   qs --path /usr/share/quickshell/pmmac/greeter.qml
import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import Quickshell.Wayland

ShellRoot {
    id: root

    // Login state, shared by every screen's surface.
    property string userName: ""
    property string pamState: ""   // "" | "fail" | "error"
    property bool busy: false
    property string pendingPassword: ""

    // One entry per session .desktop file: { name, exec, desktopNames, type }.
    property var sessions: []
    property int sessionIndex: 0
    readonly property var currentSession: sessions[sessionIndex] ?? null

    readonly property string message: busy ? Texts.tr("Logging in…")
        : pamState === "fail" ? Texts.tr("Incorrect user name or password.")
        : pamState === "error" ? Texts.tr("Login is unavailable.")
        : sessionsScanned && sessions.length === 0 ? Texts.tr("No sessions found.")
        : ""

    // The name to show for the user: the full name from /etc/passwd when
    // it has one, the login name otherwise.
    readonly property string realName: {
        const line = passwd.text().split("\n").find(entry => entry.startsWith(userName + ":"))
        const gecos = line ? (line.split(":")[4] ?? "").split(",")[0].trim() : ""
        return gecos || userName
    }

    FileView {
        id: passwd
        path: "/etc/passwd"
        printErrors: false
    }

    // The login screen's own wallpaper; put another image at
    // /etc/pmmac/greeter-wallpaper (or set PMMAC_GREETER_WALLPAPER) to change it.
    readonly property string customWallpaper: Quickshell.env("PMMAC_GREETER_WALLPAPER") || "/etc/pmmac/greeter-wallpaper"
    readonly property url bundledWallpaper: Quickshell.shellPath("assets/greeter-wallpaper.jpg")

    Theme { id: greeterTheme }

    // ── Last login, kept in the greeter user's own state folder ──────────
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") || "/tmp") + "/.local/state") + "/pmmac"

    Process {
        running: true
        command: ["mkdir", "-p", root.stateDir]
    }

    FileView {
        id: lastLoginFile
        path: root.stateDir + "/greeter.json"
        printErrors: false
        onLoaded: {
            if (!root.userName)
                root.userName = lastLogin.user
            root.selectSavedSession()
        }

        JsonAdapter {
            id: lastLogin
            property string user: ""
            property string session: ""
        }
    }

    function selectSavedSession(): void {
        const index = sessions.findIndex(session => session.name === lastLogin.session)
        if (index >= 0)
            sessionIndex = index
    }

    // ── Session discovery: Wayland and X11 .desktop files ────────────────
    readonly property var sessionDirs: {
        const home = Quickshell.env("HOME") || ""
        const roots = [home ? home + "/.local/share" : ""]
            .concat((Quickshell.env("XDG_DATA_DIRS") || "").split(":"))
            .concat(["/usr/local/share", "/usr/share"])
        const dirs = []
        for (const dataRoot of roots) {
            if (!dataRoot)
                continue
            for (const kind of [["wayland-sessions", "wayland"], ["xsessions", "x11"]]) {
                const dir = dataRoot.replace(/\/+$/, "") + "/" + kind[0]
                if (!dirs.some(entry => entry.dir === dir))
                    dirs.push({ dir: dir, type: kind[1] })
            }
        }
        return dirs
    }

    property int pendingDirs: sessionDirs.length
    property int pendingFiles: 0
    readonly property bool sessionsScanned: pendingDirs <= 0 && pendingFiles <= 0

    function encodeFileUrl(path: string): string {
        return "file://" + path.split("/").map(encodeURIComponent).join("/")
    }

    function addSession(content: string, type: string): void {
        let name = "", exec = "", desktopNames = "", inEntry = false
        for (const raw of content.split("\n")) {
            const line = raw.trim()
            if (line.startsWith("[")) {
                inEntry = line === "[Desktop Entry]"
                continue
            }
            if (!inEntry)
                continue
            if (line === "Hidden=true" || line === "NoDisplay=true")
                return
            if (!name && line.startsWith("Name="))
                name = line.slice(5).trim()
            else if (!exec && line.startsWith("Exec="))
                exec = line.slice(5).trim()
            else if (!desktopNames && line.startsWith("DesktopNames="))
                desktopNames = line.slice(13).trim().replace(/;$/, "").replace(/;/g, ":")
        }
        if (!name || !exec || sessions.some(session => session.name === name))
            return
        // dwl only hosts this greeter; its own session entry isn't one to log into.
        const programs = exec.split(/\s+/).map(token => token.split("/").pop().toLowerCase())
        if (name.toLowerCase() === "dwl" || programs.includes("dwl"))
            return
        sessions = sessions.concat([{ name: name, exec: exec, desktopNames: desktopNames, type: type }])
        selectSavedSession()
    }

    Component {
        id: sessionFileReader

        FileView {
            id: reader
            property string sessionType
            printErrors: false
            onLoaded: { root.addSession(text(), sessionType); root.pendingFiles--; reader.destroy() }
            onLoadFailed: { root.pendingFiles--; reader.destroy() }
        }
    }

    // Instantiator, not Repeater: a ShellRoot isn't an Item.
    Instantiator {
        model: root.sessionDirs

        Item {
            id: sessionDir
            required property var modelData
            property bool counted: false

            FolderListModel {
                folder: root.encodeFileUrl(sessionDir.modelData.dir)
                nameFilters: ["*.desktop"]
                showDirs: false
                sortField: FolderListModel.Name

                onStatusChanged: {
                    if (status !== FolderListModel.Ready || sessionDir.counted)
                        return
                    sessionDir.counted = true
                    // A folder that doesn't exist lists the working
                    // directory instead, so keep only files from this one.
                    const prefix = sessionDir.modelData.dir + "/"
                    for (let i = 0; i < count; i++) {
                        let file = String(get(i, "filePath"))
                        if (file.startsWith("file://"))
                            file = decodeURIComponent(file.slice(7))
                        if (!file.startsWith(prefix))
                            continue
                        root.pendingFiles++
                        sessionFileReader.createObject(root, { path: file, sessionType: sessionDir.modelData.type })
                    }
                    root.pendingDirs--
                }
            }
        }
    }

    // A folder that doesn't exist never becomes Ready.
    Timer {
        running: root.pendingDirs > 0
        interval: 3000
        onTriggered: root.pendingDirs = 0
    }

    // ── greetd ──────────────────────────────────────────────────────────
    function logIn(password: string): void {
        if (busy || !userName || !currentSession || Greetd.state !== GreetdState.Inactive)
            return
        pamState = ""
        pendingPassword = password
        busy = true
        authTimeout.restart()
        Greetd.createSession(userName)
    }

    function previousSession(): void {
        if (sessions.length > 0)
            sessionIndex = (sessionIndex + sessions.length - 1) % sessions.length
    }

    function nextSession(): void {
        if (sessions.length > 0)
            sessionIndex = (sessionIndex + 1) % sessions.length
    }

    function failed(state: string): void {
        authTimeout.stop()
        pendingPassword = ""
        busy = false
        pamState = state
    }

    // greetd and PAM always answer, but a stuck socket mustn't keep the
    // form locked.
    Timer {
        id: authTimeout
        interval: 20000
        onTriggered: {
            root.failed("error")
            Greetd.cancelSession()
        }
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            authTimeout.restart()
            if (!responseRequired) {
                Greetd.respond("")
            } else if (echoResponse) {
                // A visible question (an OTP or similar) has no field here.
                root.failed("error")
                Greetd.cancelSession()
            } else {
                const answer = root.pendingPassword
                root.pendingPassword = ""
                Greetd.respond(answer)
            }
        }

        function onAuthFailure(message) {
            root.failed("fail")
        }

        function onError(error) {
            root.failed("error")
        }

        function onReadyToLaunch() {
            authTimeout.stop()
            const session = root.currentSession
            if (!session) {
                root.failed("error")
                Greetd.cancelSession()
                return
            }
            lastLogin.user = root.userName
            lastLogin.session = session.name
            lastLoginFile.writeAdapter()

            const command = session.exec.split(/\s+/).filter(word => word && !/^%[a-zA-Z]$/.test(word))
            const environment = ["XDG_SESSION_TYPE=" + session.type]
            if (session.desktopNames) {
                environment.push("XDG_CURRENT_DESKTOP=" + session.desktopNames)
                environment.push("XDG_SESSION_DESKTOP=" + session.desktopNames.split(":")[0])
            }
            // greetd doesn't start Xorg, so X11 sessions go through startx.
            // Quickshell quits once greetd has the command, and dwl with it.
            Greetd.launch(session.type === "x11" ? ["startx", "/usr/bin/env"].concat(command) : command, environment)
        }

    }

    // ── Power ───────────────────────────────────────────────────────────
    function power(action: string): void {
        Quickshell.execDetached(["sh", "-c", "loginctl \"$1\" || systemctl \"$1\"", "sh", action])
    }

    // One surface per screen; only the first takes the keyboard.
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel
            required property var modelData
            readonly property bool primary: modelData === Quickshell.screens[0]

            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            color: "black"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "pmmac-greeter"
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            GreeterSurface {
                anchors.fill: parent
                controller: root
                theme: greeterTheme
                wallpaper: "file://" + root.customWallpaper.split("/").map(encodeURIComponent).join("/")
                fallbackWallpaper: root.bundledWallpaper
                interactive: panel.primary
            }
        }
    }
}
