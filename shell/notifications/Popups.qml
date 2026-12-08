import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// New notifications stack up in the top-right corner, under the status chip.
PanelWindow {
    id: win
    anchors { top: true; right: true }
    margins.right: Settings.barMargin + 4
    implicitWidth: 380
    implicitHeight: 720
    color: "transparent"
    visible: Notifs.popups.length > 0 || linger.running
    WlrLayershell.namespace: Theme.riceId + "-notifications"
    WlrLayershell.layer: WlrLayer.Overlay

    // Only the cards take clicks; the rest of the strip lets them through.
    mask: Region { item: stack }

    // Stay up long enough for the last card to slide away.
    Timer { id: linger; interval: 400 }
    Connections { target: Notifs; function onPopupsChanged() { linger.restart() } }

    ListView {
        id: stack
        y: 8
        width: parent.width
        height: contentHeight
        spacing: 10
        interactive: false
        // Newest on top. Four at a time; the older ones wait their turn.
        model: ScriptModel { values: Notifs.popups.slice(0, 4) }
        delegate: Card {
            required property var modelData
            entry: modelData
            popup: true
            width: stack.width
        }
        add: Transition {
            NumberAnimation { property: "x"; from: 120; to: 0; duration: 240; easing.type: Easing.OutCubic }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
        }
        remove: Transition {
            NumberAnimation { property: "x"; to: 120; duration: 200; easing.type: Easing.InCubic }
            NumberAnimation { property: "opacity"; to: 0; duration: 200 }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
            NumberAnimation { property: "x"; to: 0; duration: 200 }
            NumberAnimation { property: "opacity"; to: 1; duration: 200 }
        }
    }
}
