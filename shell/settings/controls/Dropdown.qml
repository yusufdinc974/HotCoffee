import QtQuick
import qs.services
import qs.retro

// A list to pick one thing from. It opens in place and pushes what is below
// it down, so nothing is ever hidden behind it.
Rectangle {
    id: drop
    property var model: []        // [{ value, label }]
    property var value
    property bool open: false
    property int columns: 1
    signal picked(var value)

    readonly property var current: model.find(o => o.value === value) ?? null

    implicitWidth: 220
    implicitHeight: 34 + (open ? list.implicitHeight + 8 : 0)
    color: Theme.paper
    border.width: Theme.line
    border.color: Theme.ink
    clip: true
    Behavior on implicitHeight { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    // Keys: Enter or Space opens and closes it, arrows pick the one before or after
    activeFocusOnTab: true
    onActiveFocusChanged: if (!activeFocus) open = false
    function step(by) {
        const at = model.findIndex(o => o.value === value)
        const next = model[Math.max(0, Math.min(model.length - 1, (at < 0 ? 0 : at) + by))]
        if (next && next.value !== value) picked(next.value)
    }
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) open = !open
        else if (k === Qt.Key_Escape && open) open = false
        else if (open && (k === Qt.Key_Up || k === Qt.Key_Down)) step(k === Qt.Key_Up ? -columns : columns)
        else if (k === Qt.Key_Left && (open || model.findIndex(o => o.value === value) > 0)) step(-1)
        else if (k === Qt.Key_Right) step(1)
        else return
        event.accepted = true
    }
    FocusRing { height: 34 + gap * 2 }

    Item {
        width: parent.width; height: 34
        Text {
            anchors.verticalCenter: parent.verticalCenter
            x: 16
            width: parent.width - 48
            elide: Text.ElideRight
            text: drop.current ? drop.current.label : (drop.value || "Choose…")
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
            color: Theme.text
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right; anchors.rightMargin: 14
            text: ""   // chevron down
            font.family: Theme.iconFont; font.pixelSize: 10
            color: Theme.muted
            rotation: drop.open ? 180 : 0
            Behavior on rotation { NumberAnimation { duration: 200 } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: drop.open = !drop.open }
    }

    Grid {
        id: list
        y: 36
        x: 5
        width: parent.width - 10
        columns: drop.columns
        Repeater {
            model: drop.model
            Rectangle {
                id: option
                required property var modelData
                readonly property bool on: drop.value === modelData.value
                width: list.width / drop.columns; height: 30
                color: on ? Theme.ink : (hover.hovered ? Theme.fill(4) : "transparent")
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12
                    text: option.modelData.label
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: option.on ? Font.DemiBold : Font.Medium
                    color: option.on ? Theme.paper : Theme.text
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { drop.open = false; drop.picked(option.modelData.value) } }
            }
        }
    }
}
