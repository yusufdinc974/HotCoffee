import QtQuick
import qs.services

// A strip of colour dots, slightly overlapping, e.g. the colours of a theme.
Row {
    id: strip
    property var colors: []
    property int size: 18
    property color rim: Theme.ink
    spacing: -5

    Repeater {
        model: strip.colors
        Rectangle {
            required property var modelData
            width: strip.size; height: strip.size
            color: modelData
            border.width: Theme.line; border.color: strip.rim
        }
    }
}
