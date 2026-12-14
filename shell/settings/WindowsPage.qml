import QtQuick
import qs.services
import qs.settings.controls

Page {
    id: page
    name: "windows"; icon: ""
    title: "Windows"
    blurb: "Space, borders and motion of your windows. The desktop reloads a moment after you let go."
    keys: ["snapshots.reuse", "look.scale", "look.gaps_in", "look.gaps_out", "look.border", "look.rounding", "look.opacity", "look.opacity_inactive",
           "look.shadow", "look.blur", "look.animations", "look.terminal_opacity", "look.blur_strength", "look.backdrop_dim", "look.terminal_padding",
           "look.terminal_font_size", "look.focus_follows_mouse", "workspaces.follow", "tests.place", "tests.workspace"]

    readonly property int gapsIn: Prefs.get("look.gaps_in", 0)
    readonly property int gapsOut: Prefs.get("look.gaps_out", 0)
    readonly property int winOpacity: Prefs.get("look.opacity", 100)
    readonly property int opacityInactive: Prefs.get("look.opacity_inactive", 90)
    readonly property bool shadow: Prefs.get("look.shadow", true)
    readonly property int termOpacity: Prefs.get("look.terminal_opacity", 20)
    readonly property int termPadding: Prefs.get("look.terminal_padding", 12)
    readonly property int blurStrength: Prefs.get("look.blur_strength", 10)
    readonly property int backdropDim: Prefs.get("look.backdrop_dim", 75)
    readonly property int termFont: Prefs.get("look.terminal_font_size", 11)
    readonly property bool followMouse: Prefs.get("look.focus_follows_mouse", true)
    readonly property int border: Prefs.get("look.border", 2)
    readonly property int rounding: Prefs.get("look.rounding", 0)
    readonly property bool blur: Prefs.get("look.blur", false)
    readonly property bool animations: Prefs.get("look.animations", true)
    readonly property string testsPlace: Prefs.get("tests.place", "drawer")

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
            opacity: (focused ? page.winOpacity : page.opacityInactive) / 100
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
            hint: "Space left between two windows that sit side by side. 0 uses all the screen."
            Slider { from: 0; to: 15; value: page.gapsIn; onMoved: v => Prefs.set("look.gaps_in", v) }
        }
        SettingRow {
            title: "Gap to the screen edge"
            hint: "Space between the windows and the edge of the screen. 0 uses all the screen."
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
            title: "Focused window opacity"
            hint: "How solid the window you work in is. 100 is fully solid."
            Slider { from: 30; to: 100; suffix: " %"; value: page.winOpacity; onMoved: v => Prefs.set("look.opacity", v) }
        }
        SettingRow {
            title: "Other windows opacity"
            hint: "The windows you are not using. Lower lets the wallpaper through."
            Slider { from: 30; to: 100; suffix: " %"; value: page.opacityInactive; onMoved: v => Prefs.set("look.opacity_inactive", v) }
        }
        SettingRow {
            title: "Focus follows the mouse"
            hint: "Off: the keys stay with the window you clicked. Pop-ups such as this window keep the keys either way."
            Toggle { on: page.followMouse; onToggled: v => Prefs.set("look.focus_follows_mouse", v) }
        }
        SettingRow {
            title: "Hard shadow"
            hint: "The ink shadow at the bottom right of each window."
            Toggle { on: page.shadow; onToggled: v => Prefs.set("look.shadow", v) }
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
            title: "Terminal text size"
            hint: "Points. The terminal's colours are always kept readable against its background."
            Slider { from: 8; to: 20; suffix: " pt"; value: page.termFont; onMoved: v => Prefs.set("look.terminal_font_size", v) }
        }
        SettingRow {
            title: "Terminal background opacity"
            hint: "Only the background: the text stays solid."
            Slider { from: 0; to: 100; suffix: " %"; value: page.termOpacity; onMoved: v => Prefs.set("look.terminal_opacity", v) }
        }
        SettingRow {
            title: "Blur behind see-through windows"
            hint: "How blurred the desktop looks through a see-through terminal or window. 0: no blur, a clear view."
            Slider { from: 0; to: 100; step: 5; suffix: " %"; value: page.blurStrength; onMoved: v => Prefs.set("look.blur_strength", v) }
        }
        SettingRow {
            title: "Dim behind see-through windows"
            hint: "Darkens what shows through a dark terminal (lightens it behind a light one) so text reads well. 0: as it is."
            Slider { from: 0; to: 100; step: 5; suffix: " %"; value: page.backdropDim; onMoved: v => Prefs.set("look.backdrop_dim", v) }
        }
        SettingRow {
            title: "Terminal padding"
            hint: "Space between the terminal's text and its border."
            line: false
            Slider { from: 0; to: 30; value: page.termPadding; onMoved: v => Prefs.set("look.terminal_padding", v) }
        }
    }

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

    Section {
        SettingRow {
            title: "Go along with a window you send"
            hint: "Super + Shift + 1\u20139 or 0 sends the window to that workspace, empty or not; Super + Shift + Space to a new empty one; Super + Shift + Tab lets you pick. On: you go with it. Off: you stay here."
            line: false
            Toggle { on: Prefs.get("workspaces.follow", true); onToggled: v => Prefs.set("workspaces.follow", v) }
        }
    }

    // Godot games started for a test (by Claude, or F5 in the editor) open out of the way
    Section {
        SettingRow {
            title: "Where test runs open"
            hint: "Godot games started for a test, by Claude or by you. They never take the keys or jump in front. Drawer: a hidden workspace, Super + D shows it. Off: they open where you are."
            line: page.testsPlace === "workspace"
            Segmented {
                model: [{ value: "drawer", label: "Drawer" }, { value: "workspace", label: "Workspace" }, { value: "off", label: "Off" }]
                value: page.testsPlace
                onPicked: v => Prefs.set("tests.place", v)
            }
        }
        SettingRow {
            visible: page.testsPlace === "workspace"
            title: "Test runs workspace"
            hint: "The numbered workspace they open on. Super + that number takes you there."
            line: false
            Stepper { from: 1; to: 10; value: Prefs.get("tests.workspace", 9); onMoved: v => Prefs.set("tests.workspace", v) }
        }
    }

    Section {
        SettingRow {
            title: "Snapshots use the windows already open"
            hint: "Bringing back a snapshot (Super + Y) moves matching windows into place. Off: it always opens new ones."
            line: false
            Toggle { on: Prefs.get("snapshots.reuse", true); onToggled: v => Prefs.set("snapshots.reuse", v) }
        }
    }
}
