import QtQuick
import Quickshell.Hyprland
import qs.services

// Workspace numbers: the current one printed in reverse (paper on ink),
// one with windows in ink, an empty one faint. On a left or right bar they stack.
Grid {
    id: root
    property bool vertical: BarLayout.vertical
    columns: vertical ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
    spacing: 2

    Repeater {
        model: Settings.workspaces

        Rectangle {
            id: cell
            required property int index
            readonly property int wsId: index + 1
            readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
            readonly property bool current: Hyprland.focusedWorkspace?.id === wsId
            readonly property bool occupied: ws !== null
            implicitWidth: 18; implicitHeight: 18
            color: current ? Theme.barInk : hover.hovered ? Theme.alpha(Theme.barInk, 0.12) : "transparent"

            Text {
                anchors.centerIn: parent
                text: cell.wsId
                font.family: Theme.uiFont; font.pixelSize: 12
                font.weight: cell.current || cell.occupied ? Font.DemiBold : Font.Normal
                color: cell.current ? Theme.barPaper : cell.occupied ? Theme.barInk : Theme.alpha(Theme.barInk, 0.4)
            }
            // a window is here: a small mark under the number
            Rectangle {
                visible: cell.occupied && !cell.current
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: 6; height: 1; color: Theme.barInk
            }

            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Hyprland.dispatch("hl.dsp.focus({ workspace = " + cell.wsId + " })") }
        }
    }
}
