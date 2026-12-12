import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.services

// The lock screen (Super + L). The compositor keeps the session locked until
// PAM accepts the password, even if this program dies.
Scope {
    id: root

    // Test runs only: lets the sandbox release the lock without a password.
    readonly property bool dryRun: Quickshell.env("HOTCOFFEE_DRY_RUN") === "1"
    // Kept by hand: the lock object does not always say when it lets go
    property bool locked: false
    function setLocked(on) { session.locked = on; locked = on }
    readonly property bool checking: pam.active

    property string wallpaper: ""
    property string note: ""        // one plain line under the password field
    property int failures: 0        // each bump shakes the field and empties it
    property string pending: ""     // the password PAM is about to ask for
    property string pamSaid: ""     // PAM's own words, e.g. "account is locked"
    signal typed(string text)       // test runs: put text in the field

    // What the lock shows: "watch" is the agents board (who is working, for how
    // long, doing what kind of thing; never a prompt, a file or a command),
    // "plain" the clock. Left / Right on the lock screen switch between them.
    property string view: "plain"
    readonly property bool busy: Agents.working.length + Agents.needing.length > 0
    function pickView(asked) {
        const mode = asked === "watch" || asked === "plain" ? asked : Settings.lockMode
        return mode === "auto" ? (Agents.count > 0 ? "watch" : "plain") : mode
    }

    // Nothing behind the lock is stopped. While agents work the laptop does not
    // sleep, and with the board showing the screen stays on too.
    readonly property string holdWanted: !locked || !Settings.lockKeepAwake || !busy ? ""
        : view === "watch" && Settings.lockScreenOn ? "sleep:idle" : "sleep"
    property string holding: ""
    function applyHold() {
        if (holding === holdWanted) return
        holding = holdWanted
        Quickshell.execDetached([Theme.riceId, "hold", holding || "off"])
    }
    onHoldWantedChanged: if (holdWanted === "") applyHold(); else holdTimer.restart()   // let go at once
    Timer {           // agents flick between states: settle before starting a process
        id: holdTimer
        interval: 1500
        onTriggered: root.applyHold()
    }

    function lockAs(asked) {
        if (!session.locked) view = pickView(asked)
        lock()
    }
    function lock() {
        // A lock that will not open again is worse than none: it stays off
        // until you switch it on, after trying your password in a test session.
        if (!Settings.lockEnabled && !dryRun) {
            Quickshell.execDetached(["notify-send", "-a", "HotCoffee", "The lock screen is switched off",
                "Try it in a test session first, then run: " + Theme.riceId + " set lock.enabled true"])
            return
        }
        note = ""
        wall.running = true
        setLocked(true)
    }
    function submit(password) {
        if (pam.active || password === "") return
        pending = password
        pamSaid = ""
        note = ""
        if (!pam.start()) fail("Password check is not available on this system")
    }
    function fail(text) {
        pending = ""
        note = text
        failures++
    }

    PamContext {
        id: pam
        config: Settings.lockPamService
        onPamMessage: {
            if (responseRequired) respond(root.pending)
            else if (messageIsError && message) root.pamSaid = message
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.pending = ""
                root.note = ""
                root.setLocked(false)
            } else if (result === PamResult.MaxTries) {
                root.fail("Too many tries. Wait a moment, then try again")
            } else if (result === PamResult.Error) {
                root.fail("Password check failed: " + (root.pamSaid || "PAM error"))
            } else {
                root.fail(root.pamSaid || "Try again")
            }
        }
        onError: error => root.fail("Password check is not available (" + PamError.toString(error) + ")")
    }

    // The wallpaper can change at any time, so ask for it on every lock.
    Process {
        id: wall
        command: [Theme.riceId, "wallpaper", "current"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path.startsWith("/")) root.wallpaper = path
            }
        }
    }

    WlSessionLock {
        id: session
        onLockStateChanged: root.locked = locked
        WlSessionLockSurface {
            color: Theme.bg
            LockSurface { anchors.fill: parent; lockRoot: root }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lockAs("") }
        function lockAs(view: string): void { root.lockAs(view) }
        function view(): string { return root.view }
        function setView(view: string): void { if (root.locked) root.view = view === "watch" ? "watch" : "plain" }
        function isLocked(): bool { return root.locked }
        function status(): string { return root.checking ? "checking" : root.note }
        // The three below only work in a test run (HOTCOFFEE_DRY_RUN=1).
        function unlock(): void { if (root.dryRun) root.setLocked(false) }
        function type(text: string): void { if (root.dryRun) root.typed(text) }
        function tryPassword(text: string): void {
            if (!root.dryRun) return
            root.typed(text)
            root.submit(text)
        }
    }
}
