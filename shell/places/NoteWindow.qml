import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// Quick note: a small sheet over anything. Ctrl + Enter saves it into
// Inbox.md in your notes folder (`notes.folder`, ~/Notes by default; point it
// at an Obsidian vault and the notes show up there). Super + Shift + N.
FloatingWindow {
    id: win
    title: "HotCoffee Note"
    implicitWidth: 460; implicitHeight: 380
    minimumSize: Qt.size(340, 260)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property var recent: []
    property string folder: ""
    property string saved: ""

    IpcHandler {
        target: "note"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function type(text: string): void { edit.text = text }
        function save(): void   { win.save() }
    }
    onVisibleChanged: if (visible) { load.running = true; saved = ""; edit.forceActiveFocus() }

    Process {
        id: load
        command: [Theme.riceId, "note", "list"]
        stdout: StdioCollector {
            onStreamFinished: { try { const d = JSON.parse(text); win.recent = d.notes; win.folder = d.folder } catch (e) {} }
        }
    }
    Process {
        id: writer
        onExited: code => { if (code === 0) { win.saved = "Saved to Inbox.md"; edit.text = ""; load.running = true } }
    }
    function save() {
        if (edit.text.trim() === "" || writer.running) return
        writer.command = [Theme.riceId, "note", "add", edit.text]
        writer.running = true
    }

    Window {
        anchors.fill: parent
        framed: false
        title: "Quick note"
        titleFill: Theme.fill(1)
        fill: Theme.paper
        padding: 0
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 12
            spacing: 8

            Rectangle {   // ruled paper
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.minimumHeight: 120
                color: Theme.mix(Theme.paper, Theme.fill(1), 0.25)
                border.width: 1; border.color: Theme.ink
                clip: true
                Repeater {
                    model: Math.floor(parent.height / 20)
                    Rectangle { required property int index; x: 1; y: 30 + index * 20; width: parent.width - 2; height: 1; color: Theme.alpha(Theme.ink, 0.12) }
                }
                Rectangle { x: 34; width: 1; height: parent.height; color: Theme.alpha(Theme.accent, 0.5) }
                Flickable {
                    anchors { fill: parent; leftMargin: 42; rightMargin: 10; topMargin: 13; bottomMargin: 6 }
                    contentHeight: edit.implicitHeight
                    clip: true
                    TextEdit {
                        id: edit
                        width: parent.width
                        wrapMode: TextEdit.Wrap
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.ink
                        selectionColor: Theme.accent
                        Keys.onEscapePressed: win.shown = false
                        Keys.onReturnPressed: event => { if (event.modifiers & Qt.ControlModifier) win.save(); else event.accepted = false }
                    }
                    Text {
                        visible: edit.text === ""
                        text: "Write it down before it flies away…"
                        font: edit.font
                        color: Theme.muted
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: win.saved !== "" ? win.saved : (win.folder ? "into " + win.folder.replace(/^\/home\/[^\/]+/, "~") + "/Inbox.md" : "")
                    elide: Text.ElideMiddle
                    font.family: Theme.uiFont; font.pixelSize: 11
                    color: win.saved !== "" ? Theme.accent : Theme.muted
                }
                Button { text: "Save  ^Enter"; fill: Theme.fill(1); onClicked: win.save() }
            }

            Column {
                Layout.fillWidth: true
                visible: win.recent.length > 0
                spacing: 2
                Text { text: "Earlier"; font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.ink }
                Repeater {
                    model: win.recent.slice(0, 3)
                    Text {
                        required property var modelData
                        width: parent.width
                        text: modelData.when.slice(5) + "  " + modelData.text.split("\n")[0]
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 11
                        color: Theme.muted
                    }
                }
            }
        }
    }
}
