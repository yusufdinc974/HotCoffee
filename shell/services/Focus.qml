pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The focus timer (Pomodoro) as `hotcoffee focus` keeps it in focus.json.
// This only counts down on screen; when a phase's time is up it asks the
// command line tool to move on (break, XP, do not disturb, focus mode).
Singleton {
    id: root
    property var data: ({ phase: "idle" })
    readonly property string phase: data.phase ?? "idle"
    readonly property bool active: phase !== "idle"
    readonly property bool paused: (data.paused ?? 0) > 0
    readonly property bool running: active && !paused
    readonly property bool working: phase === "work"
    readonly property int length: data.length ?? 0
    readonly property int todayRounds: data.today_rounds ?? 0
    readonly property int todayMinutes: data.today_minutes ?? 0
    readonly property int round: data.round ?? 0
    readonly property int quest: data.quest ?? 0
    readonly property string ready: data.ready ?? "work"
    readonly property var names: ({ work: "Focus", short: "Short break", long: "Long break", idle: "Ready" })
    readonly property string name: names[phase] ?? "Ready"

    // Settings (focus.*), with the same limits as hub/focus.py
    readonly property var cfg: Settings.all.focus ?? ({})
    readonly property int workMinutes: Math.max(1, Math.min(180, cfg.work ?? 25))
    readonly property int shortMinutes: Math.max(1, Math.min(60, cfg.short ?? 5))
    readonly property int longMinutes: Math.max(1, Math.min(90, cfg.long ?? 15))
    readonly property int rounds: Math.max(1, Math.min(12, cfg.rounds ?? 4))
    function minutesOf(p) { return p === "short" ? shortMinutes : p === "long" ? longMinutes : workMinutes }

    property real now: Date.now() / 1000
    readonly property int left: !active ? 0 : paused ? data.paused : Math.max(0, Math.round((data.until ?? 0) - now))
    readonly property real progress: length > 0 ? 1 - left / length : 0
    function clock(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") }
    readonly property string leftText: clock(left)

    function run(words) { Quickshell.execDetached([Theme.riceId, "focus"].concat(words)) }
    function start(questId) { run(questId !== undefined ? ["start", "--quest", String(questId)] : ["start"]) }
    function toggle() { run(["toggle"]) }
    function skip() { run(["skip"]) }
    function stop() { run(["stop"]) }
    function more() { run(["more"]) }
    function setQuest(id) { run(["quest", "--quest", String(id)]) }

    property bool asked: false
    Timer {
        interval: 1000; repeat: true; running: root.running; triggeredOnStart: true
        onTriggered: {
            root.now = Date.now() / 1000
            if (root.left <= 0 && !root.asked) { root.asked = true; root.run(["tick"]) }
        }
    }
    FileView {
        id: file
        path: Theme.stateDir + "/focus.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.data = JSON.parse(file.text()); root.asked = false; root.now = Date.now() / 1000 } catch (e) { retry.restart() } }
        onLoadFailed: root.data = ({ phase: "idle" })
    }
    Timer { id: retry; interval: 150; onTriggered: file.reload() }
}
