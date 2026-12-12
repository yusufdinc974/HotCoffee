import QtQuick
import qs.services

// A soft card that groups a few settings.
Rectangle {
    id: section
    default property alias content: column.data

    width: parent ? parent.width : 0
    implicitHeight: column.implicitHeight + 8
    color: Theme.paper
    border.width: Theme.line; border.color: Theme.ink

    Column {
        id: column
        y: 4
        width: parent.width
    }
}
