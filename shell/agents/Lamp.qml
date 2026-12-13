import QtQuick
import qs.services

// A small square status light for one agent: breathes while working,
// blinks when it needs you, steady when done.
Rectangle {
    id: lamp
    property string state_: "idle"
    property int size: 8
    width: size; height: size
    color: Agents.colorOf(state_)
    border.width: Theme.line; border.color: Theme.ink
    Behavior on color { ColorAnimation { duration: 200 } }

    SequentialAnimation on opacity {
        running: (lamp.state_ === "working" || lamp.state_ === "needs") && !Settings.effectsPaused
        loops: Animation.Infinite
        alwaysRunToEnd: true
        NumberAnimation { to: lamp.state_ === "needs" ? 0.25 : 0.45; duration: lamp.state_ === "needs" ? 420 : 1100; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: lamp.state_ === "needs" ? 420 : 1100; easing.type: Easing.InOutSine }
    }
}
