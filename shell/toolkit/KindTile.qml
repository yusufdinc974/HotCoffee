import QtQuick
import qs.services

// The little coloured tile that says what kind of thing a row is.
Rectangle {
    id: tile
    property string kind: "mcp"
    property string glyph: Kit.kind(kind).icon
    property color tint: Kit.tint(kind)
    property int size: 44

    width: size; height: size
    radius: 0
    color: Theme.alpha(tint, Theme.dark ? 0.22 : 0.18)
    border.width: 2; border.color: tint

    Text {
        anchors.centerIn: parent
        text: tile.glyph
        font.family: Theme.iconFont; font.pixelSize: Math.round(tile.size * 0.42)
        color: Theme.dark ? tile.tint : Qt.darker(tile.tint, 1.25)
    }
}
