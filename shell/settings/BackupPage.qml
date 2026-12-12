import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro
import qs.settings.controls

// Backups of HotCoffee: settings, quests and XP, your calendar, the
// launcher's memory, and the wallpapers if you like. One a day by itself,
// or one now; restoring keeps a copy of what you had first.
Page {
    id: page
    name: "backup"; icon: String.fromCodePoint(0xf1c0)
    title: "Backup"
    blurb: "Settings, quests, calendar and more, in one file."
    keys: ["backup.auto", "backup.keep", "backup.wallpapers", "backup.folder"]

    readonly property bool auto: Prefs.get("backup.auto", true)
    readonly property int keep: Prefs.get("backup.keep", 7)
    readonly property bool wallpapers: Prefs.get("backup.wallpapers", false)
    readonly property string folder: Prefs.get("backup.folder", "")

    property var items: []
    property string where: ""
    property string note: ""
    property string confirm: ""        // the backup waiting for a second Enter to restore
    Process {
        id: lister
        running: page.active
        command: [Settings.riceId, "backup", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: { try { const d = JSON.parse(text); page.items = d.backups; page.where = d.folder } catch (e) { } }
        }
    }
    Process {
        id: doer
        stdout: StdioCollector { id: doerOut }
        stderr: StdioCollector { id: doerErr }
        onExited: code => {
            page.note = code === 0 ? doerOut.text.trim().split("\n").pop() : doerErr.text.trim()
            lister.running = true
        }
    }
    function run(args, saying) {
        if (doer.running) return
        note = saying
        doer.command = [Settings.riceId, "backup", ...args]
        doer.running = true
    }
    function when(t) { return Qt.formatDateTime(new Date(t * 1000), "d MMM yyyy, HH:mm") }

    Section {
        SettingRow {
            title: "Back up now"
            hint: page.note !== "" ? page.note : "Into " + page.where + ". Restoring keeps a copy of what you had first."
            Button { text: doer.running ? "Working…" : "Back up"; onClicked: page.run(["now", "--label", "manual"], "Backing up…") }
        }
        SettingRow {
            title: "One a day by itself"
            hint: "At login, when the last one is a day old."
            Toggle { on: page.auto; onToggled: v => Prefs.set("backup.auto", v) }
        }
        SettingRow {
            title: "Keep this many daily ones"
            hint: "Older daily backups are deleted. The ones you make yourself stay."
            enabled: page.auto
            Slider { from: 1; to: 30; suffix: ""; value: page.keep; onMoved: v => Prefs.set("backup.keep", v) }
        }
        SettingRow {
            title: "With the wallpapers"
            hint: "The downloaded pictures too: much bigger, but nothing to download again."
            Toggle { on: page.wallpapers; onToggled: v => Prefs.set("backup.wallpapers", v) }
        }
        SettingRow {
            title: "Folder"
            hint: "A synced folder (Nextcloud, Dropbox) keeps them off this laptop too."
            line: false
            Field { value: page.folder; placeholder: "~/.local/share/hotcoffee/backups"; onEdited: v => Prefs.set("backup.folder", v) }
        }
    }

    Section {
        SettingRow {
            title: "Restore"
            hint: page.items.length === 0 ? "No backups yet." : "Enter on one, then Enter again to put it back."
            line: page.items.length > 0
        }
        Repeater {
            model: page.items.slice(0, 20)
            Rectangle {
                id: entry
                required property var modelData
                required property int index
                readonly property bool asking: page.confirm === modelData.path
                width: parent ? parent.width : 0; height: 40
                color: asking ? Theme.fill(1) : hover.hovered ? Theme.alpha(Theme.ink, 0.06) : "transparent"
                activeFocusOnTab: true
                onActiveFocusChanged: if (!activeFocus && asking) page.confirm = ""
                Keys.onPressed: event => {
                    if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space) return
                    entry.pick()
                    event.accepted = true
                }
                function pick() {
                    if (asking) { page.confirm = ""; page.run(["restore", modelData.path], "Restoring…") }
                    else page.confirm = modelData.path
                }
                FocusRing { gap: -2 }
                Text {
                    x: 20; anchors.verticalCenter: parent.verticalCenter
                    text: page.when(entry.modelData.made) + (entry.modelData.label === "auto" ? "  · daily" : entry.modelData.label === "before-restore" ? "  · before a restore" : "")
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                    text: entry.asking ? "Enter again to restore this one" :
                          (entry.modelData.size / 1e6).toFixed(1) + " MB" + (entry.modelData.wallpapers ? " · wallpapers" : "")
                          + (entry.modelData.theme ? " · " + entry.modelData.theme : "")
                    font.family: Theme.uiFont; font.pixelSize: 11
                    color: entry.asking ? Theme.ink : Theme.muted
                }
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { entry.forceActiveFocus(); entry.pick() } }
            }
        }
    }
}
