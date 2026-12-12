pragma Singleton
import Quickshell
import Quickshell.Hyprland
import QtQuick

// Focus follows the mouse for ordinary windows, but while one of the shell's
// pop-ups (Settings, the launcher, the power menu ...) is open the keyboard
// stays with it wherever the mouse goes. Each pop-up holds focus through a
// retro/HoldFocus item; when the last one closes, the setting comes back.
Singleton {
    id: root

    property var holders: []
    readonly property bool held: holders.length > 0
    readonly property bool follow: Settings.all?.look?.focus_follows_mouse ?? true
    readonly property int mode: follow && !held ? 1 : 2

    function hold(item, on) {
        const next = holders.filter(h => h !== item)
        if (on) next.push(item)
        holders = next
    }

    onModeChanged: Hyprland.dispatch("function() hl.config({ input = { follow_mouse = " + mode + " } }) end")
}
