import QtQuick
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.services
import qs.agents

// The bar as a thin line of colour along the edge: one stretch per workspace,
// the agents' lamps in the middle, then the volume and the battery as two
// small meters. Drawn lying down; the bar turns it for a left or right edge.
// The clock and the rest are one hover away, in the island.
Rectangle {
    id: line
    property real length: 0
    readonly property real middle: BarLayout.lineIsland
    readonly property real side: Math.max(0, (length - middle) / 2 - 8)   // a small break either side of the agents

    width: length
    height: BarLayout.lineWidth
    color: Theme.bg      // a dark thread, so the colours read on any wallpaper

    component Dash: Rectangle { height: line.height; radius: height / 2 }

    // Workspaces
    Row {
        id: spaces
        spacing: 4
        Repeater {
            model: Settings.workspaces
            Dash {
                id: dash
                required property int index
                readonly property int wsId: index + 1
                readonly property bool current: Hyprland.focusedWorkspace?.id === wsId
                readonly property bool occupied: Hyprland.workspaces.values.some(w => w.id === wsId)
                width: (line.side - spaces.spacing * (Settings.workspaces - 1)) / Settings.workspaces
                color: current ? Theme.accent : occupied ? Theme.alpha(Theme.text, 0.8) : Theme.alpha(Theme.muted, hover.hovered ? 0.6 : 0.25)
                Behavior on color { ColorAnimation { duration: 180 } }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Hyprland.dispatch("hl.dsp.focus({ workspace = " + dash.wsId + " })") }
            }
        }
    }

    // Agents: one lamp each, stretched into a dash
    Row {
        id: lamps
        x: (line.length - line.middle) / 2
        spacing: 4
        readonly property var shown: Agents.sessions.slice(0, 6)
        Repeater {
            model: lamps.shown
            Lamp {
                required property var modelData
                state_: modelData.state
                width: (line.middle - lamps.spacing * (lamps.shown.length - 1)) / lamps.shown.length
                height: line.height
                radius: height / 2
            }
        }
        Dash { visible: lamps.shown.length === 0; width: line.middle; color: Theme.alpha(Theme.muted, 0.25) }
    }

    // Volume and battery
    Row {
        x: line.length - line.side
        spacing: 8
        readonly property real each: bat.visible ? (line.side - spacing) / 2 : line.side

        Dash {
            id: vol
            readonly property var sink: Pipewire.defaultAudioSink
            readonly property bool muted: sink?.audio?.muted ?? false
            readonly property real level: sink?.audio?.volume ?? 0
            PwObjectTracker { objects: [vol.sink] }
            width: parent.each
            color: Theme.alpha(Theme.muted, 0.25)
            Dash {
                width: parent.width * Math.min(1, vol.level)
                visible: vol.level > 0
                color: vol.muted ? Theme.muted : Theme.accent
                Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
            TapHandler { onTapped: if (vol.sink?.audio) vol.sink.audio.muted = !vol.sink.audio.muted }
            WheelHandler {
                onWheel: event => {
                    if (!vol.sink?.audio) return
                    const step = event.angleDelta.y > 0 ? 0.05 : -0.05
                    vol.sink.audio.volume = Math.max(0, Math.min(1, vol.sink.audio.volume + step))
                }
            }
        }
        Dash {
            id: bat
            readonly property var dev: UPower.displayDevice
            readonly property real pct: dev?.percentage ?? 0
            readonly property bool charging: dev && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
            visible: dev?.isLaptopBattery ?? false
            width: parent.each
            color: Theme.alpha(Theme.muted, 0.25)
            Dash {
                width: parent.width * Math.min(1, bat.pct)
                color: bat.pct <= 0.12 && !bat.charging ? Theme.needs : Theme.done
            }
        }
    }
}
