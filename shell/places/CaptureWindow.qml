import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro
import qs.settings.controls

// Capture (Super + X): screenshots, drawing on them, copying the text in a
// part of the screen, picking a colour and recording, from one retro picker.
// Choose what part of the screen and how long to wait, then press a big
// button (or its letter). The film strip shows what was taken last.
FloatingWindow {
    id: win
    title: "HotCoffee Capture"
    implicitWidth: 640; implicitHeight: 480
    minimumSize: Qt.size(600, 460)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    IpcHandler {
        target: "capture"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }
    onVisibleChanged: if (visible) { recent.running = true; Qt.callLater(() => shotTile.forceActiveFocus()) }

    // The choices are remembered in Settings (capture.of / delay / sound)
    readonly property var cap: Settings.all.capture ?? ({})
    property string of: cap.of ?? "region"
    property int delay: cap.delay ?? 0
    property string sound: cap.sound ?? "desktop"
    function remember(key, value) { Settings.set("capture." + key, value) }

    property var shots: []
    KeepFocus { id: keeper; fallback: shotTile }   // a shot sent to the bin takes its tile with it
    Process {
        id: recent
        command: [Settings.riceId, "shot", "recent"]
        stdout: StdioCollector { onStreamFinished: { try { win.shots = JSON.parse(text) } catch (e) { } } }
    }

    // Close first, so the window is not in the picture, then take it
    property var pending: null
    Timer { id: later; interval: 350; onTriggered: { if (win.pending) Quickshell.execDetached(win.pending); win.pending = null } }
    function run(words) { pending = [Settings.riceId].concat(words); shown = false; later.restart() }
    function act(what) {
        const wait = ["--delay", String(delay)]
        if (what === "record") {
            if (Power.recording) { Power.stopRecording(); shown = false }
            else run(["record", "start", "--of", of, "--sound", sound].concat(wait))
        }
        else if (what === "color") run(["shot", "color"])
        else run(["shot", what, "--of", of].concat(wait))
    }
    function openFile(f) { Quickshell.execDetached(["xdg-open", f]); shown = false }
    function bin(f) {
        Quickshell.execDetached(["sh", "-c", 'gio trash "$1" 2>/dev/null || rm -f "$1"', "sh", f])
        shots = shots.filter(s => s.file !== f)
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: "Capture"
        titleFill: Theme.fill(5)
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            GridLayout {
                columns: 2
                columnSpacing: 14; rowSpacing: 8
                Text { text: "Of"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                Segmented {
                    model: [{ value: "region", label: "1  Region" }, { value: "window", label: "2  Window" }, { value: "screen", label: "3  Screen" }]
                    value: win.of
                    onPicked: v => { win.of = v; win.remember("of", v) }
                }
                Text { text: "Wait"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                Segmented {
                    model: [{ value: 0, label: "Now" }, { value: 3, label: "3 s" }, { value: 5, label: "5 s" }, { value: 10, label: "10 s" }]
                    value: win.delay
                    onPicked: v => { win.delay = v; win.remember("delay", v) }
                }
                Text { text: "Sound"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                Segmented {
                    model: [{ value: "none", label: "None" }, { value: "desktop", label: "Desktop" }, { value: "mic", label: "Mic" }, { value: "both", label: "Both" }]
                    value: win.sound
                    onPicked: v => { win.sound = v; win.remember("sound", v) }
                }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: win.of === "region" ? "Region: draw the part of the screen with the mouse after pressing a button."
                    : win.of === "window" ? "Window: the window you were in before opening this one."
                    : "Screen: the whole screen you are on. Sound is for recordings only."
                font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
            }

            RowLayout {
                spacing: 12
                CaptureTile { id: shotTile; glyph: ""; label: "Screenshot"; key: "S"; note: "saved + copied"; fill: Theme.fill(0); onClicked: win.act("shot") }
                CaptureTile { glyph: ""; label: "Draw on it"; key: "D"; note: "arrows, text"; fill: Theme.fill(1); onClicked: win.act("draw") }
                CaptureTile { glyph: ""; label: "Copy text"; key: "T"; note: "reads it"; fill: Theme.fill(2); onClicked: win.act("text") }
                CaptureTile {
                    id: recTile
                    glyph: Power.recording ? "" : ""
                    label: Power.recording ? "Stop" : "Record"
                    key: "R"
                    hot: Power.recording
                    fill: Theme.fill(3)
                    property int seconds: 0
                    note: Power.recording ? Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0") : "mp4"
                    Timer {
                        running: Power.recording && win.visible; repeat: true; interval: 1000; triggeredOnStart: true
                        onTriggered: recTile.seconds = Math.max(0, Math.floor(Date.now() / 1000) - Power.recordStarted)
                    }
                    onClicked: win.act("record")
                }
                CaptureTile { glyph: ""; label: "Colour"; key: "C"; note: "hex copied"; fill: Theme.fill(4); onClicked: win.act("color") }
            }

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Recent"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Enter opens  ·  E draws on it  ·  Del to the bin  ·  F the folder"
                    font.family: Theme.uiFont; font.pixelSize: 10; color: Theme.muted
                }
            }
            Box {
                Layout.fillWidth: true; Layout.fillHeight: true
                Layout.minimumHeight: 124
                drop: 0
                fill: Theme.fill(0)
                Text {
                    anchors.centerIn: parent
                    visible: win.shots.length === 0
                    text: "Nothing taken yet."
                    font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                }
                Flickable {
                    id: strip
                    anchors.fill: parent; anchors.margins: 10
                    contentWidth: row.implicitWidth; contentHeight: height
                    flickableDirection: Flickable.HorizontalFlick
                    clip: true
                    function reveal(item) {
                        const x = item.mapToItem(row, 0, 0).x
                        if (x < contentX) contentX = Math.max(0, x - 6)
                        else if (x + item.width > contentX + width) contentX = Math.min(contentWidth - width, x + item.width - width + 6)
                    }
                    Row {
                        id: row
                        y: 4
                        spacing: 12
                        Repeater {
                            model: win.shots
                            ShotThumb {
                                onActiveFocusChanged: if (activeFocus) strip.reveal(this)
                                Component.onDestruction: if (activeFocus) keeper.lost()
                                onOpened: win.openFile(modelData.file)
                                onDrawn: { Quickshell.execDetached([Settings.riceId, "shot", "draw", modelData.file]); win.shown = false }
                                onBinned: win.bin(modelData.file)
                            }
                        }
                    }
                }
            }
        }

        Keys.onPressed: event => {
            const k = event.key
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
            if (k === Qt.Key_S) win.act("shot")
            else if (k === Qt.Key_D) win.act("draw")
            else if (k === Qt.Key_T) win.act("text")
            else if (k === Qt.Key_R) win.act("record")
            else if (k === Qt.Key_C) win.act("color")
            else if (k === Qt.Key_F) {
                const f = win.shots.length ? win.shots[0].file : ""
                Quickshell.execDetached(["sh", "-c", 'xdg-open "${1%/*}"', "sh", f || (Quickshell.env("HOME") + "/Pictures/Screenshots/x")])
                win.shown = false
            }
            else if (k === Qt.Key_1 || k === Qt.Key_2 || k === Qt.Key_3) {
                win.of = ["region", "window", "screen"][k - Qt.Key_1]; win.remember("of", win.of)
            }
            else return
            event.accepted = true
        }
    }
}
