import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The two corner chips. The strip itself is invisible and lets clicks through;
// it only reserves the space so windows do not sit under the chips.
PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: Settings.barHeight + Settings.barMargin
    exclusiveZone: implicitHeight
    color: "transparent"
    WlrLayershell.namespace: Theme.riceId + "-bar"

    mask: Region {
        Region { item: left }
        Region { item: right }
    }

    Chip {
        id: left
        x: Settings.barMargin + 4
        y: Settings.barMargin
        Workspaces {}
    }

    Chip {
        id: right
        x: parent.width - width - Settings.barMargin - 4
        y: Settings.barMargin
        Status {}
    }
}
