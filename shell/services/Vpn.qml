pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The VPN as NetworkManager (and the optional Mullvad or Proton hook) sees it.
// Read from `hotcoffee vpn status --json` whenever NetworkManager says
// something changed; switched through the same command.
Singleton {
    id: root

    property var data: ({ connections: [], active: [], on: false, label: "", provider: "none" })
    readonly property bool on: data.on ?? false
    readonly property string label: data.label ?? ""
    readonly property var connections: data.connections ?? []
    readonly property string provider: data.provider ?? "none"
    readonly property bool hasAny: connections.length > 0 || provider !== "none"
    property bool busy: false
    property string error: ""

    function refresh() { reader.running = true }
    function run(args) {
        busy = true
        error = ""
        doer.command = [Theme.riceId, "vpn", ...args]
        doer.running = true
    }
    function toggle() { run(["toggle"]) }
    function up(name) { run(["up", name]) }
    function down(name) { run(["down", name]) }
    function importFile(path) { run(["import", path]) }
    function openApp() { Quickshell.execDetached([Theme.riceId, "vpn", "app"]) }

    Process {
        id: reader
        command: [Theme.riceId, "vpn", "status", "--json"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: { try { root.data = JSON.parse(text) } catch (e) { } }
        }
    }
    Process {
        id: doer
        stderr: StdioCollector { id: doerErr }
        onExited: code => {
            root.busy = false
            if (code !== 0) root.error = doerErr.text.trim().split("\n").pop()
            root.refresh()
        }
    }
    // vpn.provider may have changed
    property string providerSetting: ((Settings.all.vpn ?? ({})).provider) ?? "none"
    onProviderSettingChanged: refresh()

    // NetworkManager tells us when anything changes; a burst becomes one read
    Process {
        command: ["nmcli", "monitor"]
        running: true
        stdout: SplitParser { onRead: settle.restart() }
    }
    Timer { id: settle; interval: 700; onTriggered: root.refresh() }
    // Mullvad's own daemon does not talk to NetworkManager: ask it now and then
    Timer { interval: 20000; repeat: true; running: root.provider === "mullvad"; onTriggered: root.refresh() }

    IpcHandler {
        target: "vpn"
        function toggle(): void { root.toggle() }
        function refresh(): void { root.refresh() }
        function state(): string { return root.on ? "on: " + root.label : "off" }
    }
}
