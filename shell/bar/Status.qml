import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.services

// Network, volume, battery and the clock.
Row {
    id: root
    spacing: 14

    component Glyph: Text {
        font.family: Theme.iconFont
        font.pixelSize: 15
        color: Theme.text
        anchors.verticalCenter: parent.verticalCenter
    }
    component Label: Text {
        font.family: Theme.uiFont
        font.pixelSize: 13
        font.weight: Font.Medium
        color: Theme.text
        anchors.verticalCenter: parent.verticalCenter
    }

    // Network: asks NetworkManager every few seconds
    Row {
        spacing: 6
        anchors.verticalCenter: parent.verticalCenter
        property string kind: "none"      // wifi | ethernet | none
        id: net
        Glyph {
            text: net.kind === "wifi" ? "" : net.kind === "ethernet" ? "" : ""
            color: net.kind === "none" ? Theme.muted : Theme.text
        }
        Process {
            id: nmcli
            command: ["nmcli", "-t", "-f", "TYPE,STATE", "device"]
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    const up = text.split("\n").filter(l => l.endsWith(":connected")).map(l => l.split(":")[0])
                    net.kind = up.includes("ethernet") ? "ethernet" : up.includes("wifi") ? "wifi" : "none"
                }
            }
        }
        Timer { interval: 8000; running: true; repeat: true; onTriggered: nmcli.running = true }
    }

    // Volume: scroll to change, click to mute
    Row {
        id: vol
        spacing: 6
        anchors.verticalCenter: parent.verticalCenter
        readonly property var sink: Pipewire.defaultAudioSink
        readonly property bool muted: sink?.audio?.muted ?? false
        readonly property real level: sink?.audio?.volume ?? 0
        PwObjectTracker { objects: [vol.sink] }
        Glyph {
            text: vol.muted || vol.level === 0 ? "" : vol.level < 0.5 ? "" : ""
            color: vol.muted ? Theme.muted : Theme.text
        }
        Label { text: Math.round(vol.level * 100) + "%"; color: vol.muted ? Theme.muted : Theme.text }
        TapHandler { onTapped: if (vol.sink?.audio) vol.sink.audio.muted = !vol.sink.audio.muted }
        WheelHandler {
            onWheel: event => {
                if (!vol.sink?.audio) return
                const step = event.angleDelta.y > 0 ? 0.05 : -0.05
                vol.sink.audio.volume = Math.max(0, Math.min(1, vol.sink.audio.volume + step))
            }
        }
    }

    // Battery (hidden on desktops)
    Row {
        id: bat
        spacing: 6
        anchors.verticalCenter: parent.verticalCenter
        readonly property var dev: UPower.displayDevice
        readonly property real pct: dev?.percentage ?? 0
        readonly property bool charging: dev && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
        visible: dev?.isLaptopBattery ?? false
        Glyph {
            text: bat.charging ? ""
                : bat.pct > 0.85 ? "" : bat.pct > 0.6 ? "" : bat.pct > 0.35 ? "" : bat.pct > 0.12 ? "" : ""
            color: bat.charging ? Theme.done : bat.pct <= 0.12 ? Theme.needs : Theme.text
        }
        Label { text: Math.round(bat.pct * 100) + "%" }
    }

    Rectangle { width: 1; height: 14; color: Theme.outline; anchors.verticalCenter: parent.verticalCenter }

    Label {
        SystemClock { id: clock; precision: SystemClock.Minutes }
        text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
        font.weight: Font.DemiBold
    }
}
