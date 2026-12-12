import QtQuick
import qs.services

// A small number with minus and plus buttons.
Rectangle {
    id: stepper
    property int from: 0
    property int to: 10
    property int value: 0
    signal moved(int value)

    implicitHeight: 34; implicitWidth: 116
    color: Theme.paper
    border.width: Theme.line; border.color: Theme.ink

    component Knob: Rectangle {
        id: knob
        property string sign
        property bool can: true
        signal pressed()
        width: 26; height: 26
        anchors.verticalCenter: parent.verticalCenter
        color: !can ? "transparent" : (hover.hovered ? Theme.fill(2) : Theme.fill(4))
        opacity: can ? 1 : 0.35
        Behavior on color { ColorAnimation { duration: 120 } }
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: knob.sign
            font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
            color: Theme.ink
        }
        HoverHandler { id: hover; cursorShape: knob.can ? Qt.PointingHandCursor : Qt.ArrowCursor }
        TapHandler { enabled: knob.can; onTapped: knob.pressed() }
    }

    Knob { x: 4; sign: "−"; can: stepper.value > stepper.from; onPressed: stepper.moved(stepper.value - 1) }
    Text {
        anchors.centerIn: parent
        text: stepper.value
        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
        color: Theme.text
    }
    Knob { x: parent.width - width - 4; sign: "+"; can: stepper.value < stepper.to; onPressed: stepper.moved(stepper.value + 1) }
}
