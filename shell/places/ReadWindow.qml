import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// The reading corner (Super + R): the books, papers, comics and AO3 works
// in your reading folders, newest first, as a shelf of spines with how far
// you are in each. Comics and AO3 works open in HotCoffee's own reader;
// PDFs and EPUBs in Zathura (themed) or `read.app`. Today's pages count
// towards the daily reading goal in the Quest log. Paste an AO3 link to
// keep a work to read offline.
FloatingWindow {
    id: win
    title: "HotCoffee Reading corner"
    implicitWidth: 760; implicitHeight: 560
    minimumSize: Qt.size(520, 380)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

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
    // On opening, the keys go to the first book once the shelf is read (or to the AO3 line)
    property bool firstFocus: false
    onVisibleChanged: if (visible) { firstFocus = true; scan.running = true; ao3Note = ""; ao3Field.forceActiveFocus() }
    function focusFirst() { if (firstFocus) { tries = 0; firstTimer.restart() } }
    property int tries: 0
    Timer {   // the list makes its rows a moment after the shelf arrives
        id: firstTimer
        interval: 60; repeat: true
        onTriggered: {
            const first = rowsList.itemAtIndex(0)
            if (first || ++win.tries > 15) {
                stop(); win.firstFocus = false
                if (first && ao3Field.text === "" && ao3Field.activeFocus) first.face.forceActiveFocus()
            }
        }
    }
    property string ao3Note: ""
    Process {
        id: ao3
        stdout: StdioCollector { id: ao3Out }
        stderr: StdioCollector { id: ao3Err }
        onExited: code => { win.ao3Note = code === 0 ? "Saved. It is at the top of the shelf." : ao3Err.text.trim().split("\n").pop(); scan.running = true }
    }
    function fetchAo3() {
        const link = ao3Field.text.trim()
        if (link === "" || ao3.running) return
        ao3Note = "Getting it from AO3…"
        ao3.command = [Theme.riceId, "read", "ao3", link]
        ao3.running = true
        ao3Field.text = ""
    }
    function openBook(b) { Quickshell.execDetached([Theme.riceId, "read", "start", b.path]); if (b.inside) win.shown = false }

    Process {
        id: scan
        command: [Theme.riceId, "read", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { win.shelf = JSON.parse(text) } catch (e) {} win.loaded = true; Qt.callLater(win.focusFirst) }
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
        title: "Reading corner"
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

                RowLayout {   // today's pages against the goal
                    Layout.fillWidth: true
                    spacing: 10
                    visible: Reading.goal > 0
                    Text { text: Reading.goalMet ? "Today's goal: done" : "Today"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 14
                        color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                        Rectangle {
                            x: Theme.line; y: Theme.line; height: parent.height - 2 * Theme.line
                            width: (parent.width - 2 * Theme.line) * Math.min(1, Reading.today / Math.max(1, Reading.goal))
                            color: Reading.goalMet ? Theme.done : Theme.fill(2)
                        }
                    }
                    Text { text: Reading.today + " / " + Reading.goal + " pages"; font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink }
                }
                RowLayout {   // keep an AO3 work to read offline
                    Layout.fillWidth: true
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true; implicitHeight: 28
                        color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                        TextInput {
                            id: ao3Field
                            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.text
                            selectionColor: Theme.ink; selectedTextColor: Theme.paper
                            activeFocusOnTab: true
                            onAccepted: win.fetchAo3()
                        }
                        Text {
                            anchors.fill: ao3Field; verticalAlignment: Text.AlignVCenter
                            visible: ao3Field.text === ""
                            text: win.ao3Note !== "" ? win.ao3Note : "Paste an AO3 work link and press Enter to keep it here"
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }
                        FocusRing { target: ao3Field; x: -gap; y: -gap; width: parent.width + gap * 2; height: parent.height + gap * 2 }
                    }
                    Button { text: ao3.running ? "Getting…" : "Keep"; key: "\u21B5"; onClicked: win.fetchAo3() }
                }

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
                    id: rowsList
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.shown_
                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property Item face: faceRect
                        readonly property int percent: modelData.pages > 0 ? Math.min(100, Math.round(100 * modelData.page / modelData.pages)) : 0
                        width: rowsList.width; height: 46
                        Rectangle {   // a book spine
                            id: spine
                            width: 14; height: parent.height
                            color: Theme.fill(row.index)
                            border.width: 1; border.color: Theme.ink
                            Rectangle { y: 8; width: parent.width; height: 2; color: Theme.ink }
                            Rectangle { y: parent.height - 10; width: parent.width; height: 2; color: Theme.ink }
                        }
                        Rectangle {
                            id: faceRect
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
                                    text: row.modelData.folder + "  ·  " + (row.modelData.done ? "finished"
                                          : row.modelData.page > 0 ? (row.modelData.pages > 0 ? row.percent + "% · page " + row.modelData.page + " of " + row.modelData.pages : "page " + row.modelData.page) + " · " + win.ago(row.modelData.read)
                                          : win.ago(row.modelData.mtime))
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 11
                                    color: Theme.muted
                                }
                            }
                            Rectangle {   // how far: a thin bar along the bottom
                                visible: row.modelData.pages > 0 && row.modelData.page > 0
                                anchors.bottom: parent.bottom; anchors.bottomMargin: 1; x: 1
                                height: 3; width: (parent.width - 2) * row.percent / 100
                                color: row.modelData.done ? Theme.done : Theme.ink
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
                            Keys.onPressed: event => {
                                const k = event.key
                                if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) win.openBook(row.modelData)
                                else if ((k === Qt.Key_Down && row.index < rowsList.count - 1) || (k === Qt.Key_Up && row.index > 0)) {
                                    const to = row.index + (k === Qt.Key_Down ? 1 : -1)   // the list moves itself, so rows off screen are reached too
                                    rowsList.positionViewAtIndex(to, ListView.Contain)
                                    rowsList.itemAtIndex(to).face.forceActiveFocus()
                                }
                                else return
                                event.accepted = true
                            }
                            FocusRing {}
                            TapHandler { onTapped: win.openBook(row.modelData) }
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
                        text: "PDFs, EPUBs, comics and AO3 works in ~/Books, ~/Documents and ~/Downloads show up here."
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
            }
        }
    }
}
