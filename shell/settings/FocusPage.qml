import QtQuick
import Quickshell
import qs.services
import qs.retro
import qs.settings.controls

// The focus timer (Super + H): how long rounds and breaks are, what starts
// by itself, and what a round of work switches on.
Page {
    id: page
    name: "focus"; icon: String.fromCodePoint(0xf017)
    title: "Focus"
    blurb: "The focus timer: rounds of work, breaks, and quiet while you work."
    keys: ["focus", "bar.focus"]

    readonly property int work: Prefs.get("focus.work", 25)
    readonly property int shortBreak: Prefs.get("focus.short", 5)
    readonly property int longBreak: Prefs.get("focus.long", 15)
    readonly property int rounds: Prefs.get("focus.rounds", 4)
    readonly property bool autoBreak: Prefs.get("focus.auto_break", true)
    readonly property bool autoWork: Prefs.get("focus.auto_work", false)
    readonly property bool dnd: Prefs.get("focus.dnd", true)
    readonly property bool mode: Prefs.get("focus.mode", true)
    readonly property bool sound: Prefs.get("focus.sound", true)
    readonly property bool bar: Prefs.get("bar.focus", true)
    function mins(v) { return v + " min" }

    Section {
        SettingRow {
            title: "A round of work"
            Stepper { from: 5; to: 120; implicitWidth: 130; value: page.work; label: page.mins; onMoved: v => Prefs.set("focus.work", v) }
        }
        SettingRow {
            title: "Short break"
            Stepper { from: 1; to: 30; implicitWidth: 130; value: page.shortBreak; label: page.mins; onMoved: v => Prefs.set("focus.short", v) }
        }
        SettingRow {
            title: "Long break"
            Stepper { from: 5; to: 60; implicitWidth: 130; value: page.longBreak; label: page.mins; onMoved: v => Prefs.set("focus.long", v) }
        }
        SettingRow {
            title: "Long break after"
            hint: "Rounds of work before the long break."
            line: false
            Stepper { from: 2; to: 8; implicitWidth: 130; value: page.rounds; label: v => v + " rounds"; onMoved: v => Prefs.set("focus.rounds", v) }
        }
    }

    Section {
        SettingRow {
            title: "Breaks start by themselves"
            hint: "When a round ends, the break begins at once."
            Toggle { on: page.autoBreak; onToggled: v => Prefs.set("focus.auto_break", v) }
        }
        SettingRow {
            title: "Rounds start by themselves"
            hint: "Off: after a break the next round waits for you."
            line: false
            Toggle { on: page.autoWork; onToggled: v => Prefs.set("focus.auto_work", v) }
        }
    }

    Section {
        SettingRow {
            title: "Do not disturb while working"
            hint: "Pop-ups wait until the break. Off again when the round ends."
            Toggle { on: page.dnd; onToggled: v => Prefs.set("focus.dnd", v) }
        }
        SettingRow {
            title: "Focus mode while working"
            hint: "The bar becomes a thin line with the time; other windows dim."
            Toggle { on: page.mode; onToggled: v => Prefs.set("focus.mode", v) }
        }
        SettingRow {
            title: "A sound when a round or break ends"
            Toggle { on: page.sound; onToggled: v => Prefs.set("focus.sound", v) }
        }
        SettingRow {
            title: "Time left in the bar"
            hint: "A tomato and the minutes while the timer runs."
            line: false
            Toggle { on: page.bar; onToggled: v => Prefs.set("bar.focus", v) }
        }
    }
}
