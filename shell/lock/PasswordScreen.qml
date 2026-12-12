import QtQuick
import qs.services

// The password field as you see it: a dark screen with a square for each
// letter and a blinking block after them. The real field is hidden elsewhere.
Rectangle {
    id: screen
    property int typed: 0
    property bool bad: false
    property bool checking: false
    implicitHeight: 46
    color: Theme.screen
    border.width: bad ? 2 : Theme.line
    border.color: bad ? Theme.needs : Theme.ink
    Text {
        anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
        text: ""
        color: screen.bad ? Theme.needs : Theme.screenText
        font.family: Theme.iconFont; font.pixelSize: 16
    }
    Text {
        anchors.centerIn: parent
        visible: screen.typed === 0
        text: screen.checking ? "checking…" : "type your password"
        color: Theme.screenText; opacity: 0.6
        font.family: Theme.monoFont; font.pixelSize: 14
    }
    Row {
        anchors.centerIn: parent
        spacing: 8
        opacity: screen.checking ? 0.45 : 1
        Repeater {
            model: Math.min(screen.typed, 16)
            Rectangle {
                width: 10; height: 10
                color: Theme.screenText
                NumberAnimation on scale { from: 0; to: 1; duration: 140; easing.type: Easing.OutBack }
            }
        }
    }
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: parent.width / 2 + (Math.min(screen.typed, 16) * 18 - 8) / 2 + 6
        visible: screen.typed > 0 && !screen.checking
        width: 3; height: 18
        color: Theme.screenText
        SequentialAnimation on opacity {
            loops: Animation.Infinite
            NumberAnimation { to: 0; duration: 500 }
            NumberAnimation { to: 1; duration: 500 }
        }
    }
}
