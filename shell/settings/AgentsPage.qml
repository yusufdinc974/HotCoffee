import QtQuick
import qs.services
import qs.agents
import qs.settings.controls

Page {
    id: page
    name: "agents"; icon: ""
    title: "Agents"
    blurb: "Your coding agents in the Party window, and the game around them."
    keys: ["game.enabled", "github.enabled", "agents.children", "agents.approve", "agents.sound", "agents.show_done", "agents.quiet_minutes"]

    Section {
        SettingRow {
            title: "Game layer"
            hint: "XP for real things that got done, levels with silly titles, a streak and badges. Off: a plain to-do list and no XP."
            Toggle { on: Prefs.get("game.enabled", true); onToggled: v => Prefs.set("game.enabled", v) }
        }
        SettingRow {
            title: "GitHub"
            hint: "Read-only, through the gh command you signed in with: open issues and pull requests as quests, your repositories, your streak, XP for merges."
            line: false
            Toggle { on: Prefs.get("github.enabled", true); onToggled: v => Prefs.set("github.enabled", v) }
        }
    }

    Section {
        SettingRow {
            title: "Little ones"
            hint: "Helpers and threads of an agent: tucked against it, or each with its own place."
            Segmented {
                model: [{ value: "folded", label: "Folded" }, { value: "open", label: "Open" }]
                value: Prefs.get("agents.children", "folded")
                onPicked: v => Prefs.set("agents.children", v)
            }
        }
    }

    Section {
        SettingRow {
            title: "Allow or Deny on the desktop"
            hint: "When an agent asks for permission, answer it from Your call or the island."
            Toggle { on: Prefs.get("agents.approve", true); onToggled: v => Prefs.set("agents.approve", v) }
        }
        SettingRow {
            title: "Chime"
            hint: "A soft sound when an agent newly needs you or fails."
            Toggle { on: Prefs.get("agents.sound", true); onToggled: v => Prefs.set("agents.sound", v) }
        }
        SettingRow {
            title: "Show when one finishes"
            hint: "The island opens for a moment when an agent is done."
            Toggle { on: Prefs.get("agents.show_done", true); onToggled: v => Prefs.set("agents.show_done", v) }
        }
        SettingRow {
            title: "Quiet after"
            hint: "Minutes without a sign of life before a working agent is marked quiet."
            line: false
            Stepper { from: 1; to: 120; value: Prefs.get("agents.quiet_minutes", 10); onMoved: v => Prefs.set("agents.quiet_minutes", v) }
        }
    }
}
