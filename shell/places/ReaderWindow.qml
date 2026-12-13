import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// HotCoffee's own reader, in the theme's colours: comics and manga (cbz, cbr)
// a page at a time, and AO3 works (saved as HTML) as text you scroll. Where
// you are is kept, and pages read count towards the daily reading goal.
//   Comics: Right / Space next page, Left back (swapped for manga, R), F fit
//   width or page, Home / End.   Text: Up / Down scroll, Space / PgDn a
//   screen, Left / Right chapter, + / - text size.   Esc closes.
FloatingWindow {
    id: win
    title: "HotCoffee Reader"
    implicitWidth: 1000; implicitHeight: 820
    minimumSize: Qt.size(640, 480)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property var book: null                   // what `hotcoffee read open` said
    property int page: 0                      // comics: the page shown (0-based)
    property int chapter: 0                   // text: the chapter shown
    property bool fitWidth: false
    property bool rtl: false
    property int textSize: Math.max(12, Math.min(30, (Settings.all.read ?? {}).text_size ?? 17))
    readonly property string fontName: ({ serif: "serif", sans: Theme.uiFont, mono: Theme.monoFont })[(Settings.all.read ?? {}).font ?? "serif"] ?? "serif"
    readonly property bool comic: book !== null && book.kind === "comic"
    readonly property bool text: book !== null && book.kind === "text"
    readonly property var chapters: text ? book.chapters : []
    readonly property var current: chapters.length ? chapters[Math.min(chapter, chapters.length - 1)] : null

    IpcHandler {
        target: "reader"
        function openFile(path: string): void { win.load(path) }
        function close(): void { win.shown = false }
    }
    function load(path) {
        report()
        book = null
        opener.command = [Settings.riceId, "read", "open", path]
        opener.running = true
        shown = true
    }
    Process {
        id: opener
        stdout: StdioCollector {
            onStreamFinished: {
                let b = null
                try { b = JSON.parse(text) } catch (e) { return }
                win.rtl = b.rtl
                win.book = b
                win.resume(b.page)
                Qt.callLater(() => frame.forceActiveFocus())
            }
        }
    }
    onVisibleChanged: if (!visible) report()

    // ---------- where you are ----------
    readonly property int pages: book ? book.pages : 0
    // a "page" of text is 1800 letters (hub/reading.py TEXT_PAGE)
    function textPos() {
        if (!current) return 0
        const range = Math.max(1, flick.contentHeight - flick.height)
        const f = flick.contentHeight <= flick.height ? 1 : Math.max(0, Math.min(1, flick.contentY / range))
        return current.start + f * current.length
    }
    readonly property int pageNow: comic ? page + 1
        : text ? Math.max(1, Math.min(pages, (atEnd ? pages : Math.ceil(textPos() / 1800)))) : 0
    property bool atEnd: false
    function resume(saved) {
        if (comic) { page = Math.max(0, Math.min(pages - 1, saved - 1)); return }
        const pos = Math.max(0, (saved - 1) * 1800)
        let i = 0
        while (i < chapters.length - 1 && chapters[i + 1].start <= pos) i++
        chapter = i
        Qt.callLater(() => {
            const c = chapters[i]
            const f = c && c.length > 0 ? (pos - c.start) / c.length : 0
            flick.contentY = Math.max(0, f * Math.max(0, flick.contentHeight - flick.height))
        })
    }
    Timer { id: saver; interval: 1500; onTriggered: win.report() }
    property int reported: -1
    function report() {
        if (!book || pageNow <= 0 || pageNow === reported) return
        reported = pageNow
        Quickshell.execDetached([Settings.riceId, "read", "progress", book.path, String(pageNow), String(pages)])
    }
    onPageNowChanged: saver.restart()

    // ---------- moving ----------
    function turn(by) {
        if (comic) {
            page = Math.max(0, Math.min(pages - 1, page + by))
            pic.y = 0
        }
    }
    function scroll(by) {
        const max = Math.max(0, flick.contentHeight - flick.height)
        if (by > 0 && flick.contentY >= max - 1) {               // at the bottom: on to the next chapter
            if (chapter < chapters.length - 1) goChapter(1)
            else { atEnd = true; saver.restart() }
            return
        }
        if (by < 0 && flick.contentY <= 0 && chapter > 0) { goChapter(-1); Qt.callLater(() => flick.contentY = Math.max(0, flick.contentHeight - flick.height)); return }
        flick.contentY = Math.max(0, Math.min(max, flick.contentY + by))
    }
    function goChapter(by) {
        const next = Math.max(0, Math.min(chapters.length - 1, chapter + by))
        if (next === chapter) return
        chapter = next; atEnd = false
        flick.contentY = 0
    }
    function setSize(by) {
        textSize = Math.max(12, Math.min(30, textSize + by))
        Settings.set("read.text_size", textSize)
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        padding: 0
        title: !win.book ? "Reader" : win.book.title + (win.comic ? "   ·   page " + (win.page + 1) + " of " + win.pages
               : win.current && win.current.title ? "   ·   " + win.current.title : "")
        titleFill: Theme.fill(1)
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        Item {
            anchors.fill: parent

            // ---------- a comic page ----------
            Flickable {
                id: pageView
                visible: win.comic
                anchors.fill: parent; anchors.bottomMargin: 30
                contentWidth: width; contentHeight: Math.max(height, pic.height)
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Image {
                    id: pic
                    width: win.fitWidth ? pageView.width : pageView.width
                    height: win.fitWidth ? (implicitWidth > 0 ? pageView.width * implicitHeight / implicitWidth : pageView.height) : pageView.height
                    fillMode: Image.PreserveAspectFit
                    source: win.comic && win.book.images.length ? "file://" + win.book.images[win.page] : ""
                    asynchronous: true
                    cache: false
                }
                Image {   // the next page, loaded ahead so turning is instant
                    visible: false
                    source: win.comic && win.page + 1 < win.pages ? "file://" + win.book.images[win.page + 1] : ""
                    asynchronous: true
                }
            }

            // ---------- text ----------
            Flickable {
                id: flick
                visible: win.text
                anchors.fill: parent; anchors.bottomMargin: 30
                contentHeight: column.implicitHeight + 80
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                onContentYChanged: if (win.text) saver.restart()
                Column {
                    id: column
                    width: Math.min(flick.width - 80, win.textSize * 42)
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 40
                    spacing: 18
                    Text {
                        width: parent.width
                        visible: text !== ""
                        text: win.current ? win.current.title : ""
                        wrapMode: Text.WordWrap
                        font.family: win.fontName; font.pixelSize: win.textSize + 8; font.weight: Font.Bold
                        color: Theme.ink
                    }
                    Text {
                        width: parent.width
                        text: win.current ? win.current.html : ""
                        textFormat: Text.RichText
                        wrapMode: Text.WordWrap
                        lineHeight: 1.35
                        font.family: win.fontName; font.pixelSize: win.textSize
                        color: Theme.ink
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: win.chapter < win.chapters.length - 1 ? "Space or Right: the next chapter" : "The end"
                        font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: win.book === null
                text: "Opening…"
                font.family: Theme.uiFont; font.pixelSize: 14; color: Theme.muted
            }

            // ---------- the strip at the bottom: how far, and the keys ----------
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width; height: 30
                color: Theme.titleFill
                Rectangle { width: parent.width; height: Theme.line; color: Theme.ink }
                Rectangle {   // progress through the whole book
                    y: Theme.line; height: 4
                    width: parent.width * (win.pages > 0 ? win.pageNow / win.pages : 0)
                    color: Theme.ink
                }
                Text {
                    x: 12; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2
                    text: win.comic ? (win.rtl ? "Left next · Right back" : "Right next · Left back") + " · F " + (win.fitWidth ? "whole page" : "fit width") + " · R " + (win.rtl ? "left to right" : "manga order")
                        : win.text ? "Space a screen · Right next chapter · + / - size · chapter " + (win.chapter + 1) + " of " + win.chapters.length : ""
                    font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.ink
                }
                Text {
                    anchors.right: parent.right; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 2
                    text: win.pages > 0 ? Math.round(100 * win.pageNow / win.pages) + "%  ·  today " + Reading.today + (Reading.goal > 0 ? " / " + Reading.goal : "") + " pages" : ""
                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink
                }
            }
        }

        Keys.onPressed: event => {
            const k = event.key
            const ctrl = event.modifiers & Qt.ControlModifier
            if (win.comic) {
                const fwd = win.rtl ? Qt.Key_Left : Qt.Key_Right, back = win.rtl ? Qt.Key_Right : Qt.Key_Left
                if (k === fwd || k === Qt.Key_Space || k === Qt.Key_PageDown) win.turn(1)
                else if (k === back || k === Qt.Key_Backspace || k === Qt.Key_PageUp) win.turn(-1)
                else if (k === Qt.Key_Home) win.page = 0
                else if (k === Qt.Key_End) win.page = win.pages - 1
                else if (k === Qt.Key_F) win.fitWidth = !win.fitWidth
                else if (k === Qt.Key_R) win.rtl = !win.rtl
                else if (k === Qt.Key_Down) pageView.contentY = Math.min(Math.max(0, pageView.contentHeight - pageView.height), pageView.contentY + 80)
                else if (k === Qt.Key_Up) pageView.contentY = Math.max(0, pageView.contentY - 80)
                else return
            } else if (win.text) {
                if (k === Qt.Key_Down) win.scroll(70)
                else if (k === Qt.Key_Up) win.scroll(-70)
                else if (k === Qt.Key_Space || k === Qt.Key_PageDown) win.scroll(flick.height - 60)
                else if (k === Qt.Key_PageUp) win.scroll(-(flick.height - 60))
                else if (k === Qt.Key_Right) win.goChapter(1)
                else if (k === Qt.Key_Left) win.goChapter(-1)
                else if (k === Qt.Key_Home) flick.contentY = 0
                else if (k === Qt.Key_End) flick.contentY = Math.max(0, flick.contentHeight - flick.height)
                else if (k === Qt.Key_Plus || k === Qt.Key_Equal) win.setSize(1)
                else if (k === Qt.Key_Minus) win.setSize(-1)
                else return
            } else return
            event.accepted = true
        }
        // The window's own arrow moving would take Up / Down / Left / Right: this one has no controls
        arrowKeys: false
        Keys.onUpPressed: event => { event.accepted = false }
        Keys.onDownPressed: event => { event.accepted = false }
        Keys.onLeftPressed: event => { event.accepted = false }
        Keys.onRightPressed: event => { event.accepted = false }
    }
}
