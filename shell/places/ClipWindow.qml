import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// Clipboard history (Super + Shift + V): everything copied lately, pictures
// too, with a preview. Type to search, Up / Down to pick, Enter copies it
// back. Ctrl + P pins an item so it stays even when the history is cleared.
FloatingWindow {
    id: win
    title: "HotCoffee Clipboard"
    implicitWidth: 780; implicitHeight: 540
    minimumSize: Qt.size(620, 420)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    IpcHandler {
        target: "clip"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }
    onVisibleChanged: {
        if (!visible) return
        search.text = ""; sel = 0; wipeAsked = false
        load()
        Qt.callLater(() => search.forceActiveFocus())
    }

    property var clip: ({ missing: false, pins: [], items: [] })
    property int sel: 0
    property bool wipeAsked: false
    property string fullText: ""
    readonly property var all: clip.pins.concat(clip.items)
    readonly property var rows: {
        const q = search.text.trim().toLowerCase()
        return q === "" ? all : all.filter(r => r.kind === "text" && String(r.text).toLowerCase().includes(q))
    }
    readonly property var current: rows.length ? rows[Math.max(0, Math.min(sel, rows.length - 1))] : null
    function ref(r) { return r.pinned ? "p" + r.pin : r.id }

    function load() { lister.running = true }
    Process {
        id: lister
        command: [Settings.riceId, "clip", "list"]
        stdout: StdioCollector { onStreamFinished: { try { win.clip = JSON.parse(text) } catch (e) { } } }
    }
    // The whole text of the picked item (the list only has the first 400 letters)
    onCurrentChanged: {
        fullText = current && current.kind === "text" ? String(current.text) : ""
        if (current && current.kind === "text" && !current.pinned) { texter.command = [Settings.riceId, "clip", "text", current.id]; texter.running = true }
    }
    Process {
        id: texter
        stdout: StdioCollector { onStreamFinished: if (win.current && !win.current.pinned) win.fullText = text }
    }
    Process { id: doer; onExited: win.load() }
    function run(words) { doer.command = [Settings.riceId, "clip"].concat(words); doer.running = true }

    function copy() {
        if (!current) return
        Quickshell.execDetached([Settings.riceId, "clip", "copy", ref(current)])
        shown = false
    }
    function pin() {
        if (!current) return
        run(current.pinned ? ["unpin", ref(current)] : ["pin", current.id])
    }
    function forget() {
        if (!current) return
        run(["delete", ref(current)])
    }
    function wipe() {
        if (!wipeAsked) { wipeAsked = true; return }
        wipeAsked = false; sel = 0
        run(["wipe"])
    }
    function move(by) {
        if (rows.length === 0) return
        sel = Math.max(0, Math.min(rows.length - 1, sel + by))
        list.positionViewAtIndex(sel, ListView.Contain)
    }

    // The window's own keys, also while the search line has them (Shift + Del would cut there)
    function keys(event) {
        const ctrl = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier
        if (ctrl && event.key === Qt.Key_P) pin()
        else if (ctrl && shift && event.key === Qt.Key_Delete) wipe()
        else if (shift && event.key === Qt.Key_Delete) forget()
        else if (event.key === Qt.Key_Up) move(-1)
        else if (event.key === Qt.Key_Down) move(1)
        else if (event.key === Qt.Key_PageDown) move(8)
        else if (event.key === Qt.Key_PageUp) move(-8)
        else return
        event.accepted = true
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: "Clipboard"
        titleFill: Theme.fill(2)
        arrowKeys: false                      // Up / Down move in the list
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 32
                    color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                    Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: ""; font.family: Theme.monoFont; font.pixelSize: 13; color: Theme.muted }
                    TextInput {
                        id: search
                        anchors { fill: parent; leftMargin: 32; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                        selectionColor: Theme.ink; selectedTextColor: Theme.paper
                        activeFocusOnTab: true
                        onTextChanged: win.sel = 0
                        Keys.onPressed: event => win.keys(event)
                        onAccepted: win.copy()
                    }
                    Text {
                        anchors.fill: search
                        verticalAlignment: Text.AlignVCenter
                        visible: search.text === ""
                        text: "Type to search what you copied"
                        font.family: Theme.uiFont; font.pixelSize: 13; color: Theme.muted
                    }
                    FocusRing { target: search; x: -gap; y: -gap; width: parent.width + gap * 2; height: parent.height + gap * 2 }
                }
                Text {
                    text: win.clip.pins.length + " pinned · " + win.clip.items.length + " copied"
                    font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
                }
            }

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 12
                Box {
                    Layout.fillWidth: true; Layout.preferredWidth: 380; Layout.fillHeight: true
                    drop: 0
                    ListView {
                        id: list
                        anchors.fill: parent; anchors.margins: Theme.line
                        clip: true
                        model: win.rows
                        boundsBehavior: Flickable.StopAtBounds
                        delegate: ClipRow {
                            width: list.width
                            current: index === win.sel
                            onPicked: { win.sel = index; search.forceActiveFocus() }
                        }
                    }
                    Text {
                        anchors.centerIn: parent; width: parent.width - 30
                        horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                        visible: win.rows.length === 0
                        text: win.clip.missing ? "Clipboard history is not installed: sudo pacman -S cliphist, then log in again."
                            : search.text !== "" ? "Nothing copied matches that." : "Nothing copied yet. Copy something and it shows up here."
                        font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                    }
                }
                Box {   // the preview
                    Layout.fillWidth: true; Layout.preferredWidth: 340; Layout.fillHeight: true
                    drop: 0
                    fill: win.current && win.current.kind === "image" ? Theme.screen : Theme.fill(0)
                    Image {
                        visible: win.current !== null && win.current.kind === "image"
                        anchors.fill: parent; anchors.margins: 10
                        source: visible && win.current.file ? "file://" + win.current.file : ""
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Flickable {
                        id: textView
                        visible: win.current !== null && win.current.kind === "text"
                        anchors.fill: parent; anchors.margins: 10
                        contentHeight: full.implicitHeight
                        clip: true
                        Text {
                            id: full
                            width: textView.width
                            text: win.fullText.length > 6000 ? win.fullText.slice(0, 6000) + "\n…" : win.fullText
                            wrapMode: Text.WrapAnywhere
                            textFormat: Text.PlainText
                            font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.ink
                        }
                    }
                }
            }

            RowLayout {
                spacing: 10
                Button { text: "Copy"; key: "↵"; fill: Theme.fill(2); onClicked: win.copy() }
                Button { text: win.current && win.current.pinned ? "Unpin" : "Pin"; key: "^P"; onClicked: win.pin() }
                Button { text: "Forget"; key: "⇧"; onClicked: win.forget() }
                Item { Layout.fillWidth: true }
                Button {
                    text: win.wipeAsked ? "Sure? Press again" : "Clear history"
                    key: "^⌫"
                    fill: win.wipeAsked ? Theme.needs : Theme.paper
                    onClicked: win.wipe()
                }
            }
            Text {
                text: "Enter copies  ·  Ctrl+P pin  ·  Shift+Del forget  ·  Ctrl+Shift+Del clear all (pins stay)  ·  Tab to the buttons"
                font.family: Theme.uiFont; font.pixelSize: 10; color: Theme.muted
            }
        }

        Keys.onPressed: event => win.keys(event)
        Keys.onUpPressed: win.move(-1)       // on a button (the search line passes them on above)
        Keys.onDownPressed: win.move(1)
    }
}
