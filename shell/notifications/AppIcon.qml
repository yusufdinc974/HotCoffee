import QtQuick
import qs.services

// The picture on a notification: what the app sent, else its icon, else a bell.
Item {
    id: root
    property var entry
    property int size: 40
    readonly property string source: entry ? (entry.image || entry.icon) : ""
    readonly property color tint: !entry ? Theme.accent
        : entry.critical ? Theme.needs : entry.urgency === 0 ? Theme.muted : Theme.accent
    implicitWidth: size; implicitHeight: size

    // The bell stays until a picture has really loaded.
    Rectangle {
        anchors.fill: parent
        border.width: Theme.line; border.color: Theme.ink
        color: root.tint
        visible: pic.status !== Image.Ready
        Text {
            anchors.centerIn: parent
            text: ""
            font.family: Theme.iconFont; font.pixelSize: root.size * 0.45
            color: Theme.dark ? Theme.bg : Theme.surface
        }
    }
    Image {
        id: pic
        anchors.fill: parent
        source: root.source
        sourceSize: Qt.size(root.size, root.size)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        visible: status === Image.Ready
    }
}
