import QtQuick
import Quickshell.Hyprland
import qs.services

// One dot per workspace: a long accent pill for the current one,
// a solid dot when it has windows, a faint dot when it is empty.
Row {
    id: root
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

            implicitHeight: 16
            implicitWidth: pill.width
            anchors.verticalCenter: parent.verticalCenter

            Rectangle {
                id: pill
                anchors.verticalCenter: parent.verticalCenter
                height: 8
                width: dot.current ? 24 : 8
                radius: 4
                color: dot.current ? Theme.accent
                     : dot.occupied ? Theme.text
                     : Qt.rgba(Theme.muted.r, Theme.muted.g, Theme.muted.b, hover.hovered ? 0.8 : 0.4)
                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                Behavior on color { ColorAnimation { duration: 180 } }
            }

            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Hyprland.dispatch("hl.dsp.focus({ workspace = " + dot.wsId + " })") }
        }
    }
}
