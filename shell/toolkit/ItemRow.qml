import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// One thing an agent can use: what kind, its name, a line about it, where it
// counts, and a switch per agent.
Rectangle {
    id: row
    property var item
    readonly property bool chosen: Kit.selected === item.id
    readonly property color tint: Kit.tint(item.kind)

    height: 72; radius: 0
    color: chosen ? Theme.alpha(tint, 0.14) : (hover.hovered ? Theme.faint : Theme.paper)
    border.width: chosen ? 2 : 1
    border.color: chosen ? tint : Theme.ink
    Behavior on color { ColorAnimation { duration: 160 } }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Kit.selected = row.chosen ? "" : row.item.id; event.accepted = true } }
    FocusRing {}
    TapHandler { onTapped: Kit.selected = row.chosen ? "" : row.item.id }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14; anchors.rightMargin: 18
        spacing: 14

        KindTile { kind: row.item.kind; glyph: row.item.id === "hook:all" ? "" : Kit.kind(row.item.kind).icon }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                spacing: 8
                Text {
                    Layout.maximumWidth: 320
                    text: row.item.name
                    elide: Text.ElideRight
                    font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    text: Kit.kind(row.item.kind).one
                    font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                    color: Theme.dark ? row.tint : Qt.darker(row.tint, 1.3)
                }
                Rectangle {   // something it needs is not installed
                    visible: row.item.needs.length > 0
                    implicitWidth: need.implicitWidth + 18; implicitHeight: 20; radius: 0
                    color: Theme.alpha(Theme.needs, 0.18)
                    Text {
                        id: need
                        anchors.centerIn: parent
                        text: "  needs " + row.item.needs.join(", ")
                        font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                        color: Theme.dark ? Theme.needs : Qt.darker(Theme.needs, 1.4)
                    }
                }
                Text {   // one copy, linked into both agents
                    visible: row.item.detail.shared === true
                    text: ""
                    font.family: Theme.iconFont; font.pixelSize: 11
                    color: Theme.muted
                }
            }
            Text {
                Layout.fillWidth: true
                text: row.item.desc
                elide: Text.ElideRight
                font.family: Theme.uiFont; font.pixelSize: 12
                color: Theme.muted
            }
        }

        Rectangle {   // where it counts
            implicitWidth: scope.implicitWidth + 22; implicitHeight: 24; radius: 0
            color: "transparent"
            border.width: 1; border.color: Theme.ink
            Text {
                id: scope
                anchors.centerIn: parent
                text: row.item.scope_label
                font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Medium
                color: Theme.muted
            }
        }
        AgentSwitch { label: "Claude"; side: row.item.claude; onFlipped: on => Kit.toggle(row.item.id, "claude", on) }
        AgentSwitch { label: "Codex"; side: row.item.codex; onFlipped: on => Kit.toggle(row.item.id, "codex", on) }
    }
}
