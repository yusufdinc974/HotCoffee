import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.services

// Pop-ups and the centre live once, on the screen you are looking at.
Scope {
    id: root
    readonly property var screen:
        Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]

    Popups { screen: root.screen }
    Centre { screen: root.screen }
}
