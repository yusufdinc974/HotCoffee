pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The reading corner's progress, as `hotcoffee read` keeps it in reading.json:
// pages read today against the daily goal, and the books under way.
Singleton {
    id: root
    property var data: ({ books: {}, days: {}, goals: [] })
    readonly property var cfg: Settings.all.read ?? ({})
    readonly property int goal: Math.max(0, cfg.goal ?? 20)
    readonly property string todayKey: Qt.formatDate(new Date(), "yyyy-MM-dd")
    readonly property int today: (data.days ?? {})[todayKey] ?? 0
    readonly property bool goalMet: goal > 0 && today >= goal
    // Books with a page count, read lately and not finished, newest first
    readonly property var underway: Object.keys(data.books ?? {})
        .map(p => Object.assign({ path: p, name: p.split("/").pop().replace(/\.[^.]+$/, "").replace(/ \(AO3 \d+\)$/, "") }, data.books[p]))
        .filter(b => b.pages > 0 && !b.done && b.page > 0)
        .sort((a, b) => (b.updated ?? 0) - (a.updated ?? 0))
    function percent(b) { return b.pages > 0 ? Math.min(100, Math.round(100 * b.page / b.pages)) : 0 }
    function open(path) { Quickshell.execDetached([Theme.riceId, "read", "start", path]) }

    FileView {
        id: file
        path: Theme.stateDir + "/reading.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.data = JSON.parse(file.text()) } catch (e) { retry.restart() } }
        onLoadFailed: root.data = ({ books: {}, days: {}, goals: [] })
    }
    Timer { id: retry; interval: 150; onTriggered: file.reload() }
}
