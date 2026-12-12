import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// One agent in a list: lamp, "Claude · project", what it is doing, how long.
Rectangle {
    id: row
    required property var session
    property bool selected: false
    signal pressed()

    implicitHeight: 40
    color: selected || hover.hovered ? Theme.fill(4) : "transparent"
    border.width: selected || hover.hovered ? Theme.line : 0
    border.color: Theme.ink

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10; anchors.rightMargin: 10
        spacing: 10

        Rectangle {   // the agent's own colour, with its state inside
            implicitWidth: 14; implicitHeight: 14
            color: Agents.identity(row.session); border.width: Theme.line; border.color: Theme.ink
            Lamp { anchors.centerIn: parent; state_: row.session.state; size: 6 }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                text: Agents.label(row.session.agent) + "  ·  " + (row.session.project || "no project")
                elide: Text.ElideRight
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                color: Theme.ink
            }
            Text {
                Layout.fillWidth: true
                readonly property bool plain: ["error", "lost", "done", "idle"].includes(row.session.state) || !row.session.tool
                text: row.session.state === "lost" ? "Stopped unexpectedly"
                    : plain ? (row.session.detail || Agents.stateText(row.session.state))
                    : row.session.tool + "  " + row.session.detail
                elide: Text.ElideRight
                font.family: plain ? Theme.uiFont : Theme.monoFont; font.pixelSize: 11
                color: Theme.ink; opacity: 0.7
            }
        }

        Text {
            text: Agents.contextWord(row.session) + Agents.elapsed(row.session.since)
            font.family: Theme.monoFont; font.pixelSize: 11
            color: Theme.ink
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { row.pressed(); event.accepted = true } }
    FocusRing {}
    TapHandler { onTapped: row.pressed() }
}
