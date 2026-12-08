import QtQuick
import qs.services

// A round icon button (play, next wallpaper, refresh).
Rectangle {
    id: button
    property string glyph
    property bool primary: false
    property int size: 36
    signal pressed()

    width: size; height: size; radius: size / 2
    color: primary ? Theme.accent : (hover.hovered ? Theme.faint : "transparent")
    border.width: primary ? 0 : 1
    border.color: Theme.outline
    scale: tap.pressed ? 0.92 : 1
    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
    Text {
        anchors.centerIn: parent
        text: button.glyph
        font.family: Theme.iconFont; font.pixelSize: Math.round(button.size * 0.4)
        color: button.primary ? Theme.bg : Theme.text
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: button.pressed() }
}
