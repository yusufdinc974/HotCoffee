import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.retro
import qs.agents
import qs.settings.controls

// The wallpaper picker (Super + W): this theme's drawn patterns and its
// pictures as one filmstrip along the bottom of the screen. The desktop stays visible above it, so a click
// shows the picture for real before you decide.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-wallpapers"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property var head: ({})          // about the theme: name, folder, how many are still to download
    property var items: []           // [{ key, name, thumb, from, url, by }]; patterns carry { pattern, desk, own }
    property int sel: 0
    property bool fresh: true        // first listing since opening: pictures appear one by one
    property var incoming: []

    readonly property string cli: Theme.riceId
    readonly property bool busy: (head.fetching ?? false) || fetchProc.running
    readonly property int missing: head.missing ?? 0
    readonly property var picked: items[sel] ?? null
    readonly property int pictures: items.filter(i => !i.pattern).length
    readonly property int minutes: Settings.wallpaperShuffleMinutes
    readonly property var steps: [5, 10, 15, 30, 60, 120, 240]
    property int lastMinutes: 30     // what the switch turns back on to

    function open() {
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        fresh = true
        items = []
        reload()
        shown = true
        keys.forceActiveFocus()
    }
    function close() { shown = false }
    function reload() { if (!lister.running) { incoming = []; lister.running = true } }
    function move(by) {
        if (items.length > 0) sel = Math.max(0, Math.min(items.length - 1, sel + by))
    }
    // Show this picture on the desktop now
    function use(index) {
        const item = items[index ?? sel]
        if (!item) return
        sel = index ?? sel
        head = Object.assign({}, head, { current: item.key })
        setter.exec([cli, "wallpaper", "set", item.key])
    }
    function fetch() {
        if (busy) return
        fetchProc.command = [cli, "wallpaper", "fetch", head.theme ?? ""]
        fetchProc.running = true
        poll.restart()
    }
    function setMinutes(n) {
        if (n > 0) lastMinutes = n
        Settings.set("wallpaper.shuffle_minutes", n)
    }
    function stepMinutes(by) {
        let at = steps.findIndex(s => s >= minutes)
        if (at < 0) at = steps.length - 1
        setMinutes(steps[Math.max(0, Math.min(steps.length - 1, at + by))])
    }
    function tidy(path) { return String(path ?? "").replace(Quickshell.env("HOME"), "~") }
    function titleOf(id) { return String(id ?? "").split("-").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ") }

    IpcHandler {
        target: "wallpapers"
        function toggle(): void { win.shown ? win.close() : win.open() }
        function open(): void   { win.open() }
        function close(): void  { win.close() }
        // For scripts and tests: move, choose and fetch without a keyboard
        function move(by: int): void { win.move(by) }
        function select(index: int): void { win.sel = Math.max(0, Math.min(win.items.length - 1, index)) }
        function activate(): void { win.use() }
        function fetch(): void { win.fetch() }
        function shuffle(): void { shuffler.exec([win.cli, "wallpaper", "shuffle"]) }
        function count(): int { return win.items.length }
    }

    // ---------- the list, asked from the command line tool ----------
    // One line about the theme, then one line per picture as soon as its
    // small copy exists, so a first opening fills in instead of waiting.
    Process {
        id: lister
        command: [win.cli, "wallpaper", "json"]
        stdout: SplitParser {
            onRead: line => {
                let row
                try { row = JSON.parse(line) } catch (e) { return }
                if (row.theme !== undefined) { win.head = row; return }
                win.incoming.push(row)
                if (win.fresh) win.items = win.incoming.slice()
            }
        }
        onExited: {
            win.items = win.incoming.slice()
            if (win.fresh) {
                const at = win.items.findIndex(i => i.key === win.head.current)
                win.sel = at < 0 ? 0 : at
                strip.positionViewAtIndex(win.sel, ListView.Center)
            } else if (win.sel >= win.items.length) win.sel = Math.max(0, win.items.length - 1)
            win.fresh = false
            if (win.busy) poll.restart()
        }
    }
    Process { id: setter }
    Process {
        id: fetchProc
        // The download shows its first picture itself; a full re-apply at the end would only flicker
        environment: ({ HOTCOFFEE_FETCHING: "1" })
        onExited: win.reload()
    }
    // While pictures are arriving, look again every few seconds
    Timer { id: poll; interval: 2500; onTriggered: if (win.shown) win.reload() }

    // Another theme has other pictures
    Connections {
        target: Settings
        function onAllChanged() {
            if (win.shown && (Settings.all.theme ?? "lavender-haze") !== win.head.theme) { win.fresh = true; win.reload() }
        }
    }

    // ---------- shuffle ----------
    Process { id: shuffler; onExited: if (win.shown) win.reload() }
    Timer {
        interval: Math.max(1, win.minutes) * 60000
        running: win.minutes > 0 && !Settings.effectsPaused
        repeat: true
        onTriggered: shuffler.exec([win.cli, "wallpaper", "shuffle"])
    }

    // ---------- the picture ----------
    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Escape) win.close()
            else if (k === Qt.Key_Right || k === Qt.Key_L) win.move(1)
            else if (k === Qt.Key_Left || k === Qt.Key_H) win.move(-1)
            else if (k === Qt.Key_Home) win.sel = 0
            else if (k === Qt.Key_End) win.sel = Math.max(0, win.items.length - 1)
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) { win.use(); win.close() }
            else return
            event.accepted = true
        }
    }

    // Only a light veil: the wallpaper behind is the preview
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.ink, 0.12)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        // only a click outside the card closes (taps on it reach this handler too)
        TapHandler { onTapped: point => { if (!card.contains(card.mapFromItem(parent, point.position.x, point.position.y))) win.close() } }
    }

    Rectangle {
        id: card
        readonly property int pad: 22
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 28 + (win.shown ? 0 : 24)
        width: Math.min(1480, parent.width - 96)
        height: body.height + pad * 2
        color: Theme.paper
        border.width: Theme.line
        border.color: Theme.ink
        Rectangle { z: -1; x: Theme.drop; y: Theme.drop; width: parent.width; height: parent.height; color: Theme.shadow }
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }   // a click on the card is not a click outside

        Column {
            id: body
            x: card.pad; y: card.pad
            width: card.width - card.pad * 2
            spacing: 16

            // Title and the keys that work here
            Item {
                width: parent.width; height: 34
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Rectangle {
                        width: 34; height: 34
                        color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: "\uf03e"
                            font.family: Theme.iconFont; font.pixelSize: 17
                            color: Theme.ink
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wallpapers"
                        font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: (win.head.name ?? "") !== ""
                        height: 26
                        width: poolText.implicitWidth + 22
                        color: Theme.fill(4)
                        Text {
                            id: poolText
                            anchors.centerIn: parent
                            text: (win.head.name ?? "") + "  ·  " + (win.pictures === 1 ? "1 picture" : win.pictures + " pictures") + " and 6 patterns"
                            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: Theme.muted
                        }
                    }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    Hint { keycap: "←  →"; label: "look" }
                    Hint { keycap: "⏎"; label: "use it" }
                    Hint { keycap: "esc"; label: "close" }
                }
            }

            // The filmstrip
            ListView {
                id: strip
                width: parent.width
                height: 168
                visible: win.items.length > 0
                orientation: ListView.Horizontal
                spacing: 14
                clip: true
                model: win.items
                currentIndex: win.sel
                highlightMoveDuration: 220
                highlightRangeMode: ListView.ApplyRange
                preferredHighlightBegin: width * 0.3
                preferredHighlightEnd: width * 0.7
                boundsBehavior: Flickable.StopAtBounds

                delegate: Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool chosen: index === win.sel
                    readonly property bool onDesk: modelData.key === win.head.current
                    width: 272; height: strip.height

                    ClippingRectangle {
                        id: frame
                        anchors.centerIn: parent
                        width: 264; height: 148.5
                        color: Theme.fill(4)
                        border.width: Theme.line; border.color: Theme.ink
                        scale: tile.chosen ? 1.0 : (tileHover.hovered ? 0.96 : 0.92)
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                        // A drawn pattern: the theme's desk colour with the pattern on top
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Theme.line
                            visible: !!tile.modelData.pattern
                            color: tile.modelData.desk ?? Theme.desk
                            Pattern { anchors.fill: parent; pattern: tile.modelData.pattern ?? ({}) }
                        }
                        Image {
                            anchors.fill: parent
                            source: tile.modelData.thumb ? "file://" + tile.modelData.thumb : ""
                            sourceSize: Qt.size(480, 270)      // the small copy; the original is never loaded here
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 220 } }
                        }
                        // No small copy could be made: at least say which file it is
                        Text {
                            anchors.centerIn: parent
                            visible: !tile.modelData.thumb && !tile.modelData.pattern
                            text: tile.modelData.name
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.muted
                        }
                    }
                    // The frame around the one you are looking at: one solid colour
                    Rectangle {
                        anchors.centerIn: parent
                        width: frame.width + 8; height: frame.height + 8
                        color: "transparent"
                        border.width: 2
                        border.color: Theme.ink
                        opacity: tile.chosen ? 1 : 0
                        scale: tile.chosen ? 1 : 0.94
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                    // The one on your desktop right now
                    Rectangle {
                        visible: tile.onDesk
                        x: frame.x + 10 + (1 - frame.scale) * frame.width / 2
                        y: frame.y + 10 + (1 - frame.scale) * frame.height / 2
                        height: 24
                        width: deskText.implicitWidth + 20
                        color: Theme.accent
                        Text {
                            id: deskText
                            anchors.centerIn: parent
                            text: "\uf00c  On your desktop"
                            font.family: Theme.iconFont; font.pixelSize: 11; font.weight: Font.Bold
                            color: Theme.ink
                        }
                    }
                    HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { keys.forceActiveFocus(); win.use(tile.index) } }
                }
            }

            // Nothing downloaded yet
            Item {
                width: parent.width; height: 150
                visible: win.pictures === 0 && (win.busy || win.missing > 0 || (lister.running && win.fresh))
                Row {
                    anchors.centerIn: parent
                    spacing: 22
                    Item {
                        width: 96; height: 96
                        anchors.verticalCenter: parent.verticalCenter
                        Monitor { anchors.centerIn: parent; state_: win.busy ? "working" : "idle"; tint: Theme.accent }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text {
                            text: lister.running && win.fresh ? "Looking for pictures"
                                : win.busy ? "Getting this theme's pictures" : "No pictures here yet"
                            font.family: Theme.uiFont; font.pixelSize: 17; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            text: win.busy ? "They appear here one by one. It takes a minute."
                                : win.missing > 0 ? "This theme comes with " + win.missing + ". Press the button below to download them."
                                : "Drop some pictures into the folder below."
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.muted
                        }
                    }
                }
            }

            // About the picture you are looking at
            Item {
                width: parent.width; height: 20
                visible: win.picked !== null
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    Text {
                        text: win.picked?.name ?? ""
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        // Where it came from, when SOURCES.txt knows
                        readonly property var p: win.picked ?? ({})
                        text: (p.pattern ? "Drawn in " + (win.head.name ?? "the theme") + "'s colours" + (p.own ? ", the theme's own" : "")
                               : p.url ? p.url.replace("https://", "") + (p.by && p.by !== "?" ? "   uploaded by " + p.by : "")
                                     : "Your own picture")
                            + (win.head.auto && p.from !== "auto" ? "   ·   from " + win.titleOf(p.from) : "")
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                }
                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    visible: win.head.auto ?? false
                    text: "Auto theme: the colours follow the picture"
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                    color: Theme.accent
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.outline }

            // Get the rest, add your own, shuffle
            Item {
                width: parent.width
                height: 40

                Row {
                    id: left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 14

                    PillButton {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.missing > 0 && !win.busy
                        primary: true
                        implicitHeight: 36
                        text: win.pictures === 0 ? "Get this theme's pictures  (" + win.missing + ")"
                                                     : "Get the rest  (" + win.missing + " more)"
                        onPressed: win.fetch()
                    }
                    // Progress, in words
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.busy
                        spacing: 10
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10; height: 10
                            color: Theme.working
                            SequentialAnimation on opacity {
                                running: win.busy && win.shown
                                loops: Animation.Infinite
                                NumberAnimation { to: 0.25; duration: 600 }
                                NumberAnimation { to: 1; duration: 600 }
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (win.head.total ?? 0) > 0
                                ? "Getting pictures: " + ((win.head.total ?? 0) - win.missing) + " of " + win.head.total + " are here"
                                : "Getting pictures"
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: "Add your own"
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            text: "Put pictures in " + win.tidy(win.head.folder) + " and they show up here."
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.muted
                        }
                    }
                    PillButton {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 32
                        text: "Open the folder"
                        onPressed: { Quickshell.execDetached([Settings.fileManager, win.head.folder ?? ""]); win.close() }
                    }
                }

                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 12
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: win.minutes > 0 ? "A new one every" : "Change it by itself"
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    // How often: a few sensible steps instead of a number field
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: win.minutes > 0
                        width: 138; height: 34
                        color: Theme.alpha(Theme.text, 0.06)
                        border.width: Theme.line; border.color: Theme.ink
                        Knob { x: 4; sign: "−"; can: win.minutes > win.steps[0]; onPressed: win.stepMinutes(-1) }
                        Text {
                            anchors.centerIn: parent
                            text: win.minutes >= 120 ? (win.minutes / 60) + " hours" : win.minutes === 60 ? "1 hour" : win.minutes + " min"
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Knob { x: parent.width - width - 4; sign: "+"; can: win.minutes < win.steps[win.steps.length - 1]; onPressed: win.stepMinutes(1) }
                    }
                    Toggle {
                        anchors.verticalCenter: parent.verticalCenter
                        on: win.minutes > 0
                        onToggled: on => win.setMinutes(on ? win.lastMinutes : 0)
                    }
                }
            }
        }
    }

    // A key and what it does
    component Hint: Row {
        property string keycap
        property string label
        spacing: 6
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: cap.implicitWidth + 16; height: 24
            color: Theme.fill(4)
            border.width: Theme.line; border.color: Theme.ink
            Text {
                id: cap
                anchors.centerIn: parent
                text: parent.parent.keycap
                font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                color: Theme.text
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.label
            rightPadding: 6
            font.family: Theme.uiFont; font.pixelSize: 12
            color: Theme.muted
        }
    }

    // Round minus and plus
    component Knob: Rectangle {
        id: knob
        property string sign
        property bool can: true
        signal pressed()
        width: 26; height: 26
        anchors.verticalCenter: parent.verticalCenter
        color: !can ? "transparent" : (knobHover.hovered ? Theme.accent : Theme.fill(4))
        opacity: can ? 1 : 0.35
        Behavior on color { ColorAnimation { duration: 120 } }
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -1
            text: knob.sign
            font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
            color: knobHover.hovered && knob.can ? Theme.bg : Theme.text
        }
        HoverHandler { id: knobHover; cursorShape: knob.can ? Qt.PointingHandCursor : Qt.ArrowCursor }
        activeFocusOnTab: true
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { if (knob.can) knob.pressed(); event.accepted = true } }
        FocusRing {}
        TapHandler { enabled: knob.can; onTapped: knob.pressed() }
    }
}
