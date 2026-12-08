import QtQuick
import QtQuick.Layouts
import qs.services

// Today: every request that finished, newest first, with how long it took.
Rectangle {
    id: root
    signal closed()
    radius: 30
    color: Theme.alpha(Theme.surface, 0.98)
    border.width: 1; border.color: Theme.outline
    TapHandler {}
    Component.onCompleted: Agents.loadHistory()

    readonly property int total: Agents.history.reduce((n, h) => n + h.took, 0)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 34
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Text {
                text: "Today"
                font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                visible: Agents.history.length > 0
                text: Agents.history.length + (Agents.history.length === 1 ? " request finished" : " requests finished") + "  ·  " + Agents.took(root.total) + " of agent work"
                font.family: Theme.uiFont; font.pixelSize: 14
                color: Theme.muted
            }
            Item { Layout.fillWidth: true }
            PillButton { text: "Back"; onPressed: root.closed() }
        }

        Text {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: Agents.history.length === 0
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: "Nothing finished yet today."
            font.family: Theme.uiFont; font.pixelSize: 16
            color: Theme.muted
        }

        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: Agents.history.length > 0
            clip: true
            spacing: 8
            model: Agents.history
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool failed: modelData.outcome === "error"
                width: ListView.view.width
                height: 64; radius: 18
                color: Theme.alpha(Theme.text, 0.05)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 18
                    spacing: 14
                    Text {
                        text: Qt.formatDateTime(new Date(row.modelData.t * 1000), "HH:mm")
                        font.family: Theme.monoFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                    Rectangle {
                        width: 34; height: 34; radius: 12
                        color: row.failed ? Theme.needs : Theme.done
                        Text {
                            anchors.centerIn: parent
                            text: row.failed ? Agents.icons.error : Agents.icons.done
                            font.family: Theme.iconFont; font.pixelSize: 15
                            color: Theme.bg
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.prompt || "(no request text)"
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            Layout.fillWidth: true
                            text: Agents.label(row.modelData.agent) + (row.modelData.origin === "thread" ? " thread" : "") + " · " + (row.modelData.project || "no project")
                                + (row.modelData.result ? "  ·  " + row.modelData.result : "")
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.muted
                        }
                    }
                    Text {
                        text: Agents.took(row.modelData.took) + "  ·  " + row.modelData.steps + (row.modelData.steps === 1 ? " step" : " steps")
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: row.failed ? Theme.needs : Theme.text
                    }
                }
            }
        }
    }
}
