import QtQuick
import qs.services

// A key in a little box and what it does, for the hints along the bottom.
Row {
    id: hint
    property string keys
    property string word
    spacing: 6
    Rectangle {
        width: keyText.implicitWidth + 12; height: 20
        color: Theme.paper
        border.width: Theme.line; border.color: Theme.ink
        Text { id: keyText; anchors.centerIn: parent; text: hint.keys; color: Theme.ink
               font.family: Theme.monoFont; font.pixelSize: 11; font.weight: Font.DemiBold }
    }
    Text { anchors.verticalCenter: parent.verticalCenter; text: hint.word; color: Theme.text
           font.family: Theme.uiFont; font.pixelSize: 12 }
}
