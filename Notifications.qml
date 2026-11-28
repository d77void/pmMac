// pmMac's notification server: receives desktop notifications, shows the
// newest as banners, keeps the rest for Notification Center, and handles
// Do Not Disturb. Another notification daemon (mako, dunst, swaync) must
// not be running, since only one can own org.freedesktop.Notifications.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: service

    // Banners on screen, newest first.
    property var banners: []
    property int unread: 0
    // When each notification arrived, by id, for "5 min ago" labels.
    property var received: ({})
    readonly property bool doNotDisturb: dndFile.text().trim() === "1"
    readonly property int maxBanners: 4
    readonly property var history: server.trackedNotifications.values.slice()
        .sort((a, b) => (received[b.id] ?? 0) - (received[a.id] ?? 0) || b.id - a.id)

    function setDoNotDisturb(enabled: bool): void {
        dndFile.setText(enabled ? "1\n" : "0\n")
        if (enabled)
            banners = banners.filter(item => item.urgency === NotificationUrgency.Critical)
    }

    function hideBanner(notification): void {
        banners = banners.filter(item => item && item !== notification)
        // Transient notifications skip Notification Center.
        if (notification?.transient && notification.tracked)
            notification.expire()
    }

    function dismiss(notification): void {
        banners = banners.filter(item => item && item !== notification)
        notification?.dismiss()
    }

    function clearAll(): void {
        banners = []
        for (const notification of server.trackedNotifications.values.slice())
            notification.dismiss()
    }

    // The "default" action is what clicking the notification itself does.
    function defaultAction(notification): var {
        return notification?.actions.find(action => action.identifier === "default") ?? null
    }

    function activate(notification): void {
        const action = defaultAction(notification)
        if (action)
            action.invoke()
        else
            hideBanner(notification)
    }

    function markRead(): void {
        unread = 0
    }

    // Milliseconds a banner stays up, or 0 to keep it until dismissed.
    function timeout(notification): int {
        if (notification.urgency === NotificationUrgency.Critical)
            return 0
        const requested = notification.expireTimeout
        return requested > 0 ? Math.max(3000, Math.min(requested, 30000)) : 5500
    }

    function age(notification, now): string {
        const at = received[notification.id]
        if (!at)
            return ""
        const minutes = Math.floor((now - at) / 60000)
        if (minutes < 1)
            return Texts.tr("now")
        if (minutes < 60)
            return Texts.tr("%1 min").arg(minutes)
        const date = new Date(at)
        const today = new Date(now).toDateString() === date.toDateString()
        return today ? Texts.clock(date, "") : date.toLocaleDateString(Texts.dateLocale, Locale.ShortFormat)
    }

    function iconSource(notification): string {
        const icon = notification?.appIcon ?? ""
        if (icon.startsWith("/"))
            return "file://" + icon
        if (icon.includes(":"))
            return icon
        return Quickshell.iconPath(icon || notification?.desktopEntry || "dialog-information", "dialog-information")
    }

    function imageSource(notification): string {
        const image = notification?.image ?? ""
        return image.startsWith("/") ? "file://" + image : image
    }

    FileView {
        id: dndFile
        path: Quickshell.statePath("do-not-disturb")
        blockLoading: true
        blockWrites: true
        printErrors: false
        onSaveFailed: error => console.warn("Could not save Do Not Disturb:", error)
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: notification => {
            notification.tracked = true
            const times = Object.assign({}, service.received)
            times[notification.id] = Date.now()
            service.received = times
            if (notification.lastGeneration)
                return
            notification.closed.connect(() => {
                service.banners = service.banners.filter(item => item && item !== notification)
            })
            if (!notification.transient)
                service.unread++
            if (!service.doNotDisturb || notification.urgency === NotificationUrgency.Critical) {
                service.banners = [notification].concat(service.banners.filter(item => item && item !== notification))
                    .slice(0, service.maxBanners)
            } else if (notification.transient) {
                notification.expire()
            }
        }
    }
}
