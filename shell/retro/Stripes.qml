import QtQuick
import qs.services

// The ruled lines either side of a window's title.
Column {
    property color color: Theme.ink
    property int count: 3
    spacing: 2
    Repeater {
        model: parent.count
        Rectangle { width: parent.width; height: 1; color: parent.color }
    }
}
