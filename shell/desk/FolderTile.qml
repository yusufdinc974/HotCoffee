import QtQuick
import qs.services

// A little drawn folder in the project's own colour, with its first letter.
Item {
    id: tile
    property string name: ""
    property int size: 52
    readonly property color tint: Projects.tint(name)
    width: size; height: Math.round(size * 0.86)

    Rectangle {   // the tab
        width: parent.width * 0.5; height: parent.height * 0.4
        radius: height * 0.42
        color: Qt.darker(tile.tint, 1.25)
    }
    Rectangle {   // the folder
        y: parent.height * 0.16
        width: parent.width; height: parent.height * 0.84
        radius: tile.size * 0.2
        color: tile.tint
        Text {
            anchors.centerIn: parent
            text: tile.name.charAt(0).toUpperCase()
            font.family: Theme.uiFont; font.pixelSize: Math.round(tile.size * 0.4); font.weight: Font.Bold
            color: Theme.dark ? Theme.bg : Theme.surface
        }
    }
}
