import QtQuick
import QtQuick.Layouts
import qs.services

// Toolkit: a panel over the Agents deck. (Placeholder until it is built.)
Rectangle {
    id: root
    signal closed()
    radius: 30
    color: Theme.alpha(Theme.surface, 0.98)
    border.width: 1; border.color: Theme.outline
    TapHandler {}

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 34
        spacing: 16
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Toolkit"
                font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
                color: Theme.text
            }
            Item { Layout.fillWidth: true }
            PillButton { text: "Back"; onPressed: root.closed() }
        }
        Text {
            Layout.fillWidth: true; Layout.fillHeight: true
            text: "Skills, MCP servers, plugins and hooks of your agents will be managed here."
            wrapMode: Text.Wrap
            font.family: Theme.uiFont; font.pixelSize: 15
            color: Theme.muted
        }
    }
}
