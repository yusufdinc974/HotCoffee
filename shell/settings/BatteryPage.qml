import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.settings.controls

// The battery: how healthy it is, where charging stops, which power profile
// to use on battery and on the charger, and the low-battery warnings.
Page {
    id: page
    name: "battery"; icon: String.fromCodePoint(0xf240)
    title: "Battery"
    blurb: "Health, where charging stops, power profiles and warnings."
    keys: ["battery.limit", "power.unplugAt", "power.profileOnBattery", "power.profileOnAC",
           "power.batteryLow", "power.batteryCritical"]

    readonly property int limit: Prefs.get("battery.limit", 100)
    readonly property int unplugAt: Prefs.get("power.unplugAt", 0)
    readonly property string onBattery: Prefs.get("power.profileOnBattery", "keep")
    readonly property string onAC: Prefs.get("power.profileOnAC", "keep")
    readonly property int batLow: Prefs.get("power.batteryLow", 15)
    readonly property int batCritical: Prefs.get("power.batteryCritical", 7)

    property var info: ({ present: false })
    property string limitNote: ""
    Process {
        id: reader
        running: page.active
        command: [Settings.riceId, "battery", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { page.info = JSON.parse(text) } catch (e) { } } }
    }
    Timer { interval: 10000; repeat: true; running: page.active; onTriggered: reader.running = true }
    Process {
        id: limiter
        stderr: StdioCollector { id: limitErr }
        onExited: code => { page.limitNote = code === 0 ? "" : limitErr.text.trim(); reader.running = true }
    }
    function setLimit(v) {
        Prefs.set("battery.limit", v)
        limiter.command = [Settings.riceId, "battery", "limit", v >= 100 ? "off" : String(v)]
        limiter.running = true
    }
    readonly property var profiles: [{ value: "keep", label: "Leave it" }, { value: "saver", label: "Saver" },
                                     { value: "balanced", label: "Balanced" }, { value: "performance", label: "Fast" }]

    Section {
        SettingRow {
            title: page.info.present ? "Now: " + page.info.percent + "%, " + String(page.info.status).toLowerCase()
                                       + (page.info.watts ? ", " + page.info.watts + " W" : "") : "No battery found"
            hint: !page.info.present ? "" : (page.info.health ? "It holds " + page.info.health + "% of what it held when new"
                                              + (page.info.cycles ? ", after " + page.info.cycles + " charges." : ".") : "")
            line: false
        }
    }

    Section {
        SettingRow {
            title: "Stop charging at"
            hint: !page.info.limit_supported ? "This laptop's firmware cannot stop charging by itself. Use the reminder below."
                : page.limitNote !== "" ? page.limitNote
                : "Keeping it below full makes the battery last more years. 100 charges fully."
            enabled: page.info.limit_supported ?? false
            Slider { from: 50; to: 100; step: 5; suffix: " %"; value: page.limit; onMoved: v => page.setLimit(v) }
        }
        SettingRow {
            title: "Remind me to unplug at"
            hint: "A notice while charging when the battery reaches this. 0 is off."
            line: false
            Slider { from: 0; to: 100; step: 5; suffix: " %"; value: page.unplugAt; onMoved: v => Prefs.set("power.unplugAt", v) }
        }
    }

    Section {
        SettingRow {
            title: "On battery, switch to"
            hint: "The power profile when you unplug."
            Segmented { model: page.profiles; value: page.onBattery; onPicked: v => Prefs.set("power.profileOnBattery", v) }
        }
        SettingRow {
            title: "On the charger, switch to"
            hint: "The power profile when you plug in."
            line: false
            Segmented { model: page.profiles; value: page.onAC; onPicked: v => Prefs.set("power.profileOnAC", v) }
        }
    }

    Section {
        SettingRow {
            title: "Low battery notice"
            hint: "A notice when the battery falls to this."
            Slider { from: 5; to: 50; suffix: " %"; value: page.batLow; onMoved: v => Prefs.set("power.batteryLow", v) }
        }
        SettingRow {
            title: "Critical battery warning"
            hint: "An urgent warning that stays until you plug in."
            line: false
            Slider { from: 3; to: 30; suffix: " %"; value: page.batCritical; onMoved: v => Prefs.set("power.batteryCritical", v) }
        }
    }
}
