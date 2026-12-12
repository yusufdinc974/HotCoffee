import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.services
import qs.retro

// The theme picker (Super + Shift + T): every theme as a little desk along the
// bottom of the screen: its wallpaper, a window in its colours and its bar.
// Arrows look, Enter puts it on, B chooses the bar for that theme (the
// theme's own, light or dark), Esc closes. A click puts it on too.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-themes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property var items: []
    property int sel: 0
    readonly property var picked: items[sel] ?? null
    readonly property var tones: ["theme", "light", "dark"]

    function open() {
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        reload(true)
        shown = true
        keys.forceActiveFocus()
    }
    function close() { shown = false }
    function focusKeys() { keys.forceActiveFocus() }
    function reload(jump) { lister.jump = jump; lister.running = true }
    function move(by) { if (items.length > 0) sel = Math.max(0, Math.min(items.length - 1, sel + by)) }
    function use(index) {
        const item = items[index ?? sel]
        if (!item) return
        sel = index ?? sel
        items = items.map(t => Object.assign({}, t, { current: t.id === item.id }))
        runner.exec([Theme.riceId, "theme", item.id])
    }
    function cycleBar(index) {
        const item = items[index ?? sel]
        if (!item) return
        const next = tones[(tones.indexOf(item.bar_tone ?? "theme") + 1) % tones.length]
        setBar(next, index)
    }
    function setBar(tone, index) {
        const item = items[index ?? sel]
        if (!item) return
        items = items.map(t => t.id === item.id ? Object.assign({}, t, { bar_tone: tone }) : t)
        runner.exec([Theme.riceId, "theme", "bar", tone, item.id])
    }
    // The bar a theme gets with a tone: [background, words]
    function lum(hex) {
        const c = Qt.color(hex)
        return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
    }
    function barOf(t, tone) {
        const paper = t.paper ?? t.surface, ink = t.ink ?? t.text
        const swap = tone !== "theme" && ((tone === "light") !== (lum(paper) >= lum(ink)))
        return swap ? [ink, paper] : [paper, ink]
    }

    IpcHandler {
        target: "themes"
        function toggle(): void { win.shown ? win.close() : win.open() }
        function open(): void   { win.open() }
        function close(): void  { win.close() }
        function move(by: int): void { win.move(by) }
        function activate(): void { win.use() }
        function bar(): void { win.cycleBar() }
    }

    Process {
        id: lister
        property bool jump: false
        command: [Theme.riceId, "theme", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    win.items = JSON.parse(text)
                    if (lister.jump) win.sel = Math.max(0, win.items.findIndex(t => t.current))
                } catch (e) { }
            }
        }
    }
    Process { id: runner; onExited: win.reload(false) }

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
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) win.use()
            else if (k === Qt.Key_B) win.cycleBar()
            else if (k === Qt.Key_W) { win.close(); Quickshell.execDetached([Theme.riceId, "wallpaper", "pick"]) }
            else return
            event.accepted = true
        }
    }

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
        MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }

        Column {
            id: body
            x: card.pad; y: card.pad
            width: card.width - card.pad * 2
            spacing: 16

            Item {
                width: parent.width; height: 34
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Rectangle {
                        width: 34; height: 34
                        color: Theme.accent
                        Text { anchors.centerIn: parent; text: ""; font.family: Theme.iconFont; font.pixelSize: 17; color: Theme.ink }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Themes"
                        font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                        color: Theme.ink
                    }
                }
                Row {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    spacing: 8
                    Hint { keycap: "←  →"; label: "look" }
                    Hint { keycap: "⏎"; label: "put it on" }
                    Hint { keycap: "B"; label: "bar colour" }
                    Hint { keycap: "W"; label: "wallpapers" }
                    Hint { keycap: "esc"; label: "close" }
                }
            }

            ListView {
                id: strip
                width: parent.width
                height: 196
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
                    readonly property var t: modelData
                    readonly property var bar: win.barOf(t, t.bar_tone ?? "theme")
                    width: 272; height: strip.height

                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8
                        scale: tile.chosen ? 1.0 : (tileHover.hovered ? 0.96 : 0.92)
                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                        // The little desk
                        ClippingRectangle {
                            id: frame
                            width: 264; height: 148.5
                            color: tile.t.desk ?? tile.t.bg
                            border.width: tile.chosen ? 3 : Theme.line
                            border.color: Theme.ink
                            // The drawn pattern, when that is what is behind the windows
                            Pattern { anchors.fill: parent; visible: !tile.t.thumb; pattern: tile.t.pattern ?? ({}) }
                            Image {
                                anchors.fill: parent
                                source: tile.t.thumb ? "file://" + tile.t.thumb : ""
                                sourceSize: Qt.size(480, 270)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                            }
                            // Its bar
                            Rectangle {
                                width: parent.width; height: 14
                                color: tile.bar[0]
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: tile.bar[1] }
                                Row {
                                    x: 6; anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Repeater { model: 5; Rectangle { width: 5; height: 5; color: index === 0 ? tile.bar[1] : "transparent"; border.width: 1; border.color: tile.bar[1] } }
                                }
                                Text {
                                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                    text: "12:30"; font.family: Theme.monoFont; font.pixelSize: 8; color: tile.bar[1]
                                }
                            }
                            // A window in its colours
                            Rectangle {
                                x: 26; y: 34; width: 132; height: 88
                                color: tile.t.shadow ?? tile.t.ink
                                Rectangle {
                                    x: -3; y: -3; width: parent.width; height: parent.height
                                    color: tile.t.paper ?? tile.t.surface
                                    border.width: 1; border.color: tile.t.ink ?? tile.t.text
                                    Rectangle {
                                        x: 1; y: 1; width: parent.width - 2; height: 12
                                        color: tile.t.title ?? tile.t.accent
                                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: tile.t.ink ?? tile.t.text }
                                    }
                                    Column {
                                        x: 8; y: 20
                                        spacing: 5
                                        Repeater {
                                            model: [tile.t.accent, tile.t.working, tile.t.needs, tile.t.done]
                                            Row {
                                                required property var modelData
                                                required property int index
                                                spacing: 5
                                                Rectangle { width: 10; height: 10; color: parent.modelData; border.width: 1; border.color: tile.t.ink ?? tile.t.text }
                                                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 70 - parent.index * 12; height: 3; color: tile.t.ink ?? tile.t.text; opacity: 0.6 }
                                            }
                                        }
                                    }
                                }
                            }
                            // The one you are using
                            Rectangle {
                                visible: tile.t.current
                                anchors { right: parent.right; bottom: parent.bottom; margins: 8 }
                                height: 22; width: onText.implicitWidth + 16
                                color: Theme.accent
                                border.width: Theme.line; border.color: Theme.ink
                                Text { id: onText; anchors.centerIn: parent; text: "  In use"; font.family: Theme.iconFont; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.ink }
                            }
                        }
                        Row {
                            spacing: 8
                            Text {
                                text: tile.t.name
                                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: tile.chosen ? Font.Bold : Font.DemiBold
                                color: Theme.ink
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: (tile.t.mode === "light" ? "light" : "dark") + "  ·  "
                                    + (tile.t.pictures === 1 ? "1 picture" : tile.t.pictures + " pictures")
                                    + ((tile.t.bar_tone ?? "theme") !== "theme" ? "  ·  " + tile.t.bar_tone + " bar" : "")
                                font.family: Theme.uiFont; font.pixelSize: 11
                                color: Theme.muted
                            }
                        }
                    }
                    HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { win.focusKeys(); win.use(tile.index) } }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.ink; opacity: 0.4 }

            // The bar for the theme you are looking at
            Row {
                spacing: 12
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Bar for " + (win.picked?.name ?? "") + ":"
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                    color: Theme.ink
                }
                Repeater {
                    model: [{ tone: "theme", label: "The theme's own" }, { tone: "light", label: "Light" }, { tone: "dark", label: "Dark" }]
                    Rectangle {
                        required property var modelData
                        readonly property bool on: (win.picked?.bar_tone ?? "theme") === modelData.tone
                        readonly property var c: win.picked ? win.barOf(win.picked, modelData.tone) : [Theme.paper, Theme.ink]
                        anchors.verticalCenter: parent.verticalCenter
                        width: toneRow.implicitWidth + 20; height: 30
                        color: on ? Theme.ink : Theme.paper
                        border.width: Theme.line; border.color: Theme.ink
                        Row {
                            id: toneRow
                            anchors.centerIn: parent
                            spacing: 8
                            Rectangle {   // a tiny bar in those colours
                                anchors.verticalCenter: parent.verticalCenter
                                width: 26; height: 12
                                color: parent.parent.c[0]
                                border.width: 1; border.color: parent.parent.c[1]
                                Rectangle { x: 4; y: 4; width: 4; height: 4; color: parent.parent.parent.c[1] }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: parent.parent.modelData.label
                                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: parent.parent.on ? Theme.paper : Theme.ink
                            }
                        }
                        activeFocusOnTab: true
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { win.setBar(modelData.tone); event.accepted = true }
                        }
                        FocusRing {}
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { win.setBar(parent.modelData.tone); win.focusKeys() } }
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "B switches between them"
                    font.family: Theme.uiFont; font.pixelSize: 12
                    color: Theme.muted
                }
            }
        }
    }

    component Hint: Row {
        property string keycap
        property string label
        spacing: 6
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: cap.implicitWidth + 16; height: 24
            color: Theme.fill(4)
            border.width: Theme.line; border.color: Theme.ink
            Text { id: cap; anchors.centerIn: parent; text: parent.parent.keycap; font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.ink }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: parent.label; rightPadding: 6; font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted }
    }
}
