import QtQuick
import qs.services
import qs.settings.controls

// What moves while a song plays: the level band behind the windows, the small
// meter, the beat in the outlines, the now-playing card. All of it rests
// (and costs nothing) while nothing plays.
Page {
    id: page
    name: "music"; icon: String.fromCodePoint(0xf001)
    title: "Music"
    blurb: "Effects that move while a song plays. They stop by themselves when the music stops."
    keys: ["music.effects", "music.desktop", "music.style", "music.height", "music.intensity", "music.colour",
           "music.meter", "music.pulse", "music.card", "music.fps", "music.record", "music.record_style", "music.record_size"]

    readonly property bool on: Prefs.get("music.effects", true)
    readonly property string desktop: Prefs.get("music.desktop", "bottom")
    readonly property string style: Prefs.get("music.style", "blocks")
    readonly property int height_: Prefs.get("music.height", 22)
    readonly property int intensity: Prefs.get("music.intensity", 60)
    readonly property string colour: Prefs.get("music.colour", "theme")
    readonly property string meter: Prefs.get("music.meter", "island")
    readonly property bool pulse: Prefs.get("music.pulse", true)
    readonly property string card: Prefs.get("music.card", "bottom-right")
    readonly property int fps: Prefs.get("music.fps", 24)
    readonly property string record: Prefs.get("music.record", "bottom-left")
    readonly property string recordStyle: Prefs.get("music.record_style", "picture")
    readonly property int recordSize: Prefs.get("music.record_size", 220)

    Section {
        SettingRow {
            title: "Music effects"
            hint: Media.hasCava ? "Everything on this page, at once. Super + Shift + M switches it too."
                                : "Needs cava for the sound levels (sudo pacman -S cava). Super + Shift + M switches it."
            Toggle { on: page.on; onToggled: v => Prefs.set("music.effects", v) }
        }
        SettingRow {
            title: "Strength"
            hint: "How tall and how bold the levels are, and how far the beat kicks."
            enabled: page.on
            Slider { from: 10; to: 100; step: 5; suffix: " %"; value: page.intensity; onMoved: v => Prefs.set("music.intensity", v) }
        }
        SettingRow {
            title: "Colours"
            hint: "The theme's colour, the theme's pastel fills, or the album cover's colour."
            enabled: page.on
            Segmented {
                model: [{ value: "theme", label: "Theme" }, { value: "fills", label: "Pastels" }, { value: "cover", label: "Cover" }]
                value: page.colour
                onPicked: v => Prefs.set("music.colour", v)
            }
        }
        SettingRow {
            title: "Smoothness"
            hint: "Frames a second. Fewer is lighter on the laptop."
            line: false
            enabled: page.on
            Segmented {
                model: [{ value: 15, label: "15" }, { value: 24, label: "24" }, { value: 30, label: "30" }, { value: 60, label: "60" }]
                value: page.fps
                onPicked: v => Prefs.set("music.fps", v)
            }
        }
    }

    Section {
        SettingRow {
            title: "Desktop visualiser"
            hint: "A band of levels behind your windows."
            enabled: page.on
            Segmented {
                model: [{ value: "bottom", label: "Bottom" }, { value: "top", label: "Top" }, { value: "off", label: "Off" }]
                value: page.desktop
                onPicked: v => Prefs.set("music.desktop", v)
            }
        }
        SettingRow {
            title: "Look"
            hint: "Stacked hi-fi blocks, plain bars, or thin stems with falling peaks."
            enabled: page.on && page.desktop !== "off"
            Segmented {
                model: [{ value: "blocks", label: "Blocks" }, { value: "bars", label: "Bars" }, { value: "peaks", label: "Peaks" }]
                value: page.style
                onPicked: v => Prefs.set("music.style", v)
            }
        }
        SettingRow {
            title: "Height"
            hint: "How much of the screen the band may reach."
            line: false
            enabled: page.on && page.desktop !== "off"
            Slider { from: 5; to: 60; suffix: " %"; value: page.height_; onMoved: v => Prefs.set("music.height", v) }
        }
    }

    Section {
        SettingRow {
            title: "Record player"
            hint: "A record made from the song's cover, on the desktop behind your windows. It turns while the song plays."
            enabled: page.on
            Dropdown {
                model: [{ value: "bottom-left", label: "Bottom left" }, { value: "bottom-right", label: "Bottom right" },
                        { value: "top-left", label: "Top left" }, { value: "top-right", label: "Top right" },
                        { value: "off", label: "Off" }]
                value: page.record
                onPicked: v => Prefs.set("music.record", v)
            }
        }
        SettingRow {
            title: "Record look"
            hint: "A picture disc with the cover printed on it, or the cover as a sleeve that the record slides out of."
            enabled: page.on && page.record !== "off"
            Segmented {
                model: [{ value: "picture", label: "Picture disc" }, { value: "sleeve", label: "Sleeve" }]
                value: page.recordStyle
                onPicked: v => Prefs.set("music.record_style", v)
            }
        }
        SettingRow {
            title: "Record size"
            hint: "How wide the record is."
            line: false
            enabled: page.on && page.record !== "off"
            Slider { from: 120; to: 420; step: 10; suffix: " px"; value: page.recordSize; onMoved: v => Prefs.set("music.record_size", v) }
        }
    }

    Section {
        SettingRow {
            title: "Small meter"
            hint: "A tiny level meter in the island, in front of the song, or as a chip in the bar."
            enabled: page.on
            Segmented {
                model: [{ value: "island", label: "Island" }, { value: "bar", label: "Bar" }, { value: "off", label: "Off" }]
                value: page.meter
                onPicked: v => Prefs.set("music.meter", v)
            }
        }
        SettingRow {
            title: "Beat pulse"
            hint: "The hard shadows of the bar and the island jump on the beat."
            enabled: page.on
            Toggle { on: page.pulse; onToggled: v => Prefs.set("music.pulse", v) }
        }
        SettingRow {
            title: "Now playing card"
            hint: "Slides in from a corner when the song changes, for six seconds. A click opens Media."
            line: false
            enabled: page.on
            Dropdown {
                model: [{ value: "bottom-right", label: "Bottom right" }, { value: "bottom-left", label: "Bottom left" },
                        { value: "top-right", label: "Top right" }, { value: "top-left", label: "Top left" },
                        { value: "off", label: "Off" }]
                value: page.card
                onPicked: v => Prefs.set("music.card", v)
            }
        }
    }
}
