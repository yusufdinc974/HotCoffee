import QtQuick
import QtQuick.Layouts
import qs.services

// Usage: a panel over the Agents deck. (Placeholder until it is built.)
Rectangle {
    id: root
    signal closed()
    color: "transparent"
    TapHandler {}

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 34
        spacing: 16
        RowLayout {
            Layout.fillWidth: true
            Text {
                text: "Usage"
                font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                color: Theme.text
            }
            Item { Layout.fillWidth: true }
            PillButton { text: "Back"; onPressed: root.closed() }
        }
        Text {
            Layout.fillWidth: true; Layout.fillHeight: true
            text: "Tokens and time per session and per day will be shown here."
            wrapMode: Text.Wrap
            font.family: Theme.uiFont; font.pixelSize: 15
            color: Theme.muted
        }
    }
}
