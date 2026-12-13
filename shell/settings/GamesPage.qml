import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.settings.controls

// Games: which graphics card they run on, and what game mode does while
// one is open (effects, pop-ups, noticing a game by itself).
Page {
    id: page
    name: "games"; icon: String.fromCodePoint(0xf11b)
    title: "Games"
    blurb: "The graphics card for games, and game mode: effects paused, pop-ups held."
    keys: ["games"]

    readonly property string gpu: Prefs.get("games.gpu", "auto")
    readonly property bool gameMode: Prefs.get("games.gameMode", true)
    readonly property bool auto: Prefs.get("games.auto", true)
    readonly property bool urgent: Prefs.get("games.urgent", true)
    readonly property bool pause: Prefs.get("games.pause_effects", true)
    readonly property string classes: Prefs.get("games.classes", "")

    // what the NVIDIA card is, read when the page opens
    property var card: ({})
    Process {
        id: probe
        command: [Settings.riceId, "gpu", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { page.card = JSON.parse(text) } catch (e) { page.card = {} } } }
    }
    onActiveChanged: if (active) probe.running = true

    Section {
        SettingRow {
            title: "Graphics card for games"
            hint: page.card.nvidia === false ? "No NVIDIA card is running here, so games use the built-in graphics."
                : (page.card.name ? page.card.name + ". " : "") + "The desktop stays on the built-in graphics; games from the games shelf use this. Anything else: hotcoffee gpu run <app>."
            Segmented {
                model: [{ value: "auto", label: "Best" }, { value: "nvidia", label: "NVIDIA" }, { value: "intel", label: "Built-in" }]
                value: page.gpu; onPicked: v => Prefs.set("games.gpu", v)
            }
        }
        SettingRow {
            title: "Game mode for games"
            hint: "Starting a game from the shelf turns off blur, shadows and motion until it closes."
            Toggle { on: page.gameMode; onToggled: v => Prefs.set("games.gameMode", v) }
        }
        SettingRow {
            title: "Notice games by themselves"
            hint: "A Steam game, gamescope or a game window from anywhere switches to game mode, and back when it closes."
            Toggle { on: page.auto; onToggled: v => Prefs.set("games.auto", v) }
        }
        SettingRow {
            title: "More game windows"
            hint: "Window classes, with commas; * matches anything. For games the desktop does not know."
            line: false
            Field { implicitWidth: 300; value: page.classes; placeholder: "e.g. Minecraft*, osu!"; onEdited: v => Prefs.set("games.classes", v) }
        }
    }

    Section {
        SettingRow {
            title: "Pause desktop effects"
            hint: "Music effects, the wallpaper shuffle and blinking lamps stop while you play."
            Toggle { on: page.pause; onToggled: v => Prefs.set("games.pause_effects", v) }
        }
        SettingRow {
            title: "Urgent pop-ups over games"
            hint: "Other pop-ups always wait in the centre. Off: urgent ones wait too."
            line: false
            Toggle { on: page.urgent; onToggled: v => Prefs.set("games.urgent", v) }
        }
    }
}
