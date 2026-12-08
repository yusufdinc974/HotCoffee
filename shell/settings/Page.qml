import QtQuick
import qs.services

// One page of the settings window: a scrolling column of sections.
Flickable {
    id: page
    property string name
    property string icon
    property string title
    property string blurb
    property var keys: []          // what "Reset this page" removes from the file
    property bool active: false
    default property alias content: column.data

    anchors.fill: parent
    contentHeight: column.implicitHeight + 4
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 160 } }

    Column {
        id: column
        width: page.width
        spacing: 14
    }
}
