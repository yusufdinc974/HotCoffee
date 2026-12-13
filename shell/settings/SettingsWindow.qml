import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.agents
import qs.retro

// The settings window (Super + comma): a friendly face for settings.json.
// Nothing is kept here: every control writes to the file and reads it back.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property string page: "theme"
    readonly property var pages: [themePage, barPage, agentsPage, windowsPage, musicPage, focusPage, readingPage, gamesPage, capturePage, systemPage, batteryPage, lockPage, backupPage, keyboardPage, aboutPage]
    readonly property var current: pages.find(p => p.name === page) ?? themePage

    function go(name) { if (pages.some(p => p.name === name)) page = name }
    function step(by) {
        const i = (pages.indexOf(current) + by + pages.length) % pages.length
        const navHasFocus = navRep.itemAt(pages.indexOf(current))?.activeFocus
        if (navHasFocus) navRep.itemAt(i).forceActiveFocus()   // move focus first: the old entry then leaves the Tab order cleanly
        page = pages[i].name
    }
    function focusNav() { navRep.itemAt(pages.indexOf(current)).forceActiveFocus() }

    // Arrows inside a page move to the nearest control in that direction, like on a map.
    // A control that uses an arrow itself (a slider, a switch) keeps it; Left with
    // nothing further left goes back to the page list.
    function focused() { return card.Window.activeFocusItem }
    function inPage(item) { for (let p = item; p; p = p.parent) if (p === current) return true; return false }
    function pageItems() {
        const out = []
        for (let i = current.nextItemInFocusChain(true), n = 0; i && n < 400 && inPage(i); i = i.nextItemInFocusChain(true), n++)
            if (i.visible && i.width > 0 && !out.includes(i)) out.push(i)
        return out
    }
    function box(item) { const p = item.mapToItem(card, 0, 0); return { x: p.x, y: p.y, w: item.width, h: item.height, cx: p.x + item.width / 2, cy: p.y + item.height / 2 } }
    function spatial(dir) {
        const from = focused()
        const items = pageItems()
        if (!from || items.length === 0) return false
        if (!inPage(from)) {                     // on the Reset button: Down goes into the page
            if (dir !== "down") return false
            items[0].forceActiveFocus(); return true
        }
        const a = box(from)
        let best = null, bestScore = Infinity
        for (const item of items) {
            if (item === from) continue
            const b = box(item)
            const sameRow = b.y < a.y + a.h && b.y + b.h > a.y
            let score
            if (dir === "left" && sameRow && b.cx < a.cx - 1) score = a.cx - b.cx
            else if (dir === "right" && sameRow && b.cx > a.cx + 1) score = b.cx - a.cx
            else if (dir === "up" && b.cy < a.cy - 1 && !sameRow) score = (a.cy - b.cy) + 2 * Math.abs(a.cx - b.cx)
            else if (dir === "down" && b.cy > a.cy + 1 && !sameRow) score = (b.cy - a.cy) + 2 * Math.abs(a.cx - b.cx)
            else continue
            if (score < bestScore) { bestScore = score; best = item }
        }
        if (best) best.forceActiveFocus()
        return best !== null
    }
    // the first control of the open page (after its Reset button), once the page is laid out
    function enterPage() { Qt.callLater(() => {
        for (let i = current.nextItemInFocusChain(true), n = 0; i && n < 200; i = i.nextItemInFocusChain(true), n++) {
            for (let p = i.parent; p; p = p.parent) if (p === current) { i.forceActiveFocus(); return }
        }
        focusNav()
    }) }
    onShownChanged: if (shown) { Prefs.refresh(); focusNav() }
    Component.onCompleted: Prefs.refresh()   // so the theme cards are there the first time it opens

    IpcHandler {
        target: "settings"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function page(name: string): void { win.go(name); win.shown = true }
        // For tests: the same path a control takes, and the reset button.
        function set(key: string, value: string): void {
            let parsed = value
            try { parsed = JSON.parse(value) } catch (e) {}
            Prefs.set(key, parsed)
        }
        function reset(): void { Prefs.reset(win.current.keys) }
        function list(open: bool): void { keyboardPage.listOpen = open }
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.6)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        // A click outside the window closes it. Clicks on the window reach this handler
        // too (Qt hands taps to handlers below), so only a point outside the card counts.
        TapHandler {
            onTapped: point => {
                const p = card.mapFromItem(backdrop, point.position.x, point.position.y)
                if (!card.contains(p)) win.shown = false
            }
        }
    }

    Window {
        id: card
        anchors.centerIn: parent
        width: Math.min(1000, parent.width - 80)
        height: Math.min(680, parent.height - 80)
        title: "Settings"
        fill: Theme.paper
        padding: 0
        onClosed: win.shown = false
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

        focus: true
        Keys.onEscapePressed: win.shown = false
        arrowKeys: false   // the page list and pages move with arrows here (see spatial)
        Keys.onUpPressed: event => { if (card.activeFocus) { win.step(-1); win.focusNav() } else if (!win.spatial("up")) event.accepted = false }
        Keys.onDownPressed: event => { if (card.activeFocus) { win.step(1); win.focusNav() } else if (!win.spatial("down")) event.accepted = false }
        Keys.onRightPressed: event => { if (!win.spatial("right")) event.accepted = false }
        Keys.onLeftPressed: event => {
            if (win.spatial("left")) return
            if (!card.activeFocus) win.focusNav()      // nothing further left: back to the page list
            else event.accepted = false
        }
        onTabKey: by => { win.step(by); win.focusNav() }
        // A click on the card must not close the window; it also leaves a text field.
        MouseArea { anchors.fill: parent; onPressed: card.forceActiveFocus() }

        // Left: the sections
        Rectangle {
            id: nav
            x: 0; y: 0
            width: 212; height: parent.height
            color: Theme.fill(3)
            Rectangle { anchors.right: parent.right; width: Theme.line; height: parent.height; color: Theme.ink }

            Text {
                x: 20; y: 16
                text: "Settings"
                font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                color: Theme.ink
            }
            Column {
                x: 10; y: 56
                width: parent.width - 20
                spacing: 2
                Repeater {
                    id: navRep
                    model: win.pages
                    Rectangle {
                        id: item
                        required property var modelData
                        readonly property bool on: win.current === modelData
                        width: parent.width; height: 34
                        color: on ? Theme.ink : (hover.hovered ? Theme.alpha(Theme.ink, 0.1) : "transparent")
                        Behavior on color { ColorAnimation { duration: 160 } }
                        Text {
                            x: 14; width: 20
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: item.modelData.icon
                            font.family: Theme.iconFont; font.pixelSize: 15
                            color: item.on ? Theme.paper : Theme.ink
                        }
                        Text {
                            x: 46
                            anchors.verticalCenter: parent.verticalCenter
                            text: item.modelData.title
                            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                            color: item.on ? Theme.paper : Theme.ink
                        }
                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        // A tab list: Tab stops only on the open page's entry, then goes into the page.
                        // Up / Down change the page, Enter, Space or Right go into it.
                        activeFocusOnTab: item.on
                        Keys.onPressed: event => {
                            const k = event.key
                            if (k === Qt.Key_Up || k === Qt.Key_Down) {
                                win.step(k === Qt.Key_Up ? -1 : 1); win.focusNav()
                            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space || k === Qt.Key_Right) {
                                win.page = item.modelData.name; win.enterPage()
                            } else return
                            event.accepted = true
                        }
                        FocusRing {}
                        TapHandler { onTapped: { win.page = item.modelData.name; win.focusNav() } }
                    }
                }
            }
            Text {
                x: 20
                anchors.bottom: parent.bottom; anchors.bottomMargin: 18
                width: parent.width - 40
                text: "Saved as you go.\nEsc closes."
                font.family: Theme.uiFont; font.pixelSize: 12
                lineHeight: 1.25
                color: Theme.muted
            }
        }

        // Right: the page's name, then the page
        Item {
            id: main
            x: nav.x + nav.width + 22
            y: 26
            width: parent.width - x - 26
            height: parent.height - y - 18

            Column {
                id: heading
                width: parent.width - reset.width - 20
                spacing: 3
                Text {
                    text: win.current.title
                    font.family: Theme.uiFont; font.pixelSize: 26; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    width: parent.width
                    text: win.current.blurb
                    font.family: Theme.uiFont; font.pixelSize: 13
                    color: Theme.muted
                    elide: Text.ElideRight
                }
            }
            PillButton {
                id: reset
                anchors.right: parent.right
                y: 4
                implicitHeight: 34
                visible: win.current.keys.length > 0
                text: "Reset this page"
                onPressed: Prefs.reset(win.current.keys)
            }

            Item {
                y: 70
                width: parent.width
                height: parent.height - y
                ThemePage    { id: themePage;    active: win.current === themePage }
                BarPage      { id: barPage;      active: win.current === barPage }
                AgentsPage   { id: agentsPage;   active: win.current === agentsPage }
                WindowsPage  { id: windowsPage;  active: win.current === windowsPage }
                MusicPage    { id: musicPage;    active: win.current === musicPage }
                FocusPage    { id: focusPage;    active: win.current === focusPage }
                ReadingPage  { id: readingPage;  active: win.current === readingPage }
                GamesPage    { id: gamesPage;    active: win.current === gamesPage }
                CapturePage  { id: capturePage;  active: win.current === capturePage }
                SystemPage   { id: systemPage;   active: win.current === systemPage }
                BatteryPage  { id: batteryPage;  active: win.current === batteryPage }
                LockPage     { id: lockPage;     active: win.current === lockPage }
                BackupPage   { id: backupPage;   active: win.current === backupPage }
                KeyboardPage { id: keyboardPage; active: win.current === keyboardPage }
                AboutPage    { id: aboutPage;    active: win.current === aboutPage }
            }
        }
    }
}
