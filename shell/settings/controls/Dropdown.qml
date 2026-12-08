import QtQuick
import qs.services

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
    radius: 17
    color: Theme.alpha(Theme.text, 0.06)
    border.width: open ? 2 : 1
    border.color: open ? Theme.accent : Theme.outline
    clip: true
    Behavior on implicitHeight { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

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
                width: list.width / drop.columns; height: 30; radius: 13
                color: on ? Theme.accent : (hover.hovered ? Theme.faint : "transparent")
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12
                    text: option.modelData.label
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: option.on ? Font.DemiBold : Font.Medium
                    color: option.on ? Theme.bg : Theme.text
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { drop.open = false; drop.picked(option.modelData.value) } }
            }
        }
    }
}
