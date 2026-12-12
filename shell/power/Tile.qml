import QtQuick
import qs.services

// One big choice in the power menu: an icon in a round blob, and a word.
Rectangle {
    id: tile
    property string label
    property string icon
    property color tint: Theme.accent
    property bool selected: false
    property bool armed: false      // pressed once, waiting for the second press
    signal pressed()
    signal entered()

    width: 156; height: 172
    color: armed ? tint : selected ? Theme.fill(4) : Theme.paper
    border.width: selected ? 2 : Theme.line
    border.color: Theme.ink
    Rectangle { z: -1; x: Theme.drop; y: Theme.drop; width: parent.width; height: parent.height; color: Theme.shadow }
    Behavior on color { ColorAnimation { duration: 160 } }
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

    Rectangle {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 26 }
        width: 76; height: 76
        color: tile.armed ? Theme.paper : tile.selected ? tile.tint : Theme.fill(3)
        border.width: Theme.line; border.color: Theme.ink
        Behavior on color { ColorAnimation { duration: 160 } }
        Text {
            anchors.centerIn: parent
            text: tile.icon
            color: Theme.ink
            font.family: Theme.iconFont; font.pixelSize: 34
        }
        // A little wiggle says "are you sure?" without a dialog.
        SequentialAnimation on rotation {
            running: tile.armed
            loops: Animation.Infinite
            alwaysRunToEnd: true
            NumberAnimation { to: -9; duration: 110 }
            NumberAnimation { to: 9;  duration: 220 }
            NumberAnimation { to: 0;  duration: 110 }
            PauseAnimation { duration: 500 }
        }
    }
    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 24 }
        text: tile.armed ? "Sure?" : tile.label
        color: tile.armed ? Theme.bg : Theme.text
        font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
    }

    HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) tile.entered() }
    TapHandler { onTapped: tile.pressed() }
}
