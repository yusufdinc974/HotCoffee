import QtQuick
import Quickshell.Hyprland
import qs.services

// One dot per workspace: a long accent pill for the current one,
// a solid dot when it has windows, a faint dot when it is empty.
// On a left or right bar the dots stack and the pill stands upright.
Grid {
    id: root
    property bool vertical: BarLayout.vertical
    rows: vertical ? -1 : 1
    columns: vertical ? 1 : -1
    spacing: 7

    Repeater {
        model: Settings.workspaces

        Item {
            id: dot
            required property int index
            readonly property int wsId: index + 1
            readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
            readonly property bool current: Hyprland.focusedWorkspace?.id === wsId
            readonly property bool occupied: ws !== null
            property real stretch: current ? 24 : 8     // the long side of the dot
            Behavior on stretch { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }

            implicitHeight: root.vertical ? stretch : 16
            implicitWidth: root.vertical ? 16 : stretch

            Rectangle {
                anchors.centerIn: parent
                height: root.vertical ? dot.stretch : 8
                width: root.vertical ? 8 : dot.stretch
                radius: 4
                color: dot.current ? Theme.accent
                     : dot.occupied ? Theme.text
                     : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, hover.hovered ? 0.8 : 0.4)
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Hyprland.dispatch("hl.dsp.focus({ workspace = " + dot.wsId + " })") }
        }
    }
}
