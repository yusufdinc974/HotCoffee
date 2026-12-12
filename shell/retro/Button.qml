import QtQuick
import qs.services

// A retro push button: a box with a small hard shadow that sinks when pressed.
// `key` is drawn as a little key cap before the word ("A  Allow").
Item {
    id: btn
    property string text
    property string key: ""
    property color fill: Theme.paper
    signal clicked()
    implicitWidth: row.implicitWidth + 20
    implicitHeight: 26
    readonly property bool down: tap.pressed

    Rectangle { x: 2; y: 2; width: btn.width; height: btn.height; color: Theme.shadow }
    Rectangle {
        x: btn.down ? 2 : 0; y: btn.down ? 2 : 0
        width: btn.width; height: btn.height
        color: hover.hovered ? Qt.darker(btn.fill, 1.06) : btn.fill
        border.width: Theme.line; border.color: Theme.ink
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                visible: btn.key !== ""
                anchors.verticalCenter: parent.verticalCenter
                width: 15; height: 15
                color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                Text { anchors.centerIn: parent; text: btn.key; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: btn.text
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.ink
            }
        }
    }
    activeFocusOnTab: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { btn.clicked(); event.accepted = true }
    }
    FocusRing {}
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: btn.clicked() }
}
