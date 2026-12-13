import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// The key sheet: every key, read from hypr/modules/binds.lua by
// `hotcoffee keys`, so it always matches what the keys really do.
// Super + K (or Super + / on US keyboards) opens it; type to find a key.
FloatingWindow {
    id: win
    title: "HotCoffee Keys"
    implicitWidth: 1080; implicitHeight: 700
    minimumSize: Qt.size(640, 420)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property var groups: []
    property string query: ""
    readonly property var shownGroups: {
        const q = query.trim().toLowerCase()
        if (q === "") return groups
        return groups.map(g => ({ group: g.group, inside: g.inside, rows: g.rows.filter(r =>
            (r.keys + " " + r.what + " " + g.group).toLowerCase().includes(q)) })).filter(g => g.rows.length > 0)
    }

    IpcHandler {
        target: "keys"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function find(text: string): void { field.text = text; win.query = text }
    }
    onVisibleChanged: if (visible) { load.running = true; field.text = ""; query = ""; field.forceActiveFocus() }

    Process {
        id: load
        command: [Theme.riceId, "keys", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { win.groups = JSON.parse(text) } catch (e) {} } }
    }

    Window {
        anchors.fill: parent
        framed: false
        title: "Keys"
        titleFill: Theme.fill(2)
        fill: Theme.paper
        padding: 0
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 14
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Rectangle {   // search, screen style
                    Layout.preferredWidth: 300; implicitHeight: 26
                    color: Theme.screen
                    border.width: 1; border.color: Theme.ink
                    Text {
                        visible: field.text === ""
                        anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                        text: "> find a key or an action"
                        font.family: Theme.monoFont; font.pixelSize: 12
                        color: Theme.alpha(Theme.screenText, 0.55)
                    }
                    FocusRing { target: field; x: -3; y: -3; width: parent.width + 6; height: parent.height + 6 }
                    TextInput {
                        id: field
                        activeFocusOnTab: true
                        anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        clip: true
                        font.family: Theme.monoFont; font.pixelSize: 12
                        color: Theme.screenText
                        selectionColor: Theme.accent
                        onTextEdited: win.query = text
                        Keys.onEscapePressed: { if (text !== "") { text = ""; win.query = "" } else win.shown = false }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: "Read from your real key bindings  ·  also in a terminal: " + Theme.riceId + " keys"
                    elide: Text.ElideRight
                    font.family: Theme.uiFont; font.pixelSize: 11
                    color: Theme.muted
                }
            }

            Flickable {
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true
                contentHeight: columns.implicitHeight
                boundsBehavior: Flickable.StopAtBounds

                // three columns, filled top to bottom so groups stay whole
                Row {
                    id: columns
                    width: parent.width
                    spacing: 12
                    readonly property int count: Math.max(1, Math.floor((width + 12) / 340))
                    readonly property real colWidth: (width - 12 * (count - 1)) / count
                    readonly property var split: {   // each group goes to the shortest column so far
                        const cols = [], heights = []
                        for (let i = 0; i < count; i++) { cols.push([]); heights.push(0) }
                        for (const g of win.shownGroups) {
                            const at = heights.indexOf(Math.min(...heights))
                            cols[at].push(g)
                            heights[at] += g.rows.length * 25 + 40
                        }
                        return cols
                    }
                    Repeater {
                        model: columns.split
                        Column {
                            required property var modelData
                            width: columns.colWidth
                            spacing: 12
                            Repeater {
                                model: parent.modelData
                                Box {
                                    id: card
                                    required property var modelData
                                    required property int index
                                    width: parent.width
                                    height: head.height + list.implicitHeight + 14
                                    fill: card.modelData.inside ? Theme.mix(Theme.paper, Theme.fill(4), 0.35) : Theme.paper
                                    Rectangle {
                                        id: head
                                        x: Theme.line; y: Theme.line
                                        width: parent.width - 2 * Theme.line; height: 22
                                        color: card.modelData.inside ? Theme.fill(4) : Theme.fill(card.index + 1)
                                        Text {
                                            x: 8; anchors.verticalCenter: parent.verticalCenter
                                            text: card.modelData.group + (card.modelData.inside ? "  ·  inside the window" : "")
                                            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                            color: Theme.ink
                                        }
                                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink }
                                    }
                                    Column {
                                        id: list
                                        anchors { left: parent.left; right: parent.right; top: head.bottom; margins: 8 }
                                        spacing: 5
                                        Repeater {
                                            model: card.modelData.rows
                                            RowLayout {
                                                id: line
                                                required property var modelData
                                                width: list.width
                                                spacing: 8
                                                Row {   // each key as a little key cap
                                                    Layout.preferredWidth: Math.min(implicitWidth, list.width * 0.55)
                                                    spacing: 3
                                                    Repeater {
                                                        model: line.modelData.keys.split(" + ")
                                                        Item {
                                                            required property string modelData
                                                            required property int index
                                                            width: cap.width + (index > 0 ? 0 : 0); height: 20
                                                            Rectangle { x: 2; y: 2; width: cap.width; height: 18; color: Theme.ink }
                                                            Rectangle {
                                                                id: cap
                                                                width: Math.max(20, capText.implicitWidth + 10); height: 18
                                                                color: Theme.paper
                                                                border.width: 1; border.color: Theme.ink
                                                                Text {
                                                                    id: capText
                                                                    anchors.centerIn: parent
                                                                    text: parent.parent.modelData
                                                                    font.family: Theme.monoFont; font.pixelSize: 11
                                                                    color: Theme.ink
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                                Text {
                                                    Layout.fillWidth: true
                                                    text: line.modelData.what
                                                    wrapMode: Text.Wrap
                                                    font.family: Theme.uiFont; font.pixelSize: 12
                                                    color: Theme.ink
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: win.groups.length > 0 && win.shownGroups.length === 0
                    text: "No key for “" + win.query + "”"
                    font.family: Theme.uiFont; font.pixelSize: 14
                    color: Theme.muted
                }
            }
        }
    }
}
