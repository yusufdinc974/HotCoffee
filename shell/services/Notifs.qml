pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import QtQuick

// The desktop's notifications. The shell is the notification daemon: apps send
// here, the pop-ups and the centre both read this one list.
Singleton {
    id: root

    property var list: []        // every kept notification, newest first
    property var popups: []      // the ones still waiting to be seen, newest first
    readonly property int count: list.length
    property bool centreOpen: false

    // Do not disturb: kept in the settings file so it survives a restart.
    property bool dnd: Settings.notifDnd
    function setDnd(on) { dnd = on; Settings.set("notifications.dnd", on ? "true" : "false") }
    Connections {
        target: Settings
        function onNotifDndChanged() { root.dnd = Settings.notifDnd }
    }

    // Quiet hours (notifications.plan): do not disturb goes on when the time
    // comes and off when it ends. Only the edges act, so switching it by hand in
    // between is kept until the next edge; `planState` survives a restart.
    property bool planned: false                  // inside the quiet hours now
    function minutesOf(s) {
        const m = /^(\d{1,2}):(\d{2})$/.exec(s || "")
        return m && +m[1] < 24 && +m[2] < 60 ? (+m[1]) * 60 + (+m[2]) : -1
    }
    function dayOk(d) {
        return Settings.quietDays === "weekdays" ? d >= 1 && d <= 5
             : Settings.quietDays === "weekends" ? d === 0 || d === 6
             : true
    }
    function inPlan(now) {
        if (!Settings.quietPlan) return false
        const f = minutesOf(Settings.quietFrom), t = minutesOf(Settings.quietTo)
        if (f < 0 || t < 0 || f === t) return false
        const m = now.getHours() * 60 + now.getMinutes(), d = now.getDay()
        if (f < t) return m >= f && m < t && dayOk(d)
        if (m >= f) return dayOk(d)                 // tonight, after the start
        if (m < t) return dayOk((d + 6) % 7)        // after midnight: the night began yesterday
        return false
    }
    function checkPlan() {
        const now = inPlan(new Date())
        root.planned = now
        const state = Settings.quietState
        if (now && state === "out") {
            if (root.dnd) Settings.set("notifications.planState", "in")
            else { root.dnd = true; Quickshell.execDetached([Theme.riceId, "set", "notifications.dnd", "true", "notifications.planState", "held"]) }
        } else if (!now && state !== "out") {
            if (state === "held" && root.dnd) { root.dnd = false; Quickshell.execDetached([Theme.riceId, "set", "notifications.dnd", "false", "notifications.planState", "out"]) }
            else Settings.set("notifications.planState", "out")
        }
    }
    Timer { interval: 20000; running: true; repeat: true; onTriggered: root.checkPlan() }
    Timer { id: planSoon; interval: 600; onTriggered: root.checkPlan() }   // once the settings file is read
    Connections {
        target: Settings
        function onAllChanged() { planSoon.restart() }
    }
    // what the quick settings tile says under its name
    function quietLine() {
        if (Modes.holdsNotifs && !root.dnd) return Modes.label(Settings.mode) + " holds pop-ups"
        if (!root.dnd) return Settings.quietPlan ? "Quiet from " + Settings.quietFrom : "Pop-ups on"
        if (root.planned && Settings.quietState === "held") return "Quiet until " + Settings.quietTo
        return "Only urgent pop-ups"
    }

    // A desktop mode (focus, meeting, ...) holds pop-ups too, without touching
    // your own choice above: when the mode ends, `dnd` is what you left it at.
    readonly property bool quiet: dnd || Modes.holdsNotifs
    property var held: []        // what a mode kept back, newest first
    Connections {
        target: Modes
        function onLeft(previous, timed) {
            if (Modes.holdsNotifs) return          // straight into another quiet mode
            const waiting = root.held.filter(e => root.list.includes(e))
            root.held = []
            if (timed)
                root.fake(Modes.label(previous), Modes.label(previous) + " time is over",
                          waiting.length ? "Back to normal. " + waiting.length + (waiting.length === 1 ? " notification" : " notifications") + " waited for you."
                                         : "Back to normal.", "normal", "")
            // the newest few pop up now; the rest are in the centre
            if (!root.dnd && !root.centreOpen) root.popups = root.popups.concat(waiting.slice(0, 3))
        }
    }

    // One notification. Real ones follow the app's own object (`src`), so an
    // app that updates its notification updates the card; test ones use `fake`.
    component Entry: QtObject {
        property var src: null
        property var fake: ({})
        property date time: new Date()
        property real elapsed: 0          // ms of pop-up time already used up

        readonly property string appName: (src ? src.appName : fake.appName) || "Notice"
        readonly property string summary: (src ? src.summary : fake.summary) || ""
        readonly property string body:    (src ? src.body : fake.body) || ""
        readonly property int urgency:    src ? src.urgency : (fake.urgency ?? NotificationUrgency.Normal)
        readonly property bool critical:  urgency === NotificationUrgency.Critical
        readonly property bool passing:   src ? src.transient : false     // not worth keeping
        readonly property var actions:    src ? src.actions : (fake.actions ?? [])
        readonly property string image:   root.picture(src ? src.image : (fake.image ?? ""))
        readonly property string icon:    src ? (root.picture(src.appIcon) || root.picture(src.desktopEntry))
                                              : root.picture(fake.icon ?? "")
        // How long the pop-up stays, in ms. 0 means until you act on it.
        readonly property int timeout: critical ? 0
            : src && src.expireTimeout > 0 ? Math.max(2000, Math.min(20000, src.expireTimeout * 1000))
            : Settings.notifTimeout * 1000
    }
    Component { id: entryMaker; Entry {} }

    // Apps send a file path, a file:// address or just an icon name.
    function picture(s) {
        if (!s) return ""
        if (s.startsWith("/")) return "file://" + s
        if (s.startsWith("image://icon/")) s = s.slice(13).split("?")[0]    // an icon name in disguise
        else if (s.includes("://")) return s
        return iconNames[s] ? Quickshell.iconPath(s) : ""
    }

    // Every icon name the icon theme can draw. Asking for one it does not have
    // gives a black and magenta checkerboard instead of an error, so we look
    // the name up here first and fall back to the bell.
    property var iconNames: ({})
    Process {
        running: true
        command: ["sh", "-c", 'find -L /usr/share/icons/Adwaita /usr/share/icons/AdwaitaLegacy /usr/share/icons/hicolor /usr/share/pixmaps'
            + ' "$HOME/.local/share/icons/hicolor" "$HOME/.icons" /var/lib/flatpak/exports/share/icons/hicolor'
            + ' "$HOME/.local/share/flatpak/exports/share/icons/hicolor" -type f 2>/dev/null | sed "s|.*/||; s|\\.[a-z]*$||" | sort -u']
        stdout: StdioCollector {
            onStreamFinished: {
                const names = {}
                for (const n of text.split("\n")) names[n] = true
                root.iconNames = names
            }
        }
    }

    function add(entry) {
        list = [entry].concat(list)
        // Do not disturb keeps it for later; urgent things still come through.
        // over a game, even urgent ones can wait (Settings > Games)
        const urgent = entry.critical && !(Modes.mode === "game" && !Settings.gamesUrgent)
        if ((!quiet || urgent) && !centreOpen) popups = [entry].concat(popups)
        else if (!dnd && !urgent && !centreOpen) held = [entry].concat(held)
    }

    // The pop-up has been seen (or timed out): it stays in the centre.
    function seen(entry) {
        popups = popups.filter(e => e !== entry)
        if (entry.passing) dismiss(entry)
    }

    function forget(entry) {
        if (!list.includes(entry)) return
        // The app's object is about to go away. Keep what the card shows, so it
        // does not go blank while it slides out.
        entry.fake = { appName: entry.appName, summary: entry.summary, body: entry.body,
                       urgency: entry.urgency, icon: entry.icon, image: entry.image }
        list = list.filter(e => e !== entry)
        popups = popups.filter(e => e !== entry)
        entry.destroy(1000)
    }

    // Throw it away for good. Real ones tell the app, which calls `forget`.
    function dismiss(entry) {
        if (entry.src) entry.src.dismiss()
        else forget(entry)
    }

    // A click on the card: do what the app meant by it, or just dismiss.
    function activate(entry) {
        const act = entry.src ? entry.actions.find(a => a.identifier === "default") : null
        if (act) { act.invoke(); if (entry.src?.resident) seen(entry) }
        else dismiss(entry)
    }

    function invoke(entry, action) {
        if (entry.src) { action.invoke(); if (entry.src?.resident) seen(entry) }
        else forget(entry)
    }

    function clear(appName) {
        for (const e of list.slice())
            if (appName === undefined || e.appName === appName) dismiss(e)
    }

    function openCentre(open) {
        centreOpen = open
        if (open) popups = []       // they are all in the panel now
    }

    NotificationServer {
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            // An app replacing its own notification reuses the object: show it again.
            const old = root.list.find(e => e.src === n)
            if (old) {
                old.elapsed = 0; old.time = new Date()
                root.list = [old].concat(root.list.filter(e => e !== old))
                if ((!root.quiet || old.critical) && !root.centreOpen)
                    root.popups = [old].concat(root.popups.filter(e => e !== old))
                return
            }
            n.tracked = true
            const entry = entryMaker.createObject(root, { src: n })
            n.closed.connect(() => root.forget(entry))
            root.add(entry)
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle(): void { root.openCentre(!root.centreOpen) }
        function open(): void   { root.openCentre(true) }
        function close(): void  { root.openCentre(false) }
        function clear(): void  { root.clear() }
        function dnd(state: string): void { root.setDnd(state === "on" || state === "true") }
        function count(): int   { return root.count }
        // The same as a click on the n-th newest notification, or on its cross.
        function activate(index: int): void { if (root.list[index]) root.activate(root.list[index]) }
        function dismiss(index: int): void  { if (root.list[index]) root.dismiss(root.list[index]) }
        // The same as pressing one of its buttons (by the action's id).
        function press(index: int, action: string): void {
            const e = root.list[index]
            const act = e ? e.actions.find(a => a.identifier === action) : null
            if (act) root.invoke(e, act)
        }
        function status(): string {
            return (root.centreOpen ? "open" : "closed") + ", dnd " + (root.dnd ? "on" : "off")
                + (Modes.holdsNotifs ? ", held by " + Modes.mode + " mode (" + root.held.length + ")" : "")
                + ", " + root.count + " kept, " + root.popups.length + " popping up"
        }
        // A made-up notification, for trying the look without an app.
        // urgency: low | normal | critical. `actions` is a comma-separated list of button labels.
        function demo(summary: string, body: string, urgency: string): void { root.fake("Demo", summary, body, urgency, "") }
        function demoFrom(app: string, summary: string, body: string, urgency: string, actions: string): void {
            root.fake(app, summary, body, urgency, actions)
        }
    }

    function fake(app, summary, body, urgency, actions) {
        add(entryMaker.createObject(root, { fake: {
            appName: app, summary: summary, body: body,
            urgency: urgency === "critical" ? NotificationUrgency.Critical
                   : urgency === "low" ? NotificationUrgency.Low : NotificationUrgency.Normal,
            actions: actions ? actions.split(",").map(t => ({ identifier: t, text: t })) : []
        } }))
    }
}
