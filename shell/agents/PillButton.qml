import QtQuick
import qs.services

Rectangle {
    id: button
    property string text
    property bool primary: false
    property color tint: Theme.accent
    signal pressed()

    implicitHeight: 28
    implicitWidth: label.implicitWidth + 28
    radius: 14
    color: primary ? tint : (hover.hovered ? Theme.faint : "transparent")
    border.width: primary ? 0 : 1
    border.color: Theme.outline

    Text {
        id: label
        anchors.centerIn: parent
        text: button.text
        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
        color: button.primary ? Theme.bg : Theme.text
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: button.pressed() }
}
