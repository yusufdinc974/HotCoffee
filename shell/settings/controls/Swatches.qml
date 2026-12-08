import QtQuick
import qs.services

// A strip of colour dots, slightly overlapping, e.g. the colours of a theme.
Row {
    id: strip
    property var colors: []
    property int size: 18
    property color rim: Theme.surface
    spacing: -5

    Repeater {
        model: strip.colors
        Rectangle {
            required property var modelData
            width: strip.size; height: strip.size; radius: strip.size / 2
            color: modelData
            border.width: 2; border.color: strip.rim
        }
    }
}
