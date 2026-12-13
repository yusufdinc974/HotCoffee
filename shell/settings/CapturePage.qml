import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro
import qs.settings.controls

// Screenshots, recordings and the clipboard history: where things are
// saved, what happens after a shot, recording sound and quality, and how
// much the clipboard remembers. Also the launcher's emoji, symbol and colour pickers.
Page {
    id: page
    name: "capture"; icon: String.fromCodePoint(0xf030)
    title: "Capture"
    blurb: "Screenshots, recordings, the clipboard history and the pickers."
    keys: ["capture", "clipboard", "picker"]

    readonly property string after: Prefs.get("capture.after", "notice")
    readonly property bool copyShots: Prefs.get("capture.copy", true)
    readonly property bool cursorInShots: Prefs.get("capture.cursor_in_shots", false)
    readonly property string sound: Prefs.get("capture.sound", "desktop")
    readonly property int fps: Prefs.get("capture.fps", 60)
    readonly property string quality: Prefs.get("capture.quality", "high")
    readonly property bool cursor: Prefs.get("capture.cursor", true)
    readonly property bool history: Prefs.get("clipboard.history", true)
    readonly property bool images: Prefs.get("clipboard.images", true)
    readonly property int keep: Prefs.get("clipboard.keep", 500)
    readonly property string paste: Prefs.get("picker.paste", "copy")
    readonly property string colourFormat: Prefs.get("picker.colour_format", "hex")

    // The clipboard watchers follow the file: tell them once it is written
    Timer { id: apply; interval: 1500; onTriggered: Quickshell.execDetached([Settings.riceId, "clip", "config"]) }
    function setClip(key, v) { Prefs.set(key, v); apply.restart() }
    property bool wipeAsked: false

    Section {
        SettingRow {
            title: "After a screenshot"
            hint: "A notice with Draw and Open buttons, straight into drawing, open it, or nothing."
            Segmented {
                model: [{ value: "notice", label: "Notice" }, { value: "draw", label: "Draw" }, { value: "open", label: "Open" }, { value: "quiet", label: "Quiet" }]
                value: page.after; onPicked: v => Prefs.set("capture.after", v)
            }
        }
        SettingRow {
            title: "Copy screenshots too"
            hint: "Ready to paste into a chat."
            Toggle { on: page.copyShots; onToggled: v => Prefs.set("capture.copy", v) }
        }
        SettingRow {
            title: "Show the pointer in screenshots"
            Toggle { on: page.cursorInShots; onToggled: v => Prefs.set("capture.cursor_in_shots", v) }
        }
        SettingRow {
            title: "Screenshot folder"
            line: false
            Field { value: Prefs.get("capture.shots", ""); placeholder: "~/Pictures/Screenshots"; onEdited: v => Prefs.set("capture.shots", v) }
        }
    }

    Section {
        SettingRow {
            title: "Recording sound"
            hint: "Desktop is what the laptop plays; Both mixes in the microphone."
            Segmented {
                model: [{ value: "none", label: "None" }, { value: "desktop", label: "Desktop" }, { value: "mic", label: "Mic" }, { value: "both", label: "Both" }]
                value: page.sound; onPicked: v => Prefs.set("capture.sound", v)
            }
        }
        SettingRow {
            title: "Frames a second"
            hint: "30 makes smaller files; 60 is smoother."
            Segmented {
                model: [{ value: 30, label: "30" }, { value: 60, label: "60" }]
                value: page.fps; onPicked: v => Prefs.set("capture.fps", v)
            }
        }
        SettingRow {
            title: "Quality"
            Segmented {
                model: [{ value: "medium", label: "Medium" }, { value: "high", label: "High" }, { value: "best", label: "Best" }]
                value: page.quality; onPicked: v => Prefs.set("capture.quality", v)
            }
        }
        SettingRow {
            title: "Show the pointer in recordings"
            Toggle { on: page.cursor; onToggled: v => Prefs.set("capture.cursor", v) }
        }
        SettingRow {
            title: "Recording folder"
            line: false
            Field { value: Prefs.get("capture.videos", ""); placeholder: "~/Videos/Recordings"; onEdited: v => Prefs.set("capture.videos", v) }
        }
    }

    Section {
        SettingRow {
            title: "Clipboard history"
            hint: "Remember what you copy (Super + Shift + V). Pinned items stay either way."
            Toggle { on: page.history; onToggled: v => page.setClip("clipboard.history", v) }
        }
        SettingRow {
            title: "Pictures too"
            hint: "Copied images and screenshots."
            enabled: page.history
            Toggle { on: page.images; onToggled: v => page.setClip("clipboard.images", v) }
        }
        SettingRow {
            title: "Remember this many"
            enabled: page.history
            Slider { from: 50; to: 2000; step: 50; suffix: ""; value: page.keep; onMoved: v => page.setClip("clipboard.keep", v) }
        }
        SettingRow {
            title: "Clear the history"
            hint: page.wipeAsked ? "Press again to forget everything copied (pins stay)." : "Forget everything copied. Pins stay."
            line: false
            Button {
                text: page.wipeAsked ? "Sure? Clear" : "Clear"
                fill: page.wipeAsked ? Theme.needs : Theme.paper
                onClicked: {
                    if (!page.wipeAsked) { page.wipeAsked = true; return }
                    page.wipeAsked = false
                    Quickshell.execDetached([Settings.riceId, "clip", "wipe"])
                }
            }
        }
    }

    Section {
        SettingRow {
            title: "Emoji and symbols"
            hint: "Super + . for emoji, Super + Shift + . for symbols. Typing them in needs wtype (sudo pacman -S wtype)."
            Segmented {
                model: [{ value: "copy", label: "Copy" }, { value: "type", label: "Copy and type in" }]
                value: page.paste; onPicked: v => Prefs.set("picker.paste", v)
            }
        }
        SettingRow {
            title: "Colours copy as"
            hint: "Your palette and the theme's colours (Super + Ctrl + .). Typing a colour shows all three."
            line: false
            Segmented {
                model: [{ value: "hex", label: "#ff8800" }, { value: "rgb", label: "rgb()" }, { value: "hsl", label: "hsl()" }]
                value: page.colourFormat; onPicked: v => Prefs.set("picker.colour_format", v)
            }
        }
    }
}
