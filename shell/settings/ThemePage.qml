import QtQuick
import qs.services
import qs.agents
import qs.settings.controls

Page {
    name: "theme"; icon: ""
    title: "Theme"
    blurb: "Colours, pattern and wallpaper. A theme never moves things around."
    keys: ["theme", "look.background"]   // reset: back to the default theme; each theme keeps the wallpaper you picked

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
}
