pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The game layer as the CLI keeps it in game.json: XP, level and title,
// streak, badges, the event log and your quests. Only read here; changes go
// through `hotcoffee quest ...` so the XP rules live in one place.
Singleton {
    id: root
    readonly property bool on: Settings.game
    property var data: ({})
    readonly property var view: data.view ?? ({})
    readonly property int xp: data.xp ?? 0
    readonly property int level: view.level ?? 1
    readonly property string title: view.title ?? "Unpaid Intern"
    readonly property string nextTitle: view.next_title ?? ""
    readonly property int levelStart: view.level_start ?? 0
    readonly property int levelEnd: view.level_end ?? 50
    readonly property real progress: levelEnd > levelStart ? (xp - levelStart) / (levelEnd - levelStart) : 0
    readonly property int streak: view.streak ?? 0
    readonly property var today: view.today ?? ({ xp: 0, agent_done: 0, call: 0, quest: 0 })
    readonly property var badges: view.badges ?? []
    readonly property int badgeCount: badges.filter(b => b.got).length
    readonly property var events: (data.events ?? []).slice().reverse()
    readonly property var quests: data.quests ?? []
    readonly property var openQuests: quests.filter(q => !q.done)

    // Words for the same things with the game off
    function word(game, plain) { return on ? game : plain }

    function addQuest(text) { if (text.trim() !== "") Quickshell.execDetached([Theme.riceId, "quest", "add", text.trim()]) }
    function finishQuest(id) { Quickshell.execDetached([Theme.riceId, "quest", "done", String(id)]) }
    function dropQuest(id) { Quickshell.execDetached([Theme.riceId, "quest", "drop", String(id)]) }

    FileView {
        id: file
        path: Theme.stateDir + "/game.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.data = JSON.parse(file.text()) } catch (e) { retry.restart() } }
        onLoadFailed: root.data = ({})
    }
    Timer { id: retry; interval: 150; onTriggered: file.reload() }
}
