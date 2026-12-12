import QtQuick
import qs.services
import qs.retro

// One line in the Network window: a glyph, a name, a note on the right.
// Enter (or a click) does its main thing; Delete does its second thing (forget).
Rectangle {
    id: line
    property string glyph
    property string title
    property string note
    property bool picked: false
    signal chosen()
    signal removed()
    width: parent ? parent.width : 0; height: 34
    activeFocusOnTab: true
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) line.chosen()
        else if (k === Qt.Key_Delete || k === Qt.Key_Backspace) line.removed()
        else return
        event.accepted = true
    }
    FocusRing { gap: -1 }
    color: picked ? Theme.ink : hover.hovered ? Theme.alpha(Theme.ink, 0.08) : "transparent"
    Text {
        x: 10; anchors.verticalCenter: parent.verticalCenter
        text: line.glyph
        font.family: Theme.iconFont; font.pixelSize: 14
        color: line.picked ? Theme.paper : Theme.ink
    }
    Text {
        x: 38; width: parent.width - x - noteText.implicitWidth - 22; anchors.verticalCenter: parent.verticalCenter
        text: line.title
        elide: Text.ElideRight
        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: line.picked ? Font.DemiBold : Font.Normal
        color: line.picked ? Theme.paper : Theme.ink
    }
    Text {
        id: noteText
        anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
        text: line.note
        font.family: Theme.uiFont; font.pixelSize: 11
        color: line.picked ? Theme.paper : Theme.muted
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: { line.forceActiveFocus(); line.chosen() } }
}
