pragma Singleton
// Sasy notifications: Sasy receives them itself (org.freedesktop.Notifications). Since Plasma's panels were
// removed nothing else does (found 8 Dec 2026). New ones pop up in the Dynamic Island; the control centre lists them.
// Do Not Disturb (from the control centre) keeps them out of the island; they still go to the list.
// The list is Sasy's own history (newest first, up to 30): a notification can expire after a few seconds, but it
// stays in the list until you open or remove it, or the app withdraws it (tested 8 Dec 2026).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Singleton {
    id: ns
    signal arrived(var e)            // e = the list entry (see below), never the raw notification object
    property bool dnd: false
    property var list: []          // { appName, summary, body, appIcon, image, desktopEntry, time, n (null once expired) }

    NotificationServer {
        id: server
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true
            const e = { appName: n.appName, summary: n.summary, body: n.body, appIcon: n.appIcon, image: n.image,
                        desktopEntry: n.desktopEntry, critical: n.urgency === NotificationUrgency.Critical,
                        time: Date.now(), n: n }
            const keep = [e].concat(ns.list)
            for (const old of keep.slice(30)) if (old.n) old.n.dismiss()        // past 30: let go of the oldest
            ns.list = keep.slice(0, 30)
            // only the app withdrawing it removes it from the list; when it times out (Quickshell reports a timeout
            // as "Dismissed", seen 8 Dec 2026) it stays. Sasy's own ×, open and Clear all remove it themselves.
            n.closed.connect(reason => {
                e.n = null
                if (reason === NotificationCloseReason.CloseRequested) ns.forget(e)
            })
            // an app can change a notification in place (download progress, a new chat line): show the new text
            const refresh = () => {
                if (!e.n) return
                e.summary = n.summary; e.body = n.body; e.image = n.image; e.appIcon = n.appIcon
                ns.list = ns.list.slice()
                if (!ns.dnd || e.critical) ns.arrived(e)
            }
            n.summaryChanged.connect(refresh)
            n.bodyChanged.connect(refresh)
            if (!ns.dnd || e.critical) ns.arrived(e)
        }
    }

    function forget(e) { list = list.filter(x => x !== e) }
    // open what it is about (the app's default action, else the app itself), then remove it. e = a list entry
    function open(e) {
        if (!e) return
        const n = e.n
        const a = n ? (n.actions.find(x => x.identifier === "default") ?? (n.actions.length === 1 ? n.actions[0] : null)) : null
        if (a) a.invoke()
        else if (e.desktopEntry) Bridge.launch(DesktopEntries.byId(e.desktopEntry))
        if (n) n.dismiss()
        forget(e)
    }
    function dismiss(e) { if (e.n) e.n.dismiss(); forget(e) }
    function clearAll() { for (const e of list.slice()) dismiss(e) }

    IpcHandler {
        target: "notifs"
        function count(): string { return ns.list.length + " in the list" }
        function clear(): void { ns.clearAll() }
    }
}
