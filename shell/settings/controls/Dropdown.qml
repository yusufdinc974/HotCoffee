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

    // Keys: Enter or Space opens it; inside, the arrows move a mark and Enter takes the
    // marked one (Esc keeps what was there). Nothing changes until Enter, which matters
    // for the keyboard layout: each step would switch the keys you are typing with.
    // Closed, the arrows belong to the window (they move to the next control).
    property int mark: -1
    activeFocusOnTab: true
    onActiveFocusChanged: if (!activeFocus) open = false
    onOpenChanged: if (open) mark = Math.max(0, model.findIndex(o => o.value === value))
    function step(by) { mark = Math.max(0, Math.min(model.length - 1, mark + by)) }
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (open && model[mark] && model[mark].value !== value) picked(model[mark].value)
            open = !open
        }
        else if (k === Qt.Key_Escape && open) open = false
        else if (open && (k === Qt.Key_Up || k === Qt.Key_Down)) step(k === Qt.Key_Up ? -columns : columns)
        else if (open && (k === Qt.Key_Left || k === Qt.Key_Right)) step(k === Qt.Key_Left ? -1 : 1)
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
                required property int index
                readonly property bool on: drop.value === modelData.value
                width: list.width / drop.columns; height: 30
                color: on ? Theme.ink : (hover.hovered ? Theme.fill(4) : "transparent")
                border.width: drop.open && drop.mark === index ? 2 : 0     // where Enter would land
                border.color: Theme.accent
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
