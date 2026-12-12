import QtQuick
import qs.services
import qs.agents
import qs.settings.controls

Page {
    name: "theme"; icon: ""
    title: "Theme"
    blurb: "Colours, pattern and wallpaper. A theme never moves things around."
    keys: ["theme", "look.background", "look.tint_terminal", "look.tint_shell", "look.tint_apps"]   // reset: back to the default theme; each theme keeps the wallpaper you picked

    Grid {
        id: grid
        width: parent.width
        columns: 3
        spacing: 14
        Repeater {
            model: Prefs.themes
            ThemeCard {
                required property var modelData
                width: (grid.width - 28) / 3
                theme: modelData
                current: Prefs.theme === modelData.id
                onPicked: Prefs.setTheme(modelData.id)
            }
        }
    }

    Section {
        SettingRow {
            title: "Behind the windows"
            hint: "The theme's picture, or its drawn pattern. The pattern also shows while a picture is still downloading."
            Segmented {
                model: [{ value: "wallpaper", label: "Wallpaper" }, { value: "pattern", label: "Pattern" }]
                value: Prefs.get("look.background", "wallpaper")
                onPicked: v => Prefs.set("look.background", v)
            }
        }
        SettingRow {
            title: "Wallpaper"
            hint: Prefs.get("look.background", "wallpaper") === "pattern" ? "A drawn pattern is showing. Choose… has the six patterns and the pictures; a picture shows at once."
                : Prefs.wallpaper !== "" ? Prefs.wallpaper
                : "None downloaded for this theme yet. Run: " + Prefs.cli + " wallpaper fetch"
            line: false
            PillButton { text: "‹  Previous wallpaper"; implicitHeight: 34; radius: 17; onPressed: Prefs.stepWallpaper("prev") }
            PillButton { text: "Next wallpaper  ›"; implicitHeight: 34; radius: 17; onPressed: Prefs.stepWallpaper("next") }
            PillButton { text: "Choose…"; primary: true; implicitHeight: 34; onPressed: Prefs.run([Prefs.cli, "wallpaper", "pick", "open"]) }
        }
    }

    // How strong the theme's colours are: 100 as the theme made them, 0 plain grey.
    Section {
        SettingRow {
            title: "Colour in the terminal"
            hint: "Turn it down when the terminal's tint feels too heavy. 0 is plain grey."
            Slider { from: 0; to: 100; step: 5; suffix: " %"; value: Prefs.get("look.tint_terminal", 100); onMoved: v => Prefs.set("look.tint_terminal", v) }
        }
        SettingRow {
            title: "Colour in the desktop"
            hint: "The bar, these windows, borders and pop-ups."
            Slider { from: 0; to: 100; step: 5; suffix: " %"; value: Prefs.get("look.tint_shell", 100); onMoved: v => Prefs.set("look.tint_shell", v) }
        }
        SettingRow {
            title: "Colour in other apps"
            hint: "GTK and Qt apps such as Files. They pick it up when they next open."
            line: false
            Slider { from: 0; to: 100; step: 5; suffix: " %"; value: Prefs.get("look.tint_apps", 100); onMoved: v => Prefs.set("look.tint_apps", v) }
        }
    }
}
