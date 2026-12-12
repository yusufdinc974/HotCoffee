import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import qs.services

// A small pill at the bottom of the screen that shows the new volume or
// brightness for a moment after you change it.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors.bottom: true
    margins.bottom: 64 + (Settings.barPosition === "bottom" ? Settings.barZone : 0)   // above a bottom bar
    implicitWidth: 300
    implicitHeight: 72
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || pill.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    mask: Region {}      // never in the way of a click

    property bool shown: false
    property string kind: "volume"     // volume | brightness
    property int value: 0              // 0-100 (volume can go above)
    property bool muted: false

    function show(k, v, m) {
        kind = k; value = v; muted = !!m
        shown = true
        hide.restart()
    }
    Timer { id: hide; interval: 1400; onTriggered: win.shown = false }

    // Values arrive in a burst when the shell starts or the output device
    // changes. Those are not the user turning a knob, so stay hidden.
    Timer { id: settling; interval: 1500; running: true }

    // Volume
    readonly property var sink: Pipewire.defaultAudioSink
    onSinkChanged: settling.restart()
    PwObjectTracker { objects: [win.sink] }
    property int lastVolume: -1
    property bool lastMuted: false
    function volumeMoved() {
        const a = sink?.audio
        if (!a) return
        const v = Math.round(a.volume * 100)
        const changed = v !== lastVolume || a.muted !== lastMuted
        lastVolume = v; lastMuted = a.muted
        if (changed && !settling.running) show("volume", v, a.muted)
    }
    Connections {
        target: win.sink?.audio ?? null
        function onVolumeChanged() { win.volumeMoved() }
        function onMutedChanged() { win.volumeMoved() }
    }

    // Brightness: find the backlight once, then watch its file.
    property string backlight: ""
    property int maxBrightness: 0
    property int lastBrightness: -1
    Process {
        id: finder
        running: true
        command: ["sh", "-c", 'd=${1:-$(ls -d /sys/class/backlight/* 2>/dev/null | head -n1)}; [ -r "$d/brightness" ] && echo "$d" && cat "$d/max_brightness"',
                  "sh", Settings.osdBacklight]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                if (lines.length < 2) return
                win.maxBrightness = parseInt(lines[1]) || 0
                win.backlight = lines[0]
            }
        }
    }
    // The settings file loads a moment after start-up, and may name another backlight.
    Connections {
        target: Settings
        function onOsdBacklightChanged() { win.lastBrightness = -1; finder.running = true }
    }
    FileView {
        id: level
        path: win.backlight ? win.backlight + "/brightness" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            const raw = parseInt(text())
            if (isNaN(raw) || win.maxBrightness <= 0) return
            // Same curve as the brightness keys (brightnessctl -e4), so each press moves the bar evenly.
            const v = Math.round(Math.pow(raw / win.maxBrightness, 1 / 4) * 100)
            const first = win.lastBrightness < 0
            const changed = v !== win.lastBrightness
            win.lastBrightness = v
            if (changed && !first) win.show("brightness", v, false)
        }
    }

    IpcHandler {
        target: "osd"
        function show(kind: string, value: int): void { win.show(kind === "brightness" ? "brightness" : "volume", value, false) }
        // `qs ipc call` reads the word "show" as its own sub-command, so the same thing under another name.
        function pop(kind: string, value: int): void { show(kind, value) }
        function status(): string { return "volume " + win.lastVolume + (win.lastMuted ? " muted" : "") + ", brightness " + win.lastBrightness }
    }

    Rectangle {
        id: pill
        anchors.centerIn: parent
        width: 272; height: 48
        color: Theme.paper
        border.width: Theme.line
        border.color: Theme.ink
        Rectangle { z: -1; x: Theme.drop; y: Theme.drop; width: parent.width; height: parent.height; color: Theme.shadow }
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.92
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }

        readonly property color tint: win.muted ? Theme.muted : Theme.accent

        Rectangle {
            id: badge
            x: 8; anchors.verticalCenter: parent.verticalCenter
            width: 32; height: 32
            color: pill.tint
            border.width: Theme.line; border.color: Theme.ink
            Text {
                anchors.centerIn: parent
                text: win.kind === "brightness" ? ""
                    : win.muted || win.value === 0 ? "" : win.value < 50 ? "" : ""
                font.family: Theme.iconFont; font.pixelSize: 16
                color: Theme.ink
            }
        }
        Rectangle {
            id: track
            anchors.left: badge.right; anchors.leftMargin: 12
            anchors.right: number.left; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 12
            color: Theme.paper
            border.width: Theme.line; border.color: Theme.ink
            Rectangle {
                x: 2; y: 2; height: parent.height - 4
                width: Math.max(0, (parent.width - 4) * Math.min(1, win.value / 100))
                visible: win.value > 0
                color: pill.tint
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
        Text {
            id: number
            anchors.right: parent.right; anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            horizontalAlignment: Text.AlignRight
            text: win.value
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
            color: win.muted ? Theme.muted : Theme.text
        }
    }
}
