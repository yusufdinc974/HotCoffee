import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// A named bundle: which servers, skills and instructions it brings.
Rectangle {
    id: card
    property var preset
    readonly property bool open: Kit.presetOpen === preset.id
    readonly property var glyphs: ({ game: "", web: "", pen: "", kit: "" })
    readonly property color tint: preset.icon === "game" ? Theme.needs : preset.icon === "web" ? Theme.accent
                                : preset.icon === "pen" ? Theme.done : Theme.working

    radius: 0
    color: open ? Theme.alpha(tint, 0.12) : Theme.paper
    border.width: open || hover.hovered ? 2 : 1
    border.color: open || hover.hovered ? tint : Theme.ink
    scale: hover.hovered ? 1.012 : 1
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Kit.presetOpen = card.open ? "" : card.preset.id; event.accepted = true } }
    FocusRing {}
    TapHandler { onTapped: Kit.presetOpen = card.open ? "" : card.preset.id }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            KindTile { glyph: card.glyphs[card.preset.icon] ?? card.glyphs.kit; tint: card.tint; size: 58 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    Layout.fillWidth: true
                    text: card.preset.name
                    elide: Text.ElideRight
                    font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Row {
                    spacing: 6
                    Tag { text: card.preset.source }
                    Tag { visible: card.preset.fits; text: "  fits this project"; tint: Theme.done; filled: true }
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: card.preset.description
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.family: Theme.uiFont; font.pixelSize: 13
            color: Theme.muted
        }

        // What is inside, at a glance
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: card.preset.mcp
                Tag { required property var modelData; text: Kit.kind("mcp").icon + "   " + modelData.name; tint: Kit.tint("mcp"); filled: true }
            }
            Repeater {
                model: card.preset.skills
                Tag { required property var modelData; text: Kit.kind("skill").icon + "   " + modelData.name; tint: Kit.tint("skill"); filled: true }
            }
            Tag {
                visible: card.preset.instructions !== null
                text: Kit.kind("doc").icon + "   " + (card.preset.instructions ? card.preset.instructions.title : "")
                tint: Kit.tint("doc"); filled: true
            }
        }
        Tag {
            visible: card.preset.needs.length > 0
            text: "  needs " + card.preset.needs.map(n => n.label).join(", ") + " (not installed)"
            tint: Theme.needs; filled: true
        }
        Item { Layout.fillHeight: true }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            KitButton { text: card.open ? "Close preview" : "Preview"; onPressed: Kit.presetOpen = card.open ? "" : card.preset.id }
            Item { Layout.fillWidth: true }
            KitButton {
                text: "Apply"; primary: true; tint: card.tint
                enabled: Kit.project !== ""
                onPressed: Kit.applyPreset(card.preset.id)
            }
        }
    }

    component Tag: Rectangle {
        property alias text: label.text
        property color tint: Theme.muted
        property bool filled: false
        implicitWidth: label.implicitWidth + 18; implicitHeight: 22; radius: 0
        color: filled ? Theme.alpha(tint, 0.18) : "transparent"
        border.width: filled ? 0 : 1; border.color: Theme.ink
        Text {
            id: label
            anchors.centerIn: parent
            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
            color: parent.filled ? Theme.text : Theme.muted
        }
    }
}
