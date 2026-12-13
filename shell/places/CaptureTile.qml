import QtQuick
import qs.services
import qs.retro

// One big button of the Capture window: a glyph, a word and its key cap.
Item {
    id: tile
    property string glyph
    property string label
    property string note
    property string key
    property color fill: Theme.fill(0)
    property bool hot: false                 // drawn pressed in (recording: the stop tile)
    signal clicked()

    implicitWidth: 104; implicitHeight: 92
    activeFocusOnTab: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { tile.clicked(); event.accepted = true }
    }

    Rectangle { x: Theme.drop; y: Theme.drop; width: tile.width; height: tile.height; color: Theme.shadow }
    Rectangle {
        id: face
        readonly property bool sunk: tap.pressed || tile.hot
        x: sunk ? Theme.drop : 0; y: sunk ? Theme.drop : 0
        width: tile.width; height: tile.height
        color: tile.hot ? Theme.needs : hover.hovered || tile.activeFocus ? Qt.darker(tile.fill, 1.07) : tile.fill
        border.width: Theme.line; border.color: Theme.ink

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 12
            text: tile.glyph
            font.family: Theme.monoFont; font.pixelSize: 28
            color: Theme.ink
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 50
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: tile.label
            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
            color: Theme.ink
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 67
            text: tile.note
            visible: text !== ""
            font.family: Theme.monoFont; font.pixelSize: 10
            color: Theme.ink; opacity: 0.7
        }
        Rectangle {   // the key cap, top left
            x: 5; y: 5; width: 15; height: 15
            color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
            Text { anchors.centerIn: parent; text: tile.key; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
        }
    }
    FocusRing {}
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: tile.clicked() }
}
