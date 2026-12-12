import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// Read: the books, papers and comics in your reading folders, newest first,
// as a shelf of spines. A click opens one in its reader (Sioyek or Zathura
// for PDFs, Foliate for EPUBs; `read.app` overrides). Super + R.
FloatingWindow {
    id: win
    title: "HotCoffee Read"
    implicitWidth: 760; implicitHeight: 560
    minimumSize: Qt.size(520, 380)
    color: Theme.paper
    visible: shown

    property bool shown: false
    property var shelf: []
    property bool loaded: false
    property string kind: "all"
    readonly property var kinds: {
        const seen = []
        for (const b of shelf) if (!seen.includes(b.kind)) seen.push(b.kind)
        return seen
    }
    readonly property var shown_: kind === "all" ? shelf : shelf.filter(b => b.kind === kind)

    IpcHandler {
        target: "read"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function count(): int   { return win.shelf.length }
    }
    onVisibleChanged: if (visible) { scan.running = true; body.forceActiveFocus() }

    Process {
        id: scan
        command: [Theme.riceId, "read", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { win.shelf = JSON.parse(text) } catch (e) {} win.loaded = true }
        }
    }

    function ago(t) {
        const s = Math.max(0, Date.now() / 1000 - t)
        if (s < 3600) return "just now"
        if (s < 86400) return "today"
        if (s < 86400 * 2) return "yesterday"
        if (s < 86400 * 30) return Math.round(s / 86400) + " days ago"
        return Qt.formatDate(new Date(t * 1000), "d MMM yyyy")
    }

    Window {
        anchors.fill: parent
        framed: false
        title: "Read"
        fill: Theme.paper
        padding: 0
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: win.shown = false

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    visible: win.shelf.length > 0
                    Repeater {
                        model: ["all"].concat(win.kinds)
                        Rectangle {
                            required property string modelData
                            readonly property bool on: win.kind === modelData
                            implicitHeight: 24; implicitWidth: kt.implicitWidth + 18
                            color: on ? Theme.ink : Theme.paper
                            border.width: 1; border.color: Theme.ink
                            Text {
                                id: kt
                                anchors.centerIn: parent
                                text: parent.modelData === "all" ? "All  " + win.shelf.length : parent.modelData
                                font.family: Theme.uiFont; font.pixelSize: 12
                                color: parent.on ? Theme.paper : Theme.ink
                            }
                            activeFocusOnTab: true
                            Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { win.kind = modelData; event.accepted = true } }
                            FocusRing {}
                            TapHandler { onTapped: win.kind = parent.modelData }
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Button { text: "Look again"; onClicked: scan.running = true }
                }

                ListView {
                    id: list
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.shown_
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        width: list.width; height: 46
                        Rectangle {   // a book spine
                            id: spine
                            width: 14; height: parent.height
                            color: Theme.fill(row.index)
                            border.width: 1; border.color: Theme.ink
                            Rectangle { y: 8; width: parent.width; height: 2; color: Theme.ink }
                            Rectangle { y: parent.height - 10; width: parent.width; height: 2; color: Theme.ink }
                        }
                        Rectangle {
                            anchors { left: spine.right; leftMargin: -1; right: parent.right }
                            height: parent.height
                            color: hover.hovered ? Theme.alpha(Theme.ink, 0.06) : Theme.paper
                            border.width: 1; border.color: Theme.ink
                            Column {
                                anchors { left: parent.left; leftMargin: 10; right: tag.left; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                Text {
                                    width: parent.width
                                    text: row.modelData.name
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.ink
                                }
                                Text {
                                    width: parent.width
                                    text: row.modelData.folder + "  ·  " + win.ago(row.modelData.mtime)
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 11
                                    color: Theme.muted
                                }
                            }
                            Rectangle {
                                id: tag
                                anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
                                implicitWidth: tagText.implicitWidth + 12; implicitHeight: 18
                                color: Theme.paper
                                border.width: 1; border.color: Theme.ink
                                Text { id: tagText; anchors.centerIn: parent; text: row.modelData.kind; font.family: Theme.uiFont; font.pixelSize: 10; color: Theme.ink }
                            }
                            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                            activeFocusOnTab: true
                            Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Quickshell.execDetached([Theme.riceId, "read", "start", row.modelData.path]); event.accepted = true } }
                            FocusRing {}
                            TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "read", "start", row.modelData.path]) }
                        }
                    }
                }

                Column {   // an empty shelf
                    Layout.alignment: Qt.AlignCenter
                    visible: win.loaded && win.shelf.length === 0
                    spacing: 8
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4
                        Repeater {
                            model: 5
                            Rectangle {
                                required property int index
                                anchors.bottom: parent.bottom
                                width: 18; height: 70 + (index * 13) % 30
                                color: Theme.fill(index)
                                border.width: 1; border.color: Theme.ink
                            }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "The shelf is empty"
                        font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                        color: Theme.ink
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "PDFs, EPUBs and comics in ~/Books, ~/Documents and ~/Downloads show up here."
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
            }
        }
    }
}
