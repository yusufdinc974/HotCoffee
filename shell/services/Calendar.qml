pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The calendar as `hotcoffee cal refresh` leaves it in calendar.json (khal
// underneath). Today's meetings are quests too.
Singleton {
    id: root
    property var data: ({})
    readonly property var events: data.events ?? []
    readonly property string error: data.error ?? ""
    readonly property bool ready: data.updated !== undefined
    function iso(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    readonly property string todayIso: iso(new Date(clock.now))
    function on(dateIso) { return events.filter(e => e.date === dateIso).sort((a, b) => (a.all_day ? "" : a.start).localeCompare(b.all_day ? "" : b.start)) }
    readonly property var today: on(todayIso)
    function when(e) { return e.all_day ? "all day" : e.start + (e.end ? "–" + e.end : "") }
    function over(e) { return !e.all_day && (e.end_date + " " + e.end) <= Qt.formatDateTime(new Date(clock.now), "yyyy-MM-dd HH:mm") }

    function refresh() { Quickshell.execDetached([Theme.riceId, "cal", "refresh"]) }
    function add(date, start, end, title) {
        const args = [Theme.riceId, "cal", "add", date]
        if (start) args.push(start)
        if (start && end) args.push(end)
        Quickshell.execDetached(args.concat(title.trim().split(/\s+/)))
    }
    function remove(uid) { Quickshell.execDetached([Theme.riceId, "cal", "delete", uid]) }

    QtObject { id: clock; property real now: Date.now() }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: clock.now = Date.now() }
    // every five minutes: new days come into view and finished meetings count
    Timer { interval: 8000; running: true; onTriggered: root.refresh() }
    Timer { interval: 300000; running: true; repeat: true; onTriggered: root.refresh() }

    FileView {
        id: file
        path: Theme.stateDir + "/calendar.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.data = JSON.parse(file.text()) } catch (e) { retry.restart() } }
        onLoadFailed: root.data = ({})
    }
    Timer { id: retry; interval: 150; onTriggered: file.reload() }
}
