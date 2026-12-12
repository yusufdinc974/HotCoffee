import QtQuick
import qs.services

// The keyboard's place: a thick accent outline around the focused control.
// Put one inside any control that takes focus (activeFocusOnTab: true).
Rectangle {
    property Item target: parent
    property int gap: 4
    x: -gap; y: -gap
    width: (target ? target.width : 0) + gap * 2
    height: (target ? target.height : 0) + gap * 2
    z: 100
    color: "transparent"
    border.width: 3
    border.color: Theme.accent
    visible: target !== null && target.activeFocus
    // Scroll the nearest list or page so the focused control is in view.
    onVisibleChanged: if (visible) reveal()
    function reveal() {
        for (let f = target.parent; f; f = f.parent) {
            if (f.contentItem === undefined || f.contentY === undefined || f.flickableDirection === undefined) continue
            const top = target.mapToItem(f.contentItem, 0, 0).y - 8
            const bottom = top + target.height + 16
            let y = f.contentY
            if (top < y) y = top
            else if (bottom > y + f.height) y = bottom - f.height
            f.contentY = Math.max(0, Math.min(Math.max(0, f.contentHeight - f.height), y))
            return
        }
    }
    Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.ink }
    Rectangle { anchors.fill: parent; anchors.margins: 3; color: "transparent"; border.width: 1; border.color: Theme.paper }
}
