import QtQuick
import qs.services

// A few choices side by side; the chosen one is filled with the accent.
Rectangle {
    id: seg
    property var model: []        // [{ value, label }]
    property var value
    signal picked(var value)

    implicitHeight: 34; implicitWidth: row.implicitWidth + 8; radius: 17
    color: Theme.alpha(Theme.text, 0.06)
    border.width: 1; border.color: Theme.outline

    Row {
        id: row
        anchors.centerIn: parent
        Repeater {
            model: seg.model
            Rectangle {
                id: option
                required property var modelData
                readonly property bool on: seg.value === modelData.value
                width: label.implicitWidth + 28; height: 26; radius: 13
                color: on ? Theme.accent : (hover.hovered && seg.enabled ? Theme.faint : "transparent")
                Behavior on color { ColorAnimation { duration: 160 } }
                Text {
                    id: label
                    anchors.centerIn: parent
                    text: option.modelData.label
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: option.on ? Theme.bg : Theme.text
                }
                HoverHandler { id: hover; cursorShape: seg.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { enabled: seg.enabled; onTapped: seg.picked(option.modelData.value) }
            }
        }
    }
}
