import QtQuick
import qs.services

// "3 threads ›": opens or folds the little ones of a main agent.
Rectangle {
    id: tag
    required property var node
    readonly property bool open: Agents.isOpen(node.s.key)
    width: label.implicitWidth + 20; height: 24; radius: 12
    color: hover.hovered ? Theme.alpha(Theme.accent, 0.3) : Theme.alpha(Theme.surface, 0.94)
    border.width: 1; border.color: Theme.outline
    Text {
        id: label
        anchors.centerIn: parent
        text: tag.open ? "‹  fold " + Agents.kidsWord(tag.node) : Agents.kidsWord(tag.node) + "  ›"
        font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
        color: Theme.text
    }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: Agents.toggle(tag.node.s.key) }
}
