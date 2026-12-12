pragma Singleton
import Quickshell
import QtQuick

// The desktop mode, and what it means for the shell. One place, so the bar,
// the island, notifications and agent alerts all agree. The window side
// (gaps, dimming, blur) is done by `hotcoffee mode`, which also writes the
// `mode` setting this file follows.
Singleton {
    id: root

    readonly property var list: [
        { id: "normal",  label: "Normal",  icon: "", hint: "Everything on: bar, island, widgets, animations." },
        { id: "focus",   label: "Focus",   icon: "", hint: "The bar becomes a thin line, other windows dim, notifications wait." },
        { id: "zen",     label: "Zen",     icon: "", hint: "One window, edge to edge. Nothing else is drawn." },
        { id: "meeting", label: "Meeting", icon: "", hint: "Notifications are silent and agents wait until the call is over." },
        { id: "cinema",  label: "Cinema",  icon: "", hint: "No bar, no gaps, and the room dims around the film." },
        { id: "game",    label: "Gaming",  icon: "", hint: "Blur and animations off, nothing pops up over the game." }
    ]
    readonly property string mode: list.some(m => m.id === Settings.mode) ? Settings.mode : "normal"
    readonly property var current: list.find(m => m.id === mode)
    readonly property bool normal: mode === "normal"

    // What each mode means for the shell
    readonly property bool barShown: normal || mode === "meeting" || mode === "game"
    readonly property bool islandShown: barShown
    readonly property bool holdsNotifs: !normal                               // pop-ups wait in the centre (urgent ones still show)
    readonly property bool holdsAlerts: mode === "meeting" || mode === "game" // "needs you" waits until the mode ends
    readonly property bool chime: normal                                      // the agent chime

    function set(name) { Quickshell.execDetached([Settings.riceId, "mode", name]) }
    function label(id) { return (list.find(m => m.id === id) ?? list[0]).label }

    // When this mode was entered, for "in a meeting for 12 min"
    property real since: Date.now() / 1000
    // Leaving a mode: held notifications and queued alerts come out now.
    // `timed` says its own timer ended it.
    signal left(string previous, bool timed)
    signal entered()
    property string last: "normal"
    property bool timedOut: false
    onModeChanged: {
        if (mode === last) return
        const previous = last, timed = timedOut && mode === "normal"
        since = Date.now() / 1000
        timedOut = false
        last = mode
        // a moment later, so everything above (barShown, holdsNotifs, until) already describes the new mode
        Qt.callLater(() => { if (previous !== "normal") root.left(previous, timed); root.entered() })
    }

    // A mode with a timer (`hotcoffee mode focus 25`) returns to normal by itself
    readonly property real until: normal ? 0 : (Settings.modes.until ?? 0)
    readonly property real total: (Settings.modes.minutes ?? 0) * 60
    property real now: Date.now() / 1000
    readonly property int remaining: until > 0 ? Math.max(0, Math.ceil(until - now)) : 0
    readonly property string remainingText: remaining >= 60 ? Math.ceil(remaining / 60) + " min" : remaining + " s"
    onUntilChanged: now = Date.now() / 1000
    Timer {
        interval: 1000; repeat: true; running: root.until > 0 || root.mode === "meeting"
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now() / 1000
            if (root.until > 0 && root.now >= root.until && !root.timedOut) { root.timedOut = true; root.set("normal") }
        }
    }
}
