import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// Snapshots (Super + Y): save the windows you have open now (which app on
// which workspace) under a name like "school" or "coding", and bring them
// back later. Put one on a key and Super + Ctrl + 1-4 brings it back from
// anywhere; one can also come back by itself at login.
FloatingWindow {
    id: win
    title: "HotCoffee Snapshots"
    implicitWidth: 620; implicitHeight: 440
    minimumSize: Qt.size(520, 400)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    IpcHandler {
        target: "snap"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }
    onVisibleChanged: if (visible) { renaming = ""; nameInput.text = ""; load(); Qt.callLater(() => (snaps.length ? rows.itemAt(0) : nameInput).forceActiveFocus()) }

    property var snaps: []
    property string renaming: ""             // the snapshot being renamed, or empty: the field names a new one
    property string keysOn: ""
    property string note: ""
    function load() { lister.running = true }
    Process {
        id: lister
        command: [Settings.riceId, "snap", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { win.snaps = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: doer
        stdout: StdioCollector { id: doerOut }
        stderr: StdioCollector { id: doerErr }
        onExited: code => { win.note = code === 0 ? doerOut.text.trim() : doerErr.text.trim(); win.load() }
    }
    function run(words) { doer.command = [Settings.riceId, "snap"].concat(words); doer.running = true }
    KeepFocus {
        id: keeper
        fallback: nameInput
        pick: () => { for (let i = 0; i < rows.count; i++) { const r = rows.itemAt(i); if (r && r.modelData.name === win.keysOn) return r } return null }
    }

    function submit() {
        const name = nameInput.text.trim()
        if (name === "") return
        if (renaming !== "") { run(["rename", renaming, name]); keysOn = name }
        else { run(["save", name]); keysOn = name }
        renaming = ""; nameInput.text = ""
    }
    function restore(s) {
        shown = false
        Quickshell.execDetached([Settings.riceId, "snap", "restore", s.name])
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: "Snapshots"
        titleFill: Theme.fill(3)
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: "Save the windows you have open now, and bring them back with one key."
                font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.ink
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    Layout.fillWidth: true; implicitHeight: 32
                    color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                    TextInput {
                        id: nameInput
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                        selectionColor: Theme.ink; selectedTextColor: Theme.paper
                        activeFocusOnTab: true
                        onAccepted: win.submit()
                        Keys.onEscapePressed: event => { if (win.renaming !== "" || text !== "") { win.renaming = ""; text = ""; event.accepted = true } else event.accepted = false }
                    }
                    Text {
                        anchors.fill: nameInput; verticalAlignment: Text.AlignVCenter
                        visible: nameInput.text === ""
                        text: win.renaming !== "" ? "New name for " + win.renaming : "Name for what is open now: school, coding…"
                        font.family: Theme.uiFont; font.pixelSize: 13; color: Theme.muted
                    }
                    FocusRing { target: nameInput; x: -gap; y: -gap; width: parent.width + gap * 2; height: parent.height + gap * 2 }
                }
                Button { text: win.renaming !== "" ? "Rename" : "Save"; key: "↵"; fill: Theme.fill(2); onClicked: win.submit() }
            }

            Box {
                Layout.fillWidth: true; Layout.fillHeight: true
                drop: 0
                Flickable {
                    anchors.fill: parent; anchors.margins: Theme.line
                    contentHeight: list.implicitHeight
                    clip: true
                    Column {
                        id: list
                        width: parent.width
                        Repeater {
                            id: rows
                            model: win.snaps
                            SnapRow {
                                width: list.width
                                onActiveFocusChanged: if (activeFocus) win.keysOn = modelData.name
                                Component.onDestruction: if (activeFocus) keeper.lost()
                                onRestore: win.restore(modelData)
                                onUpdate: win.run(["save", modelData.name])
                                onSlot: n => win.run(["slot", modelData.name, String(n)])
                                onLogin: win.run(["login", modelData.name, modelData.login ? "off" : "on"])
                                onRename: { win.renaming = modelData.name; nameInput.text = modelData.name; nameInput.selectAll(); nameInput.forceActiveFocus() }
                                onRemove: win.run(["delete", modelData.name])
                            }
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent; width: parent.width - 40
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap
                    visible: win.snaps.length === 0
                    text: "No snapshots yet. Open the windows you use for something, type a name above and press Enter."
                    font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                }
            }
            Text {
                Layout.fillWidth: true; wrapMode: Text.WordWrap
                text: (win.note !== "" ? win.note + "\n" : "")
                      + "On one: Enter brings it back · U saves what is open into it · 1-4 puts it on Super + Ctrl + that key (0 takes it off) · L at login · R rename · Del twice deletes"
                font.family: Theme.uiFont; font.pixelSize: 10; color: Theme.muted
            }
        }
    }
}
