import QtQuick
import qs.services

// A pill button with an optional little icon.
Rectangle {
    id: button
    property string text
    property string icon: ""
    property bool primary: false
    property color tint: Theme.accent
    signal pressed()

    implicitHeight: 34
    implicitWidth: row.implicitWidth + 32
    radius: 0
    opacity: enabled ? 1 : 0.45
    color: primary ? tint : (hover.hovered && enabled ? Theme.faint : "transparent")
    border.width: primary ? 0 : 1
    border.color: Theme.ink
    Behavior on color { ColorAnimation { duration: 160 } }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Text {
            visible: button.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: button.icon
            font.family: Theme.iconFont; font.pixelSize: 13
            color: button.primary ? Theme.bg : button.tint
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: button.text
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
            color: button.primary ? Theme.bg : Theme.text
        }
    }
    HoverHandler { id: hover; cursorShape: button.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { enabled: button.enabled; onTapped: button.pressed() }
}
