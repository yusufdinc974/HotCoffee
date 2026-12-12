import QtQuick
import qs.services

// Put inside a pop-up: while `when` is true the keyboard stays with it even
// when the mouse rests on another window (see services/FocusHold).
Item {
    id: hold
    property bool when: false
    visible: false
    onWhenChanged: FocusHold.hold(hold, when)
    Component.onCompleted: if (when) FocusHold.hold(hold, true)
    Component.onDestruction: FocusHold.hold(hold, false)
}
