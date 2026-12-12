pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// The pairing helper: `hotcoffee bt agent` is BlueZ's default agent, and asks
// here when a device wants a code checked or typed. The Network window shows
// the question (and opens itself for it).
Singleton {
    id: root

    property var request: null        // { id, kind, device, passkey | code }
    property string error: ""
    readonly property bool on: ((Settings.all.bluetooth ?? ({})).agent ?? true) && Bluetooth.defaultAdapter !== null

    function answer(text) {
        if (!request) return
        if (request.id > 0) proc.write(JSON.stringify({ id: request.id, answer: text }) + "\n")
        request = null
    }

    Process {
        id: proc
        running: root.on
        command: [Theme.riceId, "bt", "agent"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let m
                try { m = JSON.parse(line) } catch (e) { return }
                if (m.kind === "ready") root.error = ""
                else if (m.kind === "error") root.error = m.text
                else if (m.kind === "cancel") root.request = null
                else root.request = m
            }
        }
    }
}
