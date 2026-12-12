import QtQuick
import qs.services
import qs.retro

// A small number with minus and plus buttons.
Rectangle {
    id: stepper
    property int from: 0
    property int to: 10
    property int value: 0
    property var label: v => String(v)     // how the number is shown, e.g. as a time
    property bool wrap: false              // past the end comes back round (hours of a day)
    signal moved(int value)
    function step(by) {
        let v = value + by
        if (wrap) v = v > to ? from : v < from ? to : v
        if (v >= from && v <= to && v !== value) moved(v)
    }

    implicitHeight: 34; implicitWidth: 116
    color: Theme.paper
    border.width: Theme.line; border.color: Theme.ink

    activeFocusOnTab: true
    Keys.onPressed: event => {
        const k = event.key
        // Up / Down belong to the page (next row); Left at the lowest goes back to the list
        if ((k === Qt.Key_Left || k === Qt.Key_Minus) && (wrap || value > from)) step(-1)
        else if ((k === Qt.Key_Right || k === Qt.Key_Plus || k === Qt.Key_Equal) && (wrap || value < to)) step(1)
        else return
        event.accepted = true
    }
    FocusRing {}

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

    Knob { x: 4; sign: "−"; can: stepper.wrap || stepper.value > stepper.from; onPressed: stepper.step(-1) }
    Text {
        anchors.centerIn: parent
        text: stepper.label(stepper.value)
        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
        color: Theme.text
    }
    Knob { x: parent.width - width - 4; sign: "+"; can: stepper.wrap || stepper.value < stepper.to; onPressed: stepper.step(1) }
}
