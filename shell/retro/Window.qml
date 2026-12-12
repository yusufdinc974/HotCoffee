import QtQuick
import QtQuick.Layouts
import qs.services

// A retro window: a title bar with ruled stripes and two little boxes, an
// optional row of tabs under it, then the content. Everything that opens
// on the desktop (Party, Quest log, Menu, ...) is drawn in one of these.
Box {
    id: win
    property string title
    property color titleFill: Theme.titleFill
    property var tabs: []                 // words shown under the title bar
    property int tab: 0                   // the one that is picked
    property int padding: 10
    property bool closable: true
    property bool escCloses: true          // false: the window handles Esc itself
    property bool framed: true            // false inside a real window: Hyprland draws its outline and shadow
    signal closed()
    signal tabPicked(int index)
    signal tabKey(int by)                 // Ctrl + Tab in a window with its own pages (no tab row)
    signal titleDragged()                 // a press on the title bar: a real window starts moving
    default property alias content: body.data
    readonly property int titleHeight: 22

    // Keys for every window: Ctrl + Tab (or Ctrl + PgDn) to the next tab, Ctrl + Shift + Tab
    // (or Ctrl + PgUp) back, Esc closes. Tab moves between the controls inside.
    focus: true
    function pickTab(i) {
        if (tabs.length === 0) return
        tab = (i + tabs.length) % tabs.length
        tabPicked(tab)
    }
    // Arrows: in the tab row Left / Right pick a tab and Down goes in. Inside, the arrows
    // move to the nearest control in that direction (a control that uses an arrow itself
    // keeps it), and Up with nothing above goes back to the tabs.
    function focusTabs() { if (tabs.length > 0) tabRow.forceActiveFocus(); else enterContent() }
    function inBody(item) { for (let p = item; p; p = p.parent) if (p === body) return true; return false }
    function contentItems() {
        const out = []
        let i = body.nextItemInFocusChain(true)
        for (let n = 0; i && n < 600; i = i.nextItemInFocusChain(true), n++) {
            if (!inBody(i)) { if (out.length > 0) break; else continue }
            if (i.visible && i.width > 0 && i.activeFocusOnTab && !out.includes(i)) out.push(i)
        }
        return out
    }
    function enterContent() { const items = contentItems(); if (items.length > 0) items[0].forceActiveFocus() }
    function box(item) { const p = item.mapToItem(win, 0, 0); return { y: p.y, h: item.height, cx: p.x + item.width / 2, cy: p.y + item.height / 2 } }
    function arrow(dir) {
        const items = contentItems()
        const from = items.find(i => i.activeFocus)
        if (!from) {                               // on the content itself: the first control
            if (items.length === 0) return false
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
            else if (dir === "up" && !sameRow && b.cy < a.cy - 1) score = (a.cy - b.cy) + 2 * Math.abs(a.cx - b.cx)
            else if (dir === "down" && !sameRow && b.cy > a.cy + 1) score = (b.cy - a.cy) + 2 * Math.abs(a.cx - b.cx)
            else continue
            if (score < bestScore) { bestScore = score; best = item }
        }
        if (best) { best.forceActiveFocus(); return true }
        if (dir === "up" && tabs.length > 0) { tabRow.forceActiveFocus(); return true }
        return false
    }
    // A window that moves with the arrows itself (Settings) sets this false. Its own
    // Keys.on...Pressed handlers would otherwise run as well as these: two steps a press.
    property bool arrowKeys: true
    Keys.onUpPressed: event => { if (arrowKeys && !arrow("up")) event.accepted = false }
    Keys.onDownPressed: event => { if (arrowKeys && !arrow("down")) event.accepted = false }
    Keys.onLeftPressed: event => { if (arrowKeys && !arrow("left")) event.accepted = false }
    Keys.onRightPressed: event => { if (arrowKeys && !arrow("right")) event.accepted = false }

    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier
        const next = ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_PageDown)
        const back = ctrl && (event.key === Qt.Key_Backtab || event.key === Qt.Key_PageUp)
        if ((next || back) && tabs.length > 0) pickTab(tab + (next ? 1 : -1))
        else if (next || back) tabKey(next ? 1 : -1)
        else if (event.key === Qt.Key_Escape && closable && escCloses) closed()
        else return
        event.accepted = true
    }

    fill: Theme.fill(0)
    outline: framed ? Theme.line : 0
    drop: framed ? Theme.drop : 0

    // Title bar
    Rectangle {
        id: bar
        x: win.outline; y: win.outline
        width: win.width - win.outline * 2; height: win.titleHeight
        color: win.titleFill
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
        DragHandler { target: null; onActiveChanged: if (active) win.titleDragged() }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 7; anchors.rightMargin: 7; anchors.bottomMargin: Theme.line
            spacing: 8
            Rectangle {   // close box
                implicitWidth: 11; implicitHeight: 11
                color: closeHover.hovered && win.closable ? Theme.ink : Theme.paper
                border.width: Theme.line; border.color: Theme.ink
                HoverHandler { id: closeHover; cursorShape: win.closable ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { enabled: win.closable; onTapped: win.closed() }
            }
            Stripes { Layout.fillWidth: true }
            Text {
                text: win.title
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.ink
            }
            Stripes { Layout.fillWidth: true }
            Rectangle {   // zoom box, drawn only
                implicitWidth: 11; implicitHeight: 11
                color: Theme.paper
                border.width: Theme.line; border.color: Theme.ink
                Rectangle { x: 1; y: 1; width: 5; height: 5; color: "transparent"; border.width: Theme.line; border.color: Theme.ink }
            }
        }
    }

    // Tabs
    Rectangle {
        id: tabRow
        visible: win.tabs.length > 0
        x: win.outline; y: bar.y + bar.height
        width: win.width - win.outline * 2; height: visible ? 22 : 0
        color: Theme.paper
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
        // The tab row takes the keys as one control: Left / Right pick, Down or Enter go in.
        activeFocusOnTab: visible
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Left || k === Qt.Key_Right) win.pickTab(win.tab + (k === Qt.Key_Left ? -1 : 1))
            else if (k === Qt.Key_Down || k === Qt.Key_Return || k === Qt.Key_Enter) win.enterContent()
            else return
            event.accepted = true
        }
        FocusRing { gap: 1 }
        Row {
            x: 8; height: parent.height - Theme.line
            spacing: 6
            Repeater {
                model: win.tabs
                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool on: index === win.tab
                    anchors.verticalCenter: parent.verticalCenter
                    width: word.implicitWidth + 12; height: 16
                    color: on ? Theme.ink : "transparent"
                    Text {
                        id: word
                        anchors.centerIn: parent
                        text: parent.modelData
                        font.family: Theme.uiFont; font.pixelSize: 12
                        font.weight: parent.on ? Font.DemiBold : Font.Normal
                        color: parent.on ? Theme.paper : Theme.ink
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { win.tab = parent.index; win.tabPicked(parent.index) } }
                }
            }
        }
    }

    Item {
        id: body
        x: win.outline + win.padding
        y: tabRow.y + tabRow.height + win.padding
        width: win.width - (win.outline + win.padding) * 2
        height: win.height - y - win.outline - win.padding
        clip: true
    }
}
