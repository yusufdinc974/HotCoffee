import QtQuick
import qs.services
import qs.retro

// One line of free text. Enter (or clicking elsewhere) saves it.
Rectangle {
    id: field
    property string value
    property string placeholder
    property bool secret: false       // a password: shown as dots, sent on Enter, then emptied
    signal edited(string value)

    implicitWidth: 220; implicitHeight: 34
    color: Theme.paper
    border.width: Theme.line
    border.color: Theme.ink

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 16; anchors.rightMargin: 16
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
        color: Theme.text
        selectionColor: Theme.ink; selectedTextColor: Theme.paper
        selectByMouse: true
        activeFocusOnTab: true
        echoMode: field.secret ? TextInput.Password : TextInput.Normal
        // Follows the file, except while you are typing.
        Binding on text { value: field.value; when: !input.activeFocus && !field.secret }
        onEditingFinished: if (!field.secret && text.trim() !== field.value) field.edited(text.trim())
        onAccepted: {
            if (field.secret) { if (text !== "") field.edited(text); text = ""; return }
            focus = false
        }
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
    FocusRing { target: input; x: -gap; y: -gap; width: field.width + gap * 2; height: field.height + gap * 2 }
}
