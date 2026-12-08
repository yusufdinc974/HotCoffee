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
    readonly property bool locked: session.locked
    readonly property bool checking: pam.active

    property string wallpaper: ""
    property string note: ""        // one plain line under the password field
    property int failures: 0        // each bump shakes the field and empties it
    property string pending: ""     // the password PAM is about to ask for
    property string pamSaid: ""     // PAM's own words, e.g. "account is locked"
    signal typed(string text)       // test runs: put text in the field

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
        session.locked = true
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
                session.locked = false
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
        WlSessionLockSurface {
            color: Theme.bg
            LockSurface { anchors.fill: parent; lockRoot: root }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock() }
        function isLocked(): bool { return root.locked }
        function status(): string { return root.checking ? "checking" : root.note }
        // The three below only work in a test run (HOTCOFFEE_DRY_RUN=1).
        function unlock(): void { if (root.dryRun) session.locked = false }
        function type(text: string): void { if (root.dryRun) root.typed(text) }
        function tryPassword(text: string): void {
            if (!root.dryRun) return
            root.typed(text)
            root.submit(text)
        }
    }
}
