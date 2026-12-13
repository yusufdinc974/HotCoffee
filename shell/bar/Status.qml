import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Hyprland
import qs.services

// Network, volume, battery and the clock. `parts` picks which of them this
// one shows, so the segmented bar can give each its own chip. On a left or
// right bar everything stacks: the glyph over its number, hours over minutes.
Grid {
    id: root
    property bool vertical: BarLayout.vertical
    property var parts: ["priv", "focus", "dnd", "kbd", "sys", "weather", "upd", "vpn", "net", "vol", "bat", "clock"]
    function has(part) { return parts.includes(part) }
    readonly property bool shown: has("net") || has("vol") || has("clock") || priv.visible || focus.visible || dnd.visible || upd.visible || vpn.visible || bat.visible || kbd.visible || sys.visible || weather.visible   // false: nothing to draw

    columns: vertical ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
    spacing: vertical ? 10 : 14
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    component Group: Grid {
        columns: root.vertical ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
        spacing: root.vertical ? 0 : 6
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
    }

    component Glyph: Text {
        font.family: Theme.iconFont
        font.pixelSize: 13
        color: Theme.barInk
    }
    component Label: Text {
        font.family: Theme.uiFont
        font.pixelSize: root.vertical ? 10 : 12
        color: Theme.barInk
    }

    // Keyboard layout: only with more than one; a click switches to the next
    Group {
        id: kbd
        visible: root.has("kbd") && Settings.kbLayouts.length > 1
        property int index: 0
        Glyph { text: "\uf11c" }
        Label { text: (Settings.kbLayouts[kbd.index] ?? "").toUpperCase(); font.weight: Font.DemiBold }
        Process {
            id: kbdRead
            running: kbd.visible
            command: ["hyprctl", "devices", "-j"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const boards = JSON.parse(text).keyboards ?? []
                        const main = boards.find(b => b.main) ?? boards[0]
                        if (main) kbd.index = main.active_layout_index ?? 0
                    } catch (e) { }
                }
            }
        }
        Connections {
            target: Hyprland
            enabled: kbd.visible
            function onRawEvent(event) { if (event.name === "activelayout") kbdRead.running = true }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]) }
    }

    // CPU, memory and temperature (bar.system true)
    Group {
        id: sys
        visible: root.has("sys") && Settings.barSystem
        Component.onCompleted: if (visible) SysInfo.users++
        onVisibleChanged: SysInfo.users += visible ? 1 : -1
        Component.onDestruction: if (visible) SysInfo.users--
        Glyph { text: "\uf4bc" }
        Label { text: Math.round(SysInfo.cpu * 100) + (root.vertical ? "" : "%") }
        Glyph { text: "\uefc5" }
        Label { text: SysInfo.memUsed.toFixed(1) + (root.vertical ? "" : "G") }
        Glyph { visible: SysInfo.temp > 0; text: "\uf2c9"; color: SysInfo.temp >= 85 ? Theme.needs : Theme.barInk }
        Label { visible: SysInfo.temp > 0; text: SysInfo.temp + (root.vertical ? "" : "°"); color: SysInfo.temp >= 85 ? Theme.needs : Theme.barInk }
    }

    // Weather (weather.city set): a click opens quick settings, where the rest of it is
    Group {
        id: weather
        visible: root.has("weather") && Weather.ok
        Glyph { text: Weather.now.glyph ?? ""; font.pixelSize: 14 }
        Label { text: (Weather.now.temp ?? "") + (root.vertical ? "°" : (Weather.now.unit ?? "")) }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "quick", "toggle"]) }
    }

    // Privacy: a red sign while the microphone, camera or screen is in use; a click names the apps
    Group {
        id: priv
        visible: root.has("priv") && Privacy.shown && Privacy.any
        Rectangle {
            implicitWidth: privRow.implicitWidth + 10; implicitHeight: 18
            color: Theme.needs
            border.width: Theme.line; border.color: Theme.barInk
            Row {
                id: privRow
                anchors.centerIn: parent
                spacing: 5
                Text { visible: Privacy.mic; text: "\uf130"; font.family: Theme.iconFont; font.pixelSize: 11; color: Theme.paper }
                Text { visible: Privacy.camera; text: "\uf03d"; font.family: Theme.iconFont; font.pixelSize: 11; color: Theme.paper }
                Text { visible: Privacy.screen; text: "\uf108"; font.family: Theme.iconFont; font.pixelSize: 11; color: Theme.paper }
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "quick", "open"]) }
    }

    // Focus timer: a tomato and the time left while it runs (bar.focus); a click opens it
    Group {
        id: focus
        visible: root.has("focus") && Focus.active && Settings.barFocus
        Glyph { text: Focus.working ? "\uf111" : "\uf0f4"; color: Focus.working ? Theme.needs : Theme.barInk }
        Label { text: Focus.paused ? "paused" : Focus.leftText; font.weight: Font.DemiBold }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "focus", "show"]) }
    }

    // Do not disturb: a bell with a line through it while pop-ups are held (bar.dnd); a click switches it
    Group {
        id: dnd
        visible: root.has("dnd") && Settings.barDnd && Notifs.quiet
        Glyph { text: "\uf1f6" }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Notifs.setDnd(!Notifs.dnd) }
    }

    // Updates: a box with a count while there are updates (bar.updates); a click shows them
    Group {
        id: upd
        visible: root.has("upd") && Updates.any && Settings.barUpdates
        Glyph { text: Updates.reboot && Updates.count === 0 ? "\uf2f9" : "\uf466" }
        Label { visible: Updates.count + Updates.behind > 0; text: Updates.count + Updates.behind; font.weight: Font.DemiBold }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "show", "updates", "toggle"]) }
    }

    // VPN: a shield while one is on (bar.vpn); a click opens the VPN list
    Group {
        id: vpn
        visible: root.has("vpn") && Vpn.on && Settings.barVpn
        Glyph { text: String.fromCodePoint(0xf0582) }
        Label { visible: !root.vertical; text: "VPN"; font.weight: Font.DemiBold }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "quick", "vpn"]) }
    }

    // Network: asks NetworkManager every few seconds
    Group {
        id: net
        visible: root.has("net")
        property string kind: "none"      // wifi | ethernet | none
        Glyph {
            text: net.kind === "wifi" ? "" : net.kind === "ethernet" ? "" : ""
            color: net.kind === "none" ? Theme.barMuted : Theme.barInk
        }
        Process {
            id: nmcli
            command: ["nmcli", "-t", "-f", "TYPE,STATE", "device"]
            running: net.visible
            stdout: StdioCollector {
                onStreamFinished: {
                    const up = text.split("\n").filter(l => l.endsWith(":connected")).map(l => l.split(":")[0])
                    net.kind = up.includes("ethernet") ? "ethernet" : up.includes("wifi") ? "wifi" : "none"
                }
            }
        }
        Timer { interval: 8000; running: net.visible; repeat: true; onTriggered: nmcli.running = true }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "quick", "toggle"]) }
    }

    // Volume: scroll to change, click to mute
    Group {
        id: vol
        visible: root.has("vol")
        readonly property var sink: Pipewire.defaultAudioSink
        readonly property bool muted: sink?.audio?.muted ?? false
        readonly property real level: sink?.audio?.volume ?? 0
        PwObjectTracker { objects: [vol.sink] }
        Glyph {
            text: vol.muted || vol.level === 0 ? "" : vol.level < 0.5 ? "" : ""
            color: vol.muted ? Theme.barMuted : Theme.barInk
        }
        Label { text: Math.round(vol.level * 100) + (root.vertical ? "" : "%"); color: vol.muted ? Theme.barMuted : Theme.barInk }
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
    Group {
        id: bat
        readonly property var dev: UPower.displayDevice
        readonly property real pct: dev?.percentage ?? 0
        readonly property bool charging: dev && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
        visible: root.has("bat") && (dev?.isLaptopBattery ?? false)
        Glyph {
            text: bat.charging ? ""
                : bat.pct > 0.85 ? "" : bat.pct > 0.6 ? "" : bat.pct > 0.35 ? "" : bat.pct > 0.12 ? "" : ""
            color: bat.charging ? Theme.done : bat.pct <= 0.12 ? Theme.needs : Theme.barInk
        }
        Label { text: Math.round(bat.pct * 100) + (root.vertical ? "" : "%") }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "quick", "toggle"]) }
    }

    Rectangle {
        visible: root.has("clock") && (net.visible || vol.visible || bat.visible)
        width: root.vertical ? 14 : 1; height: root.vertical ? 1 : 14
        color: Theme.barInk
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }
    Label {
        visible: root.has("clock") && !root.vertical
        text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
        font.weight: Font.DemiBold
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "cal", "toggle"]) }
    }
    // Upright: hours over minutes
    Column {
        visible: root.has("clock") && root.vertical
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH" : "h AP").split(" ")[0]
            font.pixelSize: 13; font.weight: Font.DemiBold
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "mm")
            font.pixelSize: 13; font.weight: Font.DemiBold
            color: Theme.accent
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !Settings.clock24h
            text: Qt.formatDateTime(clock.date, "AP")
            font.pixelSize: 9
            color: Theme.barMuted
        }
    }
}
