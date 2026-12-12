import QtQuick
import qs.services
import qs.settings.controls

Page {
    id: page
    name: "windows"; icon: ""
    title: "Windows"
    blurb: "Space, borders and motion of your windows. The desktop reloads a moment after you let go."
    keys: ["look.scale", "look.gaps_in", "look.gaps_out", "look.border", "look.rounding", "look.blur", "look.animations"]

    readonly property int gapsIn: Prefs.get("look.gaps_in", 5)
    readonly property int gapsOut: Prefs.get("look.gaps_out", 12)
    readonly property int border: Prefs.get("look.border", 2)
    readonly property int rounding: Prefs.get("look.rounding", 14)
    readonly property bool blur: Prefs.get("look.blur", true)
    readonly property bool animations: Prefs.get("look.animations", true)

    // Two windows on a small screen, with the real gaps, border and corners
    Rectangle {
        id: scene
        width: parent.width; height: 132
        radius: 18
        color: Theme.bg
        border.width: 1; border.color: Theme.outline
        clip: true

        component MiniWindow: Rectangle {
            property bool focused: false
            readonly property real inner: scene.width - 2 * page.gapsOut
            y: page.gapsOut
            height: scene.height - 2 * page.gapsOut
            radius: Math.min(page.rounding, height / 2)
            color: Theme.surface
            border.width: page.border
            border.color: focused ? Theme.accent : Theme.alpha(Theme.muted, 0.25)
            clip: true
            Column {
                x: 16; y: 14; spacing: 6
                visible: parent.height > 44
                Rectangle { width: 70; height: 5; radius: 2.5; color: Theme.alpha(Theme.text, 0.7) }
                Rectangle { width: 110; height: 5; radius: 2.5; color: Theme.alpha(Theme.text, 0.25) }
                Rectangle { width: 54; height: 5; radius: 2.5; color: Theme.alpha(Theme.text, 0.25) }
            }
        }
        MiniWindow {
            id: first
            focused: true
            x: page.gapsOut
            width: inner * 0.58 - page.gapsIn
        }
        MiniWindow {
            x: first.x + first.width + 2 * page.gapsIn
            width: inner * 0.42 - page.gapsIn
        }
    }

    Section {
        SettingRow {
            title: "Screen scale"
            hint: "How big everything is drawn. Fit chooses by your screen's resolution."
            line: false
            Segmented {
                model: [{ value: "fit", label: "Fit" }, { value: 1, label: "100%" }, { value: 1.25, label: "125%" },
                        { value: 1.5, label: "150%" }, { value: 2, label: "200%" }]
                value: Prefs.get("look.scale", "fit")
                onPicked: v => Prefs.set("look.scale", v)
            }
        }
    }

    Section {
        SettingRow {
            title: "Gap between windows"
            hint: "Space left between two windows that sit side by side."
            Slider { from: 0; to: 15; value: page.gapsIn; onMoved: v => Prefs.set("look.gaps_in", v) }
        }
        SettingRow {
            title: "Gap to the screen edge"
            hint: "Space between the windows and the edge of the screen."
            Slider { from: 0; to: 40; value: page.gapsOut; onMoved: v => Prefs.set("look.gaps_out", v) }
        }
        SettingRow {
            title: "Border"
            hint: "Thickness of the coloured line around a window. 0 hides it."
            Stepper { from: 0; to: 6; value: page.border; onMoved: v => Prefs.set("look.border", v) }
        }
        SettingRow {
            title: "Corner roundness"
            hint: "0 gives square windows."
            Slider { from: 0; to: 30; value: page.rounding; onMoved: v => Prefs.set("look.rounding", v) }
        }
        SettingRow {
            title: "Blur"
            hint: "Frosted glass behind see-through things. Off is easier on the battery."
            Toggle { on: page.blur; onToggled: v => Prefs.set("look.blur", v) }
        }
        SettingRow {
            title: "Animations"
            hint: "Windows and workspaces glide instead of jumping."
            line: false
            Toggle { on: page.animations; onToggled: v => Prefs.set("look.animations", v) }
        }
    }

    // A mode changes gaps, dimming, the bar and notifications together (Super + M, Super + F1...F6)
    Section {
        SettingRow {
            title: "Mode"
            hint: Modes.current.hint
            line: false
            Segmented {
                model: Modes.list.map(m => ({ value: m.id, label: m.label }))
                value: Prefs.get("mode", "normal")
                onPicked: v => Prefs.set("mode", v)
            }
        }
    }
}
