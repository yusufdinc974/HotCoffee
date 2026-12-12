import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.services
import qs.retro

// Quick settings (Super + I, or a click on the network or battery in the bar):
// Wi-Fi, Bluetooth, Do not disturb, night light, keep awake, the microphone,
// the power profile, and sliders for sound and brightness. The little arrow on
// a tile, or on a slider's device name, opens a list to pick from.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown
    WlrLayershell.namespace: Theme.riceId + "-quick-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property string page: ""          // "" the tiles; wifi | bt | out | in: a list
    property var askFor: null         // a Wi-Fi network waiting for its password

    function open() {
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        page = ""; askFor = null
        light.read()
        shown = true
        panel.forceActiveFocus()
    }
    function close() { shown = false; page = ""; askFor = null }
    onShownChanged: SysInfo.users += shown ? 1 : -1

    IpcHandler {
        target: "quick"
        function toggle(): void { win.shown ? win.close() : win.open() }
        function open(): void   { win.open() }
        function close(): void  { win.close() }
        function page(name: string): void { win.open(); win.page = name }
    }

    // ---------- what it shows ----------
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifiNow: wifi ? wifi.networks.values.find(n => n.connected) ?? null : null
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var btConnected: adapter ? adapter.devices.values.filter(d => d.connected) : []
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: [win.sink, win.source] }

    // Scan only while a list is open
    Binding { when: win.shown && win.page === "wifi" && win.wifi !== null; target: win.wifi; property: "scannerEnabled"; value: true }
    Binding { when: win.shown && win.page === "bt" && win.adapter !== null; target: win.adapter; property: "discovering"; value: true }

    // ---------- brightness, through brightnessctl ----------
    QtObject {
        id: light
        property real level: -1     // 0..1; -1: no backlight here
        function read() { lightRead.running = true }
        function set(v) {
            level = v
            Quickshell.execDetached(["brightnessctl", "-q", "set", Math.max(1, Math.round(v * 100)) + "%"])
        }
    }
    Process {
        id: lightRead
        command: ["sh", "-c", "command -v brightnessctl >/dev/null && brightnessctl -m -c backlight info"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                light.level = f.length >= 5 ? Number(f[2]) / Number(f[4]) : -1
            }
        }
    }

    // A click anywhere else closes it
    MouseArea { anchors.fill: parent; onClicked: win.close() }

    // ---------- small parts ----------
    component Glyph: Text {
        font.family: Theme.iconFont; font.pixelSize: 15
        color: Theme.ink
    }
    component Words: Text {
        font.family: Theme.uiFont; font.pixelSize: 12
        color: Theme.ink
        elide: Text.ElideRight
    }

    // A square-ish switch with a name, a line under it, and an optional arrow to a list
    component Tile: Item {
        id: tile
        property string glyph
        property string title
        property string sub
        property bool on: false
        property bool more: false
        property bool enabled_: true
        signal toggled()
        signal opened()
        width: (grid.width - grid.spacing) / 2; height: 50
        opacity: enabled_ ? 1 : 0.45
        // Keys: Enter or Space switches it, Right (or the menu key) opens its list
        activeFocusOnTab: enabled_
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) tile.toggled()
            else if ((k === Qt.Key_Right || k === Qt.Key_Menu) && tile.more) tile.opened()
            else return
            event.accepted = true
        }
        FocusRing {}
        Box {
            anchors.fill: parent
            fill: tile.on ? Theme.accent : Theme.paper
            drop: 2
            Glyph {
                x: 10; anchors.verticalCenter: parent.verticalCenter
                text: tile.glyph
                color: tile.on ? Theme.paper : Theme.ink
            }
            Column {
                x: 34; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - (tile.more ? 30 : 8)
                Words { width: parent.width; text: tile.title; font.weight: Font.DemiBold; color: tile.on ? Theme.paper : Theme.ink }
                Words { width: parent.width; text: tile.sub; font.pixelSize: 10; color: tile.on ? Theme.paper : Theme.muted }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: tile.enabled_ ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (tile.enabled_) tile.toggled()
            }
            Rectangle {   // the arrow: its own little box on the right
                visible: tile.more
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: 26
                color: moreHover.hovered ? Theme.alpha(Theme.ink, 0.15) : "transparent"
                Rectangle { width: Theme.line; height: parent.height; color: Theme.ink }
                Glyph { anchors.centerIn: parent; text: ""; font.pixelSize: 10; color: tile.on ? Theme.paper : Theme.ink }
                HoverHandler { id: moreHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: tile.opened() }
            }
        }
    }

    // A row of blocks you can click or drag along, like an old level meter
    component Meter: Item {
        id: meter
        property real value: 0
        property bool muted: false
        signal moved(real value)
        readonly property int blocks: 20
        height: 16
        Row {
            anchors.fill: parent
            spacing: 2
            Repeater {
                model: meter.blocks
                Rectangle {
                    required property int index
                    width: (meter.width - (meter.blocks - 1) * 2) / meter.blocks; height: meter.height
                    readonly property bool lit: (index + 0.5) / meter.blocks <= meter.value
                    color: lit ? (meter.muted ? Theme.muted : Theme.accent) : "transparent"
                    border.width: Theme.line; border.color: Theme.ink
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function at(x) { return Math.max(0, Math.min(1, Math.round(x / width * meter.blocks) / meter.blocks)) }
            onPressed: mouse => meter.moved(at(mouse.x))
            onPositionChanged: mouse => { if (pressed) meter.moved(at(mouse.x)) }
            onWheel: wheel => meter.moved(Math.max(0, Math.min(1, meter.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }

    // A slider line: glyph (click: mute), the meter, a percent, and the device name (click: pick another)
    component Level: Column {
        id: lvl
        property string glyph
        property real value: 0
        property bool muted: false
        property string device: ""
        signal moved(real value)
        signal glyphClicked()
        signal deviceClicked()
        width: parent.width
        spacing: 4
        // Keys: Left and Right change it, Enter mutes, D picks the device
        activeFocusOnTab: true
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Left || k === Qt.Key_Down) lvl.moved(Math.max(0, lvl.value - 0.05))
            else if (k === Qt.Key_Right || k === Qt.Key_Up) lvl.moved(Math.min(1, lvl.value + 0.05))
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space || k === Qt.Key_M) lvl.glyphClicked()
            else if (k === Qt.Key_D && lvl.device !== "") lvl.deviceClicked()
            else return
            event.accepted = true
        }
        FocusRing {}
        Row {
            width: parent.width
            spacing: 8
            Glyph {
                width: 20; anchors.verticalCenter: parent.verticalCenter
                text: lvl.glyph; color: lvl.muted ? Theme.muted : Theme.ink
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: lvl.glyphClicked() }
            }
            Meter {
                width: parent.width - 20 - 40 - 16; anchors.verticalCenter: parent.verticalCenter
                value: lvl.value; muted: lvl.muted
                onMoved: v => lvl.moved(v)
            }
            Words { width: 40; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: lvl.muted ? "off" : Math.round(lvl.value * 100) + "%"; font.family: Theme.monoFont }
        }
        Words {
            visible: lvl.device !== ""
            x: 28; width: parent.width - 28
            text: lvl.device + "  "
            font.pixelSize: 10; color: Theme.muted
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: lvl.deviceClicked() }
        }
    }

    // One line in a list: glyph, name, a note on the right; picked lines are inked
    component Line: Rectangle {
        id: line
        property string glyph
        property string title
        property string note
        property bool picked: false
        signal chosen()
        width: parent ? parent.width : 0; height: 32
        activeFocusOnTab: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { line.chosen(); event.accepted = true }
        }
        FocusRing { gap: -1 }
        color: picked ? Theme.ink : lineHover.hovered ? Theme.alpha(Theme.ink, 0.1) : "transparent"
        Glyph { x: 8; anchors.verticalCenter: parent.verticalCenter; text: line.glyph; font.pixelSize: 13; color: line.picked ? Theme.paper : Theme.ink }
        Words {
            x: 32; width: parent.width - x - noteText.implicitWidth - 18; anchors.verticalCenter: parent.verticalCenter
            text: line.title; color: line.picked ? Theme.paper : Theme.ink
            font.weight: line.picked ? Font.DemiBold : Font.Normal
        }
        Words {
            id: noteText
            anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: line.note; font.pixelSize: 10; color: line.picked ? Theme.paper : Theme.muted
        }
        HoverHandler { id: lineHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: line.chosen() }
    }

    // ---------- the panel ----------
    Window {
        id: panel
        title: win.page === "" ? "Quick settings"
             : win.page === "wifi" ? "Wi-Fi" : win.page === "bt" ? "Bluetooth" : win.page === "vpn" ? "VPN"
             : win.page === "out" ? "Sound out" : "Sound in"
        width: 392
        height: titleHeight + padding * 2 + outline * 2 + (win.page === "" ? main.implicitHeight : pageCol.implicitHeight)
        padding: 12
        focus: true
        escCloses: false
        Keys.onEscapePressed: {
            if (win.page !== "") { win.page = ""; win.askFor = null }
            else win.close()
        }
        onClosed: win.close()
        // under the bar, at the right; clear of the bar on whichever edge it is
        function clear(edge) { return Settings.barPosition === edge ? Settings.barZone + Settings.barMargin : Settings.barMargin + 6 }
        x: parent.width - width - clear("right") - Theme.drop
        y: Settings.barPosition === "bottom" ? parent.height - height - clear("bottom") - Theme.drop : clear("top")

        MouseArea { anchors.fill: parent }   // clicks inside do not close it

        // ----- the tiles, the profile and the sliders -----
        Column {
            id: main
            visible: win.page === ""
            width: parent.width
            spacing: 12

            // who is using the microphone, the camera or the screen
            Box {
                visible: Privacy.any
                width: parent.width; height: visible ? privText.implicitHeight + 16 : 0
                fill: Theme.needs; drop: 2
                Text {
                    id: privText
                    x: 10; y: 8; width: parent.width - 20
                    wrapMode: Text.WordWrap
                    text: "\uf06e  " + Privacy.line()
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: Theme.paper
                }
            }

            Grid {
                id: grid
                width: parent.width
                columns: 2
                spacing: 8
                Tile {
                    glyph: win.wired ? "" : Networking.wifiEnabled ? "" : String.fromCodePoint(0xf05aa)
                    title: win.wired ? "Wired" : "Wi-Fi"
                    sub: win.wired ? "Connected"
                       : !Networking.wifiEnabled ? "Off" : win.wifiNow ? win.wifiNow.name : "Not connected"
                    on: Networking.wifiEnabled && win.wifi !== null
                    enabled_: win.wifi !== null
                    more: win.wifi !== null
                    onToggled: Networking.wifiEnabled = !Networking.wifiEnabled
                    onOpened: { if (!Networking.wifiEnabled) Networking.wifiEnabled = true; win.page = "wifi" }
                }
                Tile {
                    glyph: win.adapter?.enabled ? "" : String.fromCodePoint(0xf00b2)
                    title: "Bluetooth"
                    sub: !win.adapter ? "No adapter" : !win.adapter.enabled ? "Off"
                       : win.btConnected.length === 1 ? win.btConnected[0].name
                       : win.btConnected.length > 1 ? win.btConnected.length + " connected" : "On"
                    on: win.adapter?.enabled ?? false
                    enabled_: win.adapter !== null
                    more: win.adapter !== null
                    onToggled: win.adapter.enabled = !win.adapter.enabled
                    onOpened: { if (!win.adapter.enabled) win.adapter.enabled = true; win.page = "bt" }
                }
                Tile {
                    glyph: ""; title: "Do not disturb"
                    sub: Notifs.dnd ? "Only urgent pop-ups" : "Pop-ups on"
                    on: Notifs.dnd
                    onToggled: Notifs.setDnd(!Notifs.dnd)
                }
                Tile {
                    glyph: ""; title: "Night light"
                    sub: Power.night ? Power.nightTemperature + " K, warmer" : "Off"
                    on: Power.night
                    onToggled: Power.toggleNight()
                }
                Tile {
                    glyph: ""; title: "Keep awake"
                    sub: Power.awake ? "Screen stays on" : "Dims when idle"
                    on: Power.awake
                    onToggled: Power.toggleAwake()
                }
                Tile {
                    glyph: Vpn.on ? String.fromCodePoint(0xf0582) : String.fromCodePoint(0xf099d)
                    title: "VPN"
                    sub: Vpn.busy ? "Switching…" : Vpn.error !== "" ? Vpn.error
                       : Vpn.on ? Vpn.label : Vpn.hasAny ? "Off" : "None yet · add one"
                    on: Vpn.on
                    more: true
                    onToggled: Vpn.hasAny ? Vpn.toggle() : (win.page = "vpn")
                    onOpened: win.page = "vpn"
                }
                Tile {
                    readonly property bool micOff: win.source?.audio?.muted ?? true
                    glyph: micOff ? "" : ""; title: "Microphone"
                    sub: !win.source ? "None found" : micOff ? "Muted" : "Listening"
                    on: !micOff && win.source !== null
                    enabled_: win.source?.audio !== undefined && win.source !== null
                    onToggled: win.source.audio.muted = !win.source.audio.muted
                }
            }

            // Power profile: three boxes, the one in use is inked
            Row {
                visible: PowerProfiles.profile !== undefined
                width: parent.width
                spacing: 6
                Repeater {
                    model: [
                        { p: PowerProfile.PowerSaver,  name: "Saver",       glyph: "" },
                        { p: PowerProfile.Balanced,    name: "Balanced",    glyph: "" },
                        { p: PowerProfile.Performance, name: "Performance", glyph: "" }
                    ].filter(m => m.p !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
                    Rectangle {
                        required property var modelData
                        readonly property bool on: PowerProfiles.profile === modelData.p
                        width: (parent.width - 12) / 3; height: 28
                        color: on ? Theme.ink : profHover.hovered ? Theme.alpha(Theme.ink, 0.1) : Theme.paper
                        border.width: Theme.line; border.color: Theme.ink
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Glyph { text: modelData.glyph; font.pixelSize: 11; color: parent.parent.on ? Theme.paper : Theme.ink }
                            Words { text: modelData.name; font.pixelSize: 11; color: parent.parent.on ? Theme.paper : Theme.ink }
                        }
                        activeFocusOnTab: true
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { PowerProfiles.profile = modelData.p; event.accepted = true }
                        }
                        FocusRing {}
                        HoverHandler { id: profHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: PowerProfiles.profile = modelData.p }
                    }
                }
            }

            Rectangle { width: parent.width; height: Theme.line; color: Theme.ink; opacity: 0.4 }

            Level {
                glyph: (win.sink?.audio?.muted ?? false) ? "" : ""
                value: win.sink?.audio?.volume ?? 0
                muted: win.sink?.audio?.muted ?? false
                device: win.sink ? (win.sink.description || win.sink.nickname || win.sink.name) : "No speakers"
                onMoved: v => { if (win.sink?.audio) { win.sink.audio.muted = false; win.sink.audio.volume = v } }
                onGlyphClicked: if (win.sink?.audio) win.sink.audio.muted = !win.sink.audio.muted
                onDeviceClicked: win.page = "out"
            }
            Level {
                glyph: (win.source?.audio?.muted ?? false) ? "" : ""
                value: win.source?.audio?.volume ?? 0
                muted: win.source?.audio?.muted ?? false
                device: win.source ? (win.source.description || win.source.nickname || win.source.name) : "No microphone"
                onMoved: v => { if (win.source?.audio) { win.source.audio.muted = false; win.source.audio.volume = v } }
                onGlyphClicked: if (win.source?.audio) win.source.audio.muted = !win.source.audio.muted
                onDeviceClicked: win.page = "in"
            }
            Level {
                visible: light.level >= 0
                glyph: ""
                value: Math.max(0, light.level)
                onMoved: v => light.set(Math.max(0.05, v))
            }

            Rectangle { width: parent.width; height: Theme.line; color: Theme.ink; opacity: 0.4 }

            // The weather, and how hard the computer is working
            Row {
                width: parent.width
                spacing: 10
                Glyph { visible: Weather.ok; text: Weather.now.glyph ?? ""; anchors.verticalCenter: parent.verticalCenter }
                Words {
                    visible: Weather.ok
                    width: parent.width * 0.48
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.ok ? Weather.now.temp + Weather.now.unit + " " + Weather.now.words.toLowerCase() + ", " + Weather.now.place
                        + "\n" + Weather.now.low + " to " + Weather.now.high + Weather.now.unit + ", rain " + Weather.now.rain + "%" : ""
                    font.pixelSize: 11
                    maximumLineCount: 2
                }
                Words {
                    visible: !Weather.ok
                    width: parent.width * 0.48 + 26
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.on ? "Weather: no answer yet" : "Weather: " + Theme.riceId + " set weather.city <city>"
                    font.pixelSize: 10; color: Theme.muted
                    wrapMode: Text.WordWrap; elide: Text.ElideNone
                }
                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width * 0.5 - 30
                    horizontalAlignment: Text.AlignRight
                    text: "CPU " + Math.round(SysInfo.cpu * 100) + "%" + (SysInfo.temp ? "  " + SysInfo.temp + "°C" : "")
                        + "\nRAM " + SysInfo.memUsed.toFixed(1) + " of " + SysInfo.memTotal.toFixed(0) + " GB"
                    font.family: Theme.monoFont; font.pixelSize: 11
                    maximumLineCount: 2
                }
            }
        }

        // ----- a list: Wi-Fi networks, Bluetooth devices, or sound devices -----
        Column {
            id: pageCol
            visible: win.page !== ""
            width: parent.width
            spacing: 8

            Row {
                spacing: 8
                Button { text: "  Back"; onClicked: { win.page = ""; win.askFor = null } }
                Button {
                    visible: win.page === "wifi" || win.page === "bt"
                    text: "More"
                    onClicked: { const t = win.page; win.close(); Quickshell.execDetached(["qs", "-p", Quickshell.shellDir, "ipc", "call", "network", "tab", t]) }
                }
                Words {
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.page === "wifi" ? (win.wifi?.scannerEnabled ? "Looking for networks…" : "")
                        : win.page === "bt" ? (win.adapter?.discovering ? "Looking for devices…  Put yours in pairing mode" : "")
                        : win.page === "vpn" ? (Vpn.busy ? "Switching…" : Vpn.error !== "" ? Vpn.error : "Enter switches one on or off")
                        : "Pick one: sound goes there from now on"
                    font.pixelSize: 10; color: Theme.muted
                }
            }

            Box {
                width: parent.width; height: Math.min(300, Math.max(70, list.implicitHeight + 8))
                drop: 0
                Flickable {
                    anchors.fill: parent; anchors.margins: Theme.line + 2
                    contentHeight: list.implicitHeight
                    clip: true
                    Column {
                        id: list
                        width: parent.width

                        // Wi-Fi: the one in use, then known ones, then by signal
                        Repeater {
                            model: win.page !== "wifi" || !win.wifi ? [] : win.wifi.networks.values.slice().sort((a, b) =>
                                (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
                            Column {
                                id: netRow
                                required property var modelData
                                readonly property bool open_: modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe
                                width: list.width
                                property bool failed: false
                                Connections {
                                    target: netRow.modelData
                                    function onConnectionFailed(reason) { netRow.failed = true }
                                    function onConnectedChanged() { if (netRow.modelData.connected) netRow.failed = false }
                                }
                                Line {
                                    glyph: netRow.modelData.signalStrength > 0.66 ? String.fromCodePoint(0xf0928) : netRow.modelData.signalStrength > 0.33 ? String.fromCodePoint(0xf0925) : String.fromCodePoint(0xf091f)
                                    title: netRow.modelData.name + (netRow.open_ ? "" : "  ")
                                    note: netRow.modelData.connected ? "connected · click to leave"
                                        : netRow.modelData.state === ConnectionState.Connecting ? "connecting…"
                                        : netRow.failed ? "did not work: wrong password?"
                                        : netRow.modelData.known ? "known" : ""
                                    picked: netRow.modelData.connected
                                    onChosen: {
                                        const n = netRow.modelData
                                        if (n.connected) n.disconnect()
                                        else if (n.known || netRow.open_) n.connect()
                                        else { netRow.failed = false; win.askFor = n; psk.text = ""; psk.forceActiveFocus() }
                                    }
                                }
                                Box {   // the password, for a network seen for the first time
                                    visible: win.askFor === netRow.modelData
                                    width: parent.width; height: visible ? 30 : 0
                                    fill: Theme.screen; drop: 0
                                    TextInput {
                                        id: psk
                                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        font.family: Theme.monoFont; font.pixelSize: 13
                                        color: Theme.screenText
                                        Keys.onReturnPressed: { netRow.modelData.connectWithPsk(text); win.askFor = null; panel.forceActiveFocus() }
                                        Keys.onEscapePressed: { win.askFor = null; panel.forceActiveFocus() }
                                        Words {
                                            visible: psk.text === ""
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "Password, then Enter"; color: Theme.screenText; opacity: 0.6
                                        }
                                    }
                                }
                            }
                        }

                        // Bluetooth: connected, paired, then new ones that have a name
                        Repeater {
                            model: win.page !== "bt" || !win.adapter ? [] : win.adapter.devices.values
                                .filter(d => d.paired || d.connected || (d.name && d.name !== d.address.replace(/:/g, "-")))
                                .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
                            Line {
                                required property var modelData
                                glyph: modelData.icon.includes("audio") || modelData.icon.includes("headset") ? ""
                                     : modelData.icon.includes("input") ? "" : modelData.icon.includes("phone") ? "" : ""
                                title: modelData.name
                                note: modelData.state === BluetoothDeviceState.Connecting ? "connecting…"
                                    : modelData.pairing ? "pairing…"
                                    : modelData.connected ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%  · " : "") + "click to disconnect"
                                    : modelData.paired ? "paired" : "new · click to pair"
                                picked: modelData.connected
                                onChosen: {
                                    if (modelData.connected) modelData.disconnect()
                                    else if (modelData.paired) modelData.connect()
                                    else { modelData.trusted = true; modelData.pair() }
                                }
                                // A new pairing: connect as soon as it is done
                                Connections {
                                    target: modelData
                                    function onPairedChanged() { if (modelData.paired && !modelData.connected) modelData.connect() }
                                }
                            }
                        }

                        // VPN: NetworkManager's connections, the provider's app, and a line to import a file
                        Repeater {
                            model: win.page !== "vpn" ? [] : Vpn.connections
                            Line {
                                required property var modelData
                                glyph: modelData.active ? String.fromCodePoint(0xf0582) : String.fromCodePoint(0xf099d)
                                title: modelData.name
                                note: (modelData.kind === "wireguard" ? "WireGuard" : modelData.kind === "openvpn" ? "OpenVPN" : modelData.kind)
                                      + (modelData.active ? " · on" : "")
                                picked: modelData.active
                                onChosen: modelData.active ? Vpn.down(modelData.uuid) : Vpn.up(modelData.uuid)
                            }
                        }
                        Line {
                            visible: win.page === "vpn" && Vpn.provider === "mullvad"
                            height: visible ? 32 : 0
                            glyph: String.fromCodePoint(0xf0582)
                            title: "Mullvad"
                            readonly property bool up_: Vpn.data.mullvad?.connected ?? false
                            note: !(Vpn.data.mullvad?.installed ?? false) ? "not installed" : up_ ? (Vpn.data.mullvad.where || "on") : "off"
                            picked: up_
                            onChosen: up_ ? Vpn.down("mullvad") : Vpn.up("mullvad")
                        }
                        Line {
                            visible: win.page === "vpn" && Vpn.provider !== "none"
                            height: visible ? 32 : 0
                            glyph: String.fromCodePoint(0xf08e)
                            title: Vpn.provider === "proton" ? "Open Proton VPN" : "Open the Mullvad app"
                            note: "pick a server there"
                            onChosen: { Vpn.openApp(); win.close() }
                        }
                        Box {   // a WireGuard .conf or an OpenVPN .ovpn, by its path
                            visible: win.page === "vpn"
                            width: list.width; height: visible ? 32 : 0
                            fill: Theme.screen; drop: 0
                            TextInput {
                                id: vpnFile
                                anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Theme.monoFont; font.pixelSize: 12
                                color: Theme.screenText
                                activeFocusOnTab: true
                                Keys.onReturnPressed: if (text.trim() !== "") { Vpn.importFile(text.trim()); text = "" }
                                Keys.onEscapePressed: { text = ""; panel.forceActiveFocus() }
                                Words {
                                    visible: vpnFile.text === ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "Add: path to a .conf or .ovpn file, then Enter"; color: Theme.screenText; opacity: 0.6
                                }
                            }
                            FocusRing { target: vpnFile; x: -gap; y: -gap; width: parent.width + gap * 2; height: parent.height + gap * 2 }
                        }

                        // Sound: real devices only, not the apps playing
                        Repeater {
                            model: win.page !== "out" && win.page !== "in" ? [] : Pipewire.nodes.values
                                .filter(n => n.audio && !n.isStream && n.isSink === (win.page === "out"))
                            Line {
                                required property var modelData
                                readonly property var current: win.page === "out" ? win.sink : win.source
                                glyph: win.page === "out" ? (modelData.name.includes("bluez") ? "" : "") : ""
                                title: modelData.description || modelData.nickname || modelData.name
                                note: picked ? "in use" : ""
                                picked: current !== null && current.id === modelData.id
                                onChosen: {
                                    if (win.page === "out") Pipewire.preferredDefaultAudioSink = modelData
                                    else Pipewire.preferredDefaultAudioSource = modelData
                                }
                            }
                        }
                    }
                }
                Words {
                    anchors.centerIn: parent
                    visible: list.implicitHeight === 0
                    text: win.page === "wifi" ? "No networks yet" : win.page === "bt" ? "No devices yet" : "No devices found"
                    color: Theme.muted
                }
            }
        }
    }
}
