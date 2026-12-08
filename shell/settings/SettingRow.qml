import QtQuick
import qs.services

// One setting: its name and a line in plain words on the left, the control on the right.
Item {
    id: row
    property string title
    property string hint
    property bool line: true       // a hairline under the row; switch off on the last one
    default property alias control: slot.data

    width: parent ? parent.width : 0
    implicitHeight: Math.max(60, texts.implicitHeight + 22, slot.height + 26)
    opacity: enabled ? 1 : 0.6

    Column {
        id: texts
        x: 20
        y: Math.max(11, (60 - implicitHeight) / 2)
        width: row.width - 60 - slot.width
        spacing: 2
        Text {
            width: parent.width
            text: row.title
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
            color: Theme.text
            elide: Text.ElideRight
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: row.hint
            font.family: Theme.uiFont; font.pixelSize: 12
            color: Theme.muted
            wrapMode: Text.WordWrap
        }
    }
    Row {
        id: slot
        anchors.right: parent.right
        anchors.rightMargin: 20
        y: (60 - Math.min(height, 34)) / 2     // stays put when a list opens downwards
        spacing: 10
    }
    Rectangle {
        visible: row.line
        x: 20; width: row.width - 40; height: 1
        anchors.bottom: parent.bottom
        color: Theme.outline
    }
}
