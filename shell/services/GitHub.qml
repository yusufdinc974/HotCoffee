pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// GitHub as `hotcoffee github sync` leaves it in github.json: you, your
// contribution streak, your repositories ("worlds") and the open things that
// wait on you (quests). Read-only: the sync goes through the signed-in gh.
Singleton {
    id: root
    readonly property bool on: Settings.github
    property var data: ({})
    readonly property bool ready: on && (data.login ?? "") !== ""
    readonly property string login: data.login ?? ""
    readonly property string name: data.name ?? ""
    readonly property string avatar: data.avatar ? "file://" + data.avatar : ""
    readonly property int streak: data.streak ?? 0
    readonly property int contributions: data.contributions ?? 0
    readonly property var days: data.days ?? []
    readonly property var worlds: data.worlds ?? []
    readonly property var quests: on ? (data.quests ?? []) : []
    readonly property string error: data.error ?? ""

    function sync() { if (on) Quickshell.execDetached([Theme.riceId, "github", "sync"]) }
    function open(url) { Qt.openUrlExternally(url) }
    function kindWord(kind) { return kind === "review" ? "review" : kind === "pr" ? "your PR" : "assigned" }
    function ago(iso) {
        const s = (Date.now() - Date.parse(iso)) / 1000
        return s < 3600 ? Math.max(1, Math.round(s / 60)) + "m" : s < 86400 ? Math.round(s / 3600) + "h" : Math.round(s / 86400) + "d"
    }

    // Every ten minutes, and soon after the desktop starts
    Timer { interval: 25000; running: root.on; onTriggered: root.sync() }
    Timer { interval: 600000; running: root.on; repeat: true; onTriggered: root.sync() }

    FileView {
        id: file
        path: Theme.stateDir + "/github.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.data = JSON.parse(file.text()) } catch (e) { retry.restart() } }
        onLoadFailed: root.data = ({})
    }
    Timer { id: retry; interval: 150; onTriggered: file.reload() }
}
