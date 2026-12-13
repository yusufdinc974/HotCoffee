import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import qs.services
import qs.retro
import qs.settings.controls

// Wi-Fi and Bluetooth in a real window (Super + Shift + I, or "more" from
// quick settings): every network with its signal, passwords, forgetting,
// hidden networks; Bluetooth devices to pair, connect and forget, and the
// codes a keyboard or phone asks you to check while pairing.
FloatingWindow {
    id: win
    title: "HotCoffee Network"
    implicitWidth: 580; implicitHeight: 600
    minimumSize: Qt.size(460, 420)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property int tab: 0                  // 0 Wi-Fi, 1 Bluetooth
    property var askFor: null            // a Wi-Fi network waiting for its password
    property string wifiNote: ""
    property string hiddenName: ""       // typed into the hidden network's name field

    function open(which) {
        if (which === "bt" || which === "bluetooth") tab = 1
        else if (which === "wifi") tab = 0
        shown = true
        frame.focusTabs()
    }
    IpcHandler {
        target: "network"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.open("") }
        function close(): void  { win.shown = false }
        function tab(name: string): void { win.open(name) }
    }
    // A pairing question opens the window on its tab
    Connections {
        target: BtAgent
        function onRequestChanged() { if (BtAgent.request) { win.open("bt"); Qt.callLater(() => pairBox.focusAnswer()) } }
    }

    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var adapter: Bluetooth.defaultAdapter
    Binding { when: win.visible && win.tab === 0 && win.wifi !== null; target: win.wifi; property: "scannerEnabled"; value: true }
    Binding { when: win.visible && win.tab === 1 && win.adapter !== null && win.adapter.enabled; target: win.adapter; property: "discovering"; value: true }

    Process {
        id: hidden
        stderr: StdioCollector { id: hiddenErr }
        onExited: code => win.wifiNote = code === 0 ? "Connected" : (hiddenErr.text.trim().split("\n").pop() || "Did not connect")
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: "Network"
        titleFill: Theme.fill(2)
        tabs: ["Wi-Fi", "Bluetooth"]
        tab: win.tab
        onTabPicked: i => win.tab = i
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        // ---------------- Wi-Fi ----------------
        ColumnLayout {
            anchors.fill: parent
            visible: win.tab === 0
            spacing: 10
            RowLayout {
                spacing: 10
                Button {
                    text: Networking.wifiEnabled ? "Wi-Fi is on" : "Wi-Fi is off"
                    fill: Networking.wifiEnabled ? Theme.fill(2) : Theme.paper
                    onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                }
                Text {
                    Layout.fillWidth: true
                    text: !win.wifi ? "No Wi-Fi card found"
                        : win.wifi.scannerEnabled ? "Looking for networks…  Enter joins or leaves, Delete forgets"
                        : "Enter joins or leaves, Delete forgets"
                    elide: Text.ElideRight
                    font.family: Theme.uiFont; font.pixelSize: 11
                    color: Theme.muted
                }
            }
            Box {
                Layout.fillWidth: true; Layout.fillHeight: true
                drop: 0
                Flickable {
                    anchors.fill: parent; anchors.margins: 3
                    contentHeight: nets.implicitHeight
                    clip: true
                    Column {
                        id: nets
                        width: parent.width
                        Repeater {
                            model: !win.wifi || !Networking.wifiEnabled ? [] : win.wifi.networks.values.slice().sort((a, b) =>
                                (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))
                            Column {
                                id: net
                                required property var modelData
                                readonly property bool open_: modelData.security === WifiSecurityType.Open || modelData.security === WifiSecurityType.Owe
                                property bool failed: false
                                width: nets.width
                                Connections {
                                    target: net.modelData
                                    function onConnectionFailed(reason) { net.failed = true }
                                    function onConnectedChanged() { if (net.modelData.connected) net.failed = false }
                                }
                                NetRow {
                                    glyph: net.modelData.signalStrength > 0.66 ? String.fromCodePoint(0xf0928)
                                         : net.modelData.signalStrength > 0.33 ? String.fromCodePoint(0xf0925) : String.fromCodePoint(0xf091f)
                                    title: net.modelData.name + (net.open_ ? "" : "  ")
                                    note: (net.modelData.connected ? "connected" : net.modelData.state === ConnectionState.Connecting ? "joining…"
                                          : net.failed ? "did not work: wrong password?" : net.modelData.known ? "known" : "")
                                          + "  " + Math.round(net.modelData.signalStrength * 100) + "%"
                                    picked: net.modelData.connected
                                    onChosen: {
                                        const n = net.modelData
                                        if (n.connected) n.disconnect()
                                        else if (n.known || net.open_) n.connect()
                                        else { net.failed = false; win.askFor = n; Qt.callLater(() => psk.forceActiveFocus()) }
                                    }
                                    onRemoved: if (net.modelData.known) net.modelData.forget()
                                }
                                Field {
                                    id: psk
                                    visible: win.askFor === net.modelData
                                    width: parent.width; height: visible ? 34 : 0
                                    secret: true
                                    placeholder: "Password for " + net.modelData.name + ", then Enter"
                                    onEdited: v => { net.modelData.connectWithPsk(v); win.askFor = null }
                                }
                            }
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: nets.implicitHeight === 0
                    text: Networking.wifiEnabled ? "No networks yet" : "Wi-Fi is off"
                    font.family: Theme.uiFont; font.pixelSize: 12
                    color: Theme.muted
                }
            }
            // A network that does not show its name
            Text {
                text: "Hidden network"
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.ink
            }
            RowLayout {
                spacing: 8
                Field { Layout.fillWidth: true; value: win.hiddenName; placeholder: "Its name"; onEdited: v => win.hiddenName = v }
                Field {
                    Layout.fillWidth: true
                    secret: true
                    placeholder: "Password, then Enter"
                    onEdited: v => {
                        const name = win.hiddenName
                        if (name === "") { win.wifiNote = "Type the network's name first"; return }
                        win.wifiNote = "Joining " + name + "…"
                        hidden.command = ["nmcli", "device", "wifi", "connect", name, "password", v, "hidden", "yes"]
                        hidden.running = true
                    }
                }
            }
            Text {
                visible: win.wifiNote !== ""
                text: win.wifiNote
                font.family: Theme.uiFont; font.pixelSize: 11
                color: Theme.muted
            }
        }

        // ---------------- Bluetooth ----------------
        ColumnLayout {
            anchors.fill: parent
            visible: win.tab === 1
            spacing: 10
            RowLayout {
                spacing: 10
                Button {
                    text: win.adapter?.enabled ? "Bluetooth is on" : "Bluetooth is off"
                    fill: win.adapter?.enabled ? Theme.fill(2) : Theme.paper
                    onClicked: if (win.adapter) win.adapter.enabled = !win.adapter.enabled
                }
                Button {
                    visible: win.adapter?.enabled ?? false
                    text: win.adapter?.discoverable ? "Others can see this laptop" : "Hidden from others"
                    onClicked: win.adapter.discoverable = !win.adapter.discoverable
                }
                Item { Layout.fillWidth: true }
            }

            // A device asking for a code
            Box {
                id: pairBox
                Layout.fillWidth: true
                Layout.preferredHeight: visible ? pairCol.implicitHeight + 24 : 0
                visible: BtAgent.request !== null
                fill: Theme.fill(1)
                readonly property var r: BtAgent.request ?? ({})
                readonly property bool typing: r.kind === "pin" || r.kind === "passkey"
                readonly property bool asking: r.kind === "confirm" || r.kind === "authorize"
                function focusAnswer() { if (typing) pinField.forceActiveFocus(); else if (asking) yes.forceActiveFocus() }
                Column {
                    id: pairCol
                    x: 12; y: 12
                    width: parent.width - 24
                    spacing: 8
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: pairBox.r.kind === "confirm" ? (pairBox.r.device + " shows a code. Is it the same?")
                            : pairBox.r.kind === "authorize" ? ("Let " + pairBox.r.device + " pair with this laptop?")
                            : pairBox.typing ? ("Type the code " + pairBox.r.device + " shows, then Enter")
                            : ("Type this on " + pairBox.r.device + ", then Enter on it")
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.ink
                    }
                    Text {
                        visible: (pairBox.r.passkey ?? pairBox.r.code ?? "") !== ""
                        text: (pairBox.r.passkey ?? pairBox.r.code ?? "").split("").join(" ")
                        font.family: Theme.monoFont; font.pixelSize: 30; font.weight: Font.Light
                        color: Theme.ink
                    }
                    Row {
                        spacing: 10
                        visible: pairBox.asking
                        Button { id: yes; text: pairBox.r.kind === "confirm" ? "Yes, the same" : "Allow"; onClicked: BtAgent.answer("yes") }
                        Button { text: pairBox.r.kind === "confirm" ? "No" : "Refuse"; onClicked: BtAgent.answer("no") }
                    }
                    Field {
                        id: pinField
                        visible: pairBox.typing
                        width: 220
                        placeholder: "Code, then Enter"
                        onEdited: v => BtAgent.answer(v)
                    }
                    Button { visible: !pairBox.asking && !pairBox.typing; text: "Done"; onClicked: BtAgent.answer("") }
                }
            }

            Box {
                Layout.fillWidth: true; Layout.fillHeight: true
                drop: 0
                Flickable {
                    anchors.fill: parent; anchors.margins: 3
                    contentHeight: devs.implicitHeight
                    clip: true
                    Column {
                        id: devs
                        width: parent.width
                        readonly property var all: !win.adapter || !win.adapter.enabled ? [] : win.adapter.devices.values
                        readonly property var mine: all.filter(d => d.paired || d.connected)
                            .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
                        readonly property var near: all.filter(d => !d.paired && !d.connected && d.name && d.name !== d.address.replace(/:/g, "-"))
                            .sort((a, b) => a.name.localeCompare(b.name))
                        Text {
                            visible: devs.mine.length > 0
                            leftPadding: 10; topPadding: 6; bottomPadding: 4
                            text: "Your devices · Enter connects or disconnects, Delete forgets"
                            font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
                        }
                        Repeater {
                            model: devs.mine
                            NetRow {
                                required property var modelData
                                glyph: win.glyphOf(modelData)
                                title: modelData.name
                                note: modelData.state === BluetoothDeviceState.Connecting ? "connecting…"
                                    : modelData.connected ? (modelData.batteryAvailable ? "battery " + Math.round(modelData.battery * 100) + "%  · " : "") + "connected"
                                    : "paired"
                                picked: modelData.connected
                                onChosen: modelData.connected ? modelData.disconnect() : modelData.connect()
                                onRemoved: modelData.forget()
                            }
                        }
                        Text {
                            leftPadding: 10; topPadding: 10; bottomPadding: 4
                            text: devs.near.length > 0 ? "Nearby · Enter pairs. Put the device in pairing mode first"
                                : win.adapter?.enabled ? "Looking for devices nearby…" : "Bluetooth is off"
                            font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
                        }
                        Repeater {
                            model: devs.near
                            NetRow {
                                required property var modelData
                                glyph: win.glyphOf(modelData)
                                title: modelData.name
                                note: modelData.pairing ? "pairing…" : "new"
                                onChosen: { modelData.trusted = true; modelData.pair() }
                                Connections {   // a new pairing: connect as soon as it is done
                                    target: modelData
                                    function onPairedChanged() { if (modelData.paired && !modelData.connected) modelData.connect() }
                                }
                            }
                        }
                    }
                }
            }
            Text {
                visible: BtAgent.error !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "Pairing helper: " + BtAgent.error
                font.family: Theme.uiFont; font.pixelSize: 11
                color: Theme.needs
            }
        }
    }

    function glyphOf(d) {
        const i = d.icon ?? ""
        return i.includes("audio") || i.includes("headset") || i.includes("headphone") ? ""
             : i.includes("keyboard") ? "" : i.includes("mouse") ? "" : i.includes("phone") ? ""
             : i.includes("input") ? "" : ""
    }
}
