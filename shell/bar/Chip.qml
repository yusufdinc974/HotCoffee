import QtQuick
import qs.services

// A small rounded panel: the building block of the bar.
Rectangle {
    id: chip
    default property alias content: row.data
    property int padding: 14

    implicitHeight: Settings.barHeight
    implicitWidth: row.implicitWidth + padding * 2
    radius: Math.min(Settings.barRadius, height / 2)
    color: Theme.panel
    border.width: 1
    border.color: Theme.outline

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 12
    }
}
