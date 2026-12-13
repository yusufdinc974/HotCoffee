pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick

// The open windows, as Hyprland lists them (`hyprctl clients -j`): place,
// size, workspace and how recently each was used. Read again on refresh(),
// which the overview and the Alt + Tab switcher call when they open.
Singleton {
    id: root

    property var list: []        // windows on normal workspaces, most recently used first
    property var monitors: []    // [{name, x, y, width, height, scale, activeWorkspace}]
    signal refreshed()

    function refresh() { clients.running = true; mons.running = true }

    Process {
        id: clients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.list = JSON.parse(text)
                        .filter(c => c.mapped && c.workspace && c.workspace.id > 0)
                        .sort((a, b) => a.focusHistoryID - b.focusHistoryID)
                } catch (e) { root.list = [] }
                root.refreshed()
            }
        }
    }
    Process {
        id: mons
        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.monitors = JSON.parse(text).map(m => ({
                        name: m.name, x: m.x, y: m.y, scale: m.scale,
                        width: m.width / m.scale, height: m.height / m.scale,
                        activeWorkspace: m.activeWorkspace?.id ?? 1, focused: m.focused
                    }))
                } catch (e) { root.monitors = [] }
            }
        }
    }

    // The Wayland window for live pictures (ScreencopyView), by Hyprland address
    function toplevel(address) {
        const bare = String(address).replace(/^0x/, "")
        return Hyprland.toplevels.values.find(t => String(t.address).replace(/^0x/, "") === bare)?.wayland ?? null
    }
    function icon(cls) {
        const entry = DesktopEntries.heuristicLookup(cls) ?? DesktopEntries.byId(cls)
        return Quickshell.iconPath(entry?.icon ?? cls, "application-x-executable")
    }
    function focus(address) { Hyprland.dispatch('hl.dsp.focus({ window = "address:' + address + '" })') }
    // workspace: a number, or a Hyprland selector such as "emptynm" (the next empty one)
    function moveTo(address, workspace, follow) {
        Hyprland.dispatch('hl.dsp.window.move({ workspace = ' + JSON.stringify(workspace) + ', follow = ' + (follow ? "true" : "false")
                          + ', window = "address:' + address + '" })')
    }
    function goTo(workspace) { Hyprland.dispatch("hl.dsp.focus({ workspace = " + workspace + " })") }
}
