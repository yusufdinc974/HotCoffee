import QtQuick
import QtQuick.Layouts
import qs.services

// One agent in a list: lamp, "Claude · project", what it is doing, how long.
Rectangle {
    id: row
    required property var session
    property bool selected: false
    signal pressed()

    implicitHeight: 44
    radius: 12
    color: selected ? Theme.faint : (hover.hovered ? Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.05) : "transparent")

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10; anchors.rightMargin: 10
        spacing: 10

        Lamp { state_: row.session.state; size: 9 }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Text {
                Layout.fillWidth: true
                text: Agents.label(row.session.agent) + "  ·  " + (row.session.project || "no project")
                elide: Text.ElideRight
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                readonly property bool plain: ["error", "lost", "done", "idle"].includes(row.session.state) || !row.session.tool
                text: row.session.state === "lost" ? "Stopped unexpectedly"
                    : plain ? (row.session.detail || Agents.stateText(row.session.state))
                    : row.session.tool + "  " + row.session.detail
                elide: Text.ElideRight
                font.family: plain ? Theme.uiFont : Theme.monoFont; font.pixelSize: 11
                color: Theme.muted
            }
        }

        Text {
            text: Agents.elapsed(row.session.since)
            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Medium
            color: Agents.colorOf(row.session.state)
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: row.pressed() }
}
