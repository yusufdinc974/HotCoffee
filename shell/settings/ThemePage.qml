import QtQuick
import qs.services
import qs.agents

Page {
    name: "theme"; icon: ""
    title: "Theme"
    blurb: "Colours and wallpaper. A theme never moves things around."
    keys: ["theme"]   // reset: back to the default theme; each theme keeps the wallpaper you picked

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
            title: "Wallpaper"
            hint: Prefs.wallpaper !== "" ? Prefs.wallpaper
                : "None downloaded for this theme yet. Run: " + Prefs.cli + " wallpaper fetch"
            line: false
            PillButton { text: "‹  Previous wallpaper"; implicitHeight: 34; radius: 17; onPressed: Prefs.stepWallpaper("prev") }
            PillButton { text: "Next wallpaper  ›"; implicitHeight: 34; radius: 17; onPressed: Prefs.stepWallpaper("next") }
        }
    }
}
