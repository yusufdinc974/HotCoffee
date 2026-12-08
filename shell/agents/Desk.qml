import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// The Agents workspace: on one workspace (2 by default) the deck is part of
// the desktop itself, drawn above the wallpaper and below your windows.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: Theme.riceId + "-desk"
    WlrLayershell.layer: WlrLayer.Bottom

    readonly property bool here: Hyprland.focusedWorkspace?.id === Settings.agentsWorkspace
    visible: here || body.opacity > 0

    Item {
        id: body
        anchors.fill: parent
        opacity: win.here ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }

        Rectangle {   // a soft veil so the deck reads well on any wallpaper
            anchors.fill: parent
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.dark ? 0.55 : 0.5)
        }
        Deck {
            anchors.fill: parent
            anchors.margins: 48
            anchors.topMargin: 28
        }
    }
}
