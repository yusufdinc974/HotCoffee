import QtQuick
import qs.services

// A few lines of exact text (a command, the start of a file) in a soft box.
Rectangle {
    id: box
    property string text: ""
    property int maxLines: 12

    implicitHeight: body.implicitHeight + 24
    radius: 0
    color: Theme.paper
    border.width: 1; border.color: Theme.ink

    Text {
        id: body
        x: 14; y: 12
        width: parent.width - 28
        text: box.text
        wrapMode: Text.Wrap
        maximumLineCount: box.maxLines
        elide: Text.ElideRight
        textFormat: Text.PlainText
        font.family: Theme.monoFont; font.pixelSize: 12
        lineHeight: 1.25
        color: Theme.text
    }
}
