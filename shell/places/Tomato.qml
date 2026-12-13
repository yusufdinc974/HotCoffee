import QtQuick
import qs.services

// A pixel tomato: one focus round. Empty ones are the rounds still to go.
Item {
    id: tomato
    property bool full: true
    property int size: 16
    implicitWidth: size; implicitHeight: size + 4
    Rectangle {
        y: 4; width: tomato.size; height: tomato.size
        color: tomato.full ? Theme.needs : Theme.paper
        border.width: Theme.line; border.color: Theme.ink
        Rectangle { visible: tomato.full; x: 3; y: 3; width: 3; height: 3; color: Theme.paper; opacity: 0.8 }   // shine
    }
    Rectangle {   // the green top
        x: tomato.size / 2 - width / 2; y: 1; width: tomato.size * 0.55; height: 5
        color: tomato.full ? Theme.done : Theme.paper
        border.width: Theme.line; border.color: Theme.ink
    }
}
