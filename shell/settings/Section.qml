import QtQuick
import qs.services

// A soft card that groups a few settings.
Rectangle {
    id: section
    default property alias content: column.data

    width: parent ? parent.width : 0
    implicitHeight: column.implicitHeight + 8
    radius: 18
    color: Theme.mix(Theme.surface, Theme.bg, 0.45)
    border.width: 1; border.color: Theme.outline

    Column {
        id: column
        y: 4
        width: parent.width
    }
}
