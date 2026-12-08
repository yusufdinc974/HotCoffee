import QtQuick
import qs.services

// One line of free text. Enter (or clicking elsewhere) saves it.
Rectangle {
    id: field
    property string value
    property string placeholder
    signal edited(string value)

    implicitWidth: 220; implicitHeight: 34; radius: 17
    color: Theme.alpha(Theme.text, 0.06)
    border.width: input.activeFocus ? 2 : 1
    border.color: input.activeFocus ? Theme.accent : Theme.outline

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 16; anchors.rightMargin: 16
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
        color: Theme.text
        selectionColor: Theme.accent; selectedTextColor: Theme.bg
        selectByMouse: true
        // Follows the file, except while you are typing.
        Binding on text { value: field.value; when: !input.activeFocus }
        onEditingFinished: if (text.trim() !== field.value) field.edited(text.trim())
        onAccepted: focus = false
    }
    Text {
        anchors.fill: input
        verticalAlignment: Text.AlignVCenter
        visible: input.text === "" && !input.activeFocus
        text: field.placeholder
        font.family: Theme.uiFont; font.pixelSize: 13
        color: Theme.muted
    }
    HoverHandler { cursorShape: Qt.IBeamCursor }
}
