import QtQuick
import qs.services
import qs.settings.controls

// A theme you can pick: a tiny desktop drawn in the theme's own colours.
// These colours come from the theme's file, not from the theme in use.
Rectangle {
    id: card
    property var theme: ({})
    property bool current: false
    signal picked()

    height: 184
    radius: 18
    color: Theme.mix(Theme.surface, Theme.bg, 0.45)
    border.width: current ? 3 : 1
    border.color: current ? Theme.accent : Theme.outline
    scale: hover.hovered && !current ? 1.02 : 1
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
    Behavior on border.color { ColorAnimation { duration: 160 } }

    Rectangle {
        id: scene
        x: 11; y: 11
        width: parent.width - 22; height: 100
        radius: 10
        color: card.theme.bg
        border.width: 1; border.color: Theme.outline

        // The corner chips and the island, with the three agent lights
        Rectangle { x: 8; y: 8; width: 30; height: 9; radius: 4.5; color: card.theme.surface }
        Rectangle { x: parent.width - 38; y: 8; width: 30; height: 9; radius: 4.5; color: card.theme.surface }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 8; width: 44; height: 9; radius: 4.5
            color: card.theme.surface
            Row {
                anchors.centerIn: parent
                spacing: 4
                Repeater {
                    model: [card.theme.working, card.theme.needs, card.theme.done]
                    Rectangle { required property var modelData; width: 5; height: 5; radius: 2.5; color: modelData }
                }
            }
        }
        // Two windows: the focused one wears the accent
        Rectangle {
            x: 8; y: 24; width: (parent.width - 22) * 0.58; height: 68; radius: 6
            color: card.theme.surface
            border.width: 2; border.color: card.theme.accent
            Column {
                x: 8; y: 9; spacing: 5
                Rectangle { width: 46; height: 4; radius: 2; color: card.theme.text }
                Rectangle { width: 64; height: 4; radius: 2; color: card.theme.muted }
                Rectangle { width: 34; height: 4; radius: 2; color: card.theme.muted }
                Rectangle { width: 52; height: 4; radius: 2; color: card.theme.done }
            }
        }
        Rectangle {
            x: 8 + (parent.width - 22) * 0.58 + 6; y: 24
            width: (parent.width - 22) * 0.42; height: 68; radius: 6
            color: card.theme.surface
            Column {
                x: 8; y: 9; spacing: 5
                Rectangle { width: 30; height: 4; radius: 2; color: card.theme.muted }
                Rectangle { width: 40; height: 4; radius: 2; color: card.theme.needs }
            }
        }
    }

    Text {
        x: 14; y: 121
        width: parent.width - 28 - tag.width - 8
        elide: Text.ElideRight
        text: card.theme.name ?? ""
        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
        color: Theme.text
    }
    Rectangle {
        id: tag
        anchors.right: parent.right; anchors.rightMargin: 14
        y: 120; height: 20; width: tagText.implicitWidth + 16; radius: 10
        color: card.current ? Theme.accent : Theme.faint
        Text {
            id: tagText
            anchors.centerIn: parent
            text: card.current ? "in use" : (card.theme.mode ?? "dark")
            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
            color: card.current ? Theme.bg : Theme.muted
        }
    }
    Swatches {
        x: 14; y: 150
        rim: Theme.mix(card.color, Theme.text, 0.3)   // so a dot the colour of the card still shows
        colors: [card.theme.bg, card.theme.surface, card.theme.accent, card.theme.working, card.theme.needs, card.theme.done]
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: card.picked() }
}
