import QtQuick
import qs.services
import qs.retro

// A few choices side by side; the chosen one is filled with the accent.
Rectangle {
    id: seg
    property var model: []        // [{ value, label }]
    property var value
    signal picked(var value)

    implicitHeight: 34; implicitWidth: row.implicitWidth + 8
    color: Theme.paper
    border.width: Theme.line; border.color: Theme.ink

    activeFocusOnTab: true
    function step(by) {
        const at = model.findIndex(o => o.value === value)
        const next = model[Math.max(0, Math.min(model.length - 1, (at < 0 ? 0 : at) + by))]
        if (next && next.value !== value) picked(next.value)
    }
    Keys.onPressed: event => {
        if (!enabled) return
        // Left / Right pick; Left on the first one is left to the page (back to the list)
        const at = model.findIndex(o => o.value === value)
        if (event.key === Qt.Key_Left && at > 0) step(-1)
        else if (event.key === Qt.Key_Right) step(1)
        else return
        event.accepted = true
    }
    FocusRing {}

    Row {
        id: row
        anchors.centerIn: parent
        Repeater {
            model: seg.model
            Rectangle {
                id: option
                required property var modelData
                readonly property bool on: seg.value === modelData.value
                width: label.implicitWidth + 28; height: 26
                color: on ? Theme.ink : (hover.hovered && seg.enabled ? Theme.fill(4) : "transparent")
                Behavior on color { ColorAnimation { duration: 160 } }
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: option.modelData.label
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: option.on ? Theme.paper : Theme.text
                }
                HoverHandler { id: hover; cursorShape: seg.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { enabled: seg.enabled; onTapped: seg.picked(option.modelData.value) }
            }
        }
    }
}
