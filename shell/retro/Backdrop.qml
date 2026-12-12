import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The desk behind the windows: the theme's colour with its drawn pattern
// (grid, dots, checks, stripes, scan lines or a weave). It shows when you
// picked the pattern, and while the theme's wallpaper is not downloaded yet.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.desk
    visible: Settings.background === "pattern" || Theme.wallpaper === ""
    WlrLayershell.namespace: Theme.riceId + "-backdrop"
    WlrLayershell.layer: WlrLayer.Bottom   // above the wallpaper program, below the desktop pages

    Pattern {
        anchors.fill: parent
        pattern: Theme.pattern
    }
}
