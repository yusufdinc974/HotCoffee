import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// A retro panel for the lock screen: a title bar with ruled stripes, a small
// tag on the right, then the content. It looks like a Window but takes no keys:
// on the lock every key belongs to the password field.
Box {
    id: panel
    property string title
    property string tag
    property color titleFill: Theme.titleFill
    property int padding: 18
    default property alias content: body.data
    readonly property int titleHeight: 26

    Rectangle {
        id: bar
        x: panel.outline; y: panel.outline
        width: panel.width - panel.outline * 2; height: panel.titleHeight
        color: panel.titleFill
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.bottomMargin: Theme.line
            spacing: 8
            Rectangle { implicitWidth: 11; implicitHeight: 11; color: Theme.paper; border.width: Theme.line; border.color: Theme.ink }
            Stripes { Layout.fillWidth: true }
            Text {
                text: panel.title
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                color: Theme.ink
            }
            Stripes { Layout.fillWidth: true }
            Text {
                visible: panel.tag !== ""
                text: panel.tag
                font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Medium
                color: Theme.ink
            }
        }
    }
    Item {
        id: body
        x: panel.padding; y: bar.y + bar.height + panel.padding
        width: panel.width - panel.padding * 2
        height: panel.height - y - panel.padding
    }
}
