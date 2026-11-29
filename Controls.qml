import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Scope {
    id: controls
    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property int batteryPercent: hasBattery
        ? Math.round(Math.min(1, Math.max(0, battery.percentage)) * 100) : 0
    readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
    readonly property string batteryStatus: {
        if (!hasBattery)
            return ""
        if (charging)
            return battery.timeToFull > 0 ? Texts.tr("%1 until full").arg(duration(battery.timeToFull)) : Texts.tr("Charging")
        if (battery.state === UPowerDeviceState.Discharging)
            return battery.timeToEmpty > 0 ? Texts.tr("%1 remaining").arg(duration(battery.timeToEmpty)) : Texts.tr("On battery")
        if (battery.state === UPowerDeviceState.FullyCharged)
            return Texts.tr("Fully charged")
        return Texts.tr("Plugged in")
    }
    // Power profiles in the order the battery tile cycles through them.
    readonly property var powerProfiles: PowerProfiles.hasPerformanceProfile
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
        : [PowerProfile.PowerSaver, PowerProfile.Balanced]
    readonly property int powerProfile: PowerProfiles.profile
    property int brightness: -1
    property bool nightLightAvailable: false
    property bool nightLightFailed: false
    property bool nightLightRestarting: false
    readonly property var nightLightSchedule: {
        const times = nightLightScheduleFile.text().trim().split(/\s+/)
        return times.length === 2 && validNightLightSchedule(times[0], times[1])
            ? times : ["07:00", "19:00"]
    }

    function validNightLightSchedule(sunrise: string, sunset: string): bool {
        const time = /^([01][0-9]|2[0-3]):[0-5][0-9]$/
        return time.test(sunrise) && time.test(sunset) && sunrise < sunset
    }

    function saveNightLightSchedule(sunrise: string, sunset: string): void {
        if (!validNightLightSchedule(sunrise, sunset))
            return
        if (sunrise === nightLightSchedule[0] && sunset === nightLightSchedule[1])
            return
        if (nightLightProcess.running)
            nightLightRestarting = true
        nightLightScheduleFile.setText(sunrise + " " + sunset + "\n")
        nightLightFailed = false
    }
    readonly property bool nightLightEnabled: nightLightFile.text().trim() === "1"

    function toggleNightLight(): void {
        if (nightLightEnabled) {
            nightLightFile.setText("0\n")
        } else {
            nightLightFailed = false
            nightLightFile.setText("1\n")
        }
    }

    FileView {
        id: nightLightFile
        path: Quickshell.statePath("night-light")
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save Night Light:", error)
    }

    FileView {
        id: nightLightScheduleFile
        path: Quickshell.statePath("night-light-schedule")
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save Night Light schedule:", error)
    }

    Process {
        command: ["sh", "-c", "command -v wlsunset >/dev/null"]
        running: true
        onExited: code => { controls.nightLightAvailable = code === 0 }
    }

    Process {
        id: nightLightProcess
        command: ["wlsunset", "-S", controls.nightLightSchedule[0], "-s", controls.nightLightSchedule[1],
            "-d", "1800", "-t", "4000", "-T", "6500"]
        running: controls.nightLightAvailable && controls.nightLightEnabled
            && !controls.nightLightFailed && !controls.nightLightRestarting
        onExited: {
            if (controls.nightLightRestarting)
                controls.nightLightRestarting = false
            else if (controls.nightLightEnabled)
                controls.nightLightFailed = true
        }
    }
    // The media player Now Playing and the media keys control: the one
    // playing, else the last one that played, else the first one.
    property var lastPlayer: null
    readonly property var players: Mpris.players.values
    readonly property var player: players.find(item => item.isPlaying)
        ?? (players.includes(lastPlayer) ? lastPlayer : null) ?? players[0] ?? null
    onPlayerChanged: {
        if (player?.isPlaying)
            lastPlayer = player
    }
    readonly property string network: Networking.backend !== NetworkBackendType.NetworkManager
        ? "Unavailable" : Networking.devices.values.some(device => device.connected) ? "connected" : "disconnected"
    // Top bar network indicator: Ethernet when a cable is connected,
    // otherwise Wi-Fi. "" hides it when NetworkManager is unavailable.
    readonly property var networkDevices: Networking.backend === NetworkBackendType.NetworkManager
        ? Networking.devices.values.filter(device => device.nmManaged) : []
    readonly property bool wiredConnected: networkDevices.some(device =>
        device.type === DeviceType.Wired && device.connected)
    readonly property var wifiNetwork: {
        for (const device of networkDevices) {
            if (device.type !== DeviceType.Wifi)
                continue
            const network = device.networks.values.find(item => item.connected)
            if (network)
                return network
        }
        return null
    }
    readonly property real wifiStrength: wifiNetwork?.signalStrength ?? 0
    readonly property string networkKind: {
        if (Networking.backend !== NetworkBackendType.NetworkManager)
            return ""
        if (wiredConnected)
            return "wired"
        if (wifiNetwork)
            return "wifi"
        return networkDevices.some(device => device.type === DeviceType.Wifi) ? "wifi-off" : "wired-off"
    }
    property string osdLabel: ""
    property real osdLevel: 0
    // -1 for a level OSD (volume, brightness); otherwise the index of the
    // power profile shown, in powerProfiles.
    property int osdProfile: -1
    readonly property bool osdVisible: osdTimer.running

    PwObjectTracker { objects: [Pipewire.defaultAudioSink].filter(Boolean) }

    function show(label, level): void {
        osdLabel = label
        osdLevel = level
        osdProfile = -1
        osdTimer.restart()
    }

    function duration(seconds: real): string {
        const total = Math.round(seconds / 60)
        const hours = Math.floor(total / 60)
        return hours > 0 ? hours + " h " + total % 60 + " min" : total + " min"
    }

    function profileName(profile: int): string {
        switch (profile) {
        case PowerProfile.PowerSaver: return Texts.tr("Power saver")
        case PowerProfile.Performance: return Texts.tr("Performance")
        default: return Texts.tr("Balanced")
        }
    }

    function cyclePowerProfile(): void {
        const next = powerProfiles[(powerProfiles.indexOf(powerProfile) + 1) % powerProfiles.length]
        PowerProfiles.profile = next
        osdLabel = profileName(next)
        osdProfile = powerProfiles.indexOf(next)
        osdTimer.restart()
    }

    function setVolume(volume): void {
        if (audio) {
            audio.volume = Math.min(1, Math.max(0, volume))
            show(audio.muted ? Texts.tr("Volume · Muted") : Texts.tr("Volume"), audio.muted ? 0 : audio.volume)
        }
    }

    function mute(): void {
        if (audio) {
            audio.muted = !audio.muted
            show(audio.muted ? Texts.tr("Volume · Muted") : Texts.tr("Volume"), audio.muted ? 0 : audio.volume)
        }
    }

    function playPause(): void {
        if (player?.canTogglePlaying)
            player.togglePlaying()
    }

    function nextTrack(): void {
        if (player?.canGoNext)
            player.next()
    }

    function previousTrack(): void {
        if (player?.canGoPrevious)
            player.previous()
    }

    function refresh(): void {
        if (!briWrite.running)
            briRead.running = true
    }

    function setBrightness(level): void {
        if (brightness < 0)
            return
        const value = Math.min(100, Math.max(1, Math.round(level)))
        briWrite.exec(["brightnessctl", "-q", "set", value + "%"])
    }

    Component.onCompleted: refresh()
    Timer { id: osdTimer; interval: 1850 }
    Timer { interval: 10000; running: true; repeat: true; onTriggered: controls.refresh() }

    Process {
        id: briRead
        command: ["brightnessctl", "-m", "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                const value = text.trim().split(",")[3]
                controls.brightness = value ? parseInt(value) : -1
            }
        }
        onExited: code => { if (code !== 0) controls.brightness = -1 }
    }

    Process {
        id: briWrite
        onExited: code => {
            if (code === 0) {
                const value = parseInt(command[3])
                controls.brightness = value
                controls.show(Texts.tr("Brightness"), value / 100)
            }
            briRead.running = true
        }
    }

}
