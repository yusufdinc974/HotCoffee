import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// One party member: its monitor, its name and project, what it is doing,
// and its threads or helpers as small monitors underneath.
Box {
    id: card
    required property var node
    readonly property var s: node.s
    readonly property var now: Agents.nowOf(s)
    signal opened(string key)
    implicitHeight: inner.implicitHeight + 24

    HoverHandler { cursorShape: card.s.virtual ? Qt.ArrowCursor : Qt.PointingHandCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { if (!card.s.virtual) card.opened(card.s.key); event.accepted = true } }
    FocusRing {}
    TapHandler { enabled: !card.s.virtual; onTapped: card.opened(card.s.key) }

    ColumnLayout {
        id: inner
        x: 12; y: 12
        width: card.width - 24
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Monitor { Layout.alignment: Qt.AlignTop; tint: Agents.identity(card.s); state_: card.s.state }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: Agents.nameOf(card.s)
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.ink
                }
                Text {
                    Layout.fillWidth: true; elide: Text.ElideRight
                    text: (card.s.project || "no project") + (card.s.host ? " @ " + card.s.host : "")
                    font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.ink; opacity: 0.75
                }
                Row {
                    Layout.topMargin: 3
                    spacing: 5
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; color: Agents.colorOf(card.s.state); border.width: Theme.line; border.color: Theme.ink }
                    Text { text: Agents.statusLine(card.s); font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink }
                }
            }
        }
        // what it is doing right now
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: nowCol.implicitHeight + 10
            color: Theme.screen; border.width: Theme.line; border.color: Theme.ink
            Column {
                id: nowCol
                x: 7; y: 5; width: parent.width - 14
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: "> " + card.now.title
                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.screenText
                }
                Text {
                    visible: text !== ""
                    width: parent.width; elide: Text.ElideRight
                    text: card.now.sub ?? ""
                    font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.screenText; opacity: 0.7
                }
            }
        }
        // threads and helpers
        ColumnLayout {
            visible: card.node.kids.length > 0
            Layout.fillWidth: true
            spacing: 4
            Text { text: Agents.kidsWord(card.node); font.family: Theme.uiFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.7 }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: card.node.kids
                    Monitor {
                        required property var modelData
                        required property int index
                        size: 0.45
                        tint: modelData.tint ?? Agents.identity(modelData)
                        state_: modelData.state
                        label: modelData.helper ? modelData.typeName : "thread " + (index + 1)
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        activeFocusOnTab: true
                        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { card.opened(modelData.helper ? modelData.parentKey : modelData.key); event.accepted = true } }
                        FocusRing {}
                        TapHandler { onTapped: card.opened(modelData.helper ? modelData.parentKey : modelData.key) }
                    }
                }
            }
        }
    }
}
