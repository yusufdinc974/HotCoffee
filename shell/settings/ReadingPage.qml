import QtQuick
import Quickshell
import qs.services
import qs.retro
import qs.settings.controls

// The reading corner (Super + R): the daily goal, where books are found,
// and how the built-in reader shows comics and AO3 works.
Page {
    id: page
    name: "reading"; icon: String.fromCodePoint(0xf02d)
    title: "Reading"
    blurb: "The reading corner: daily goal, shelves and the reader."
    keys: ["read"]

    readonly property int goal: Prefs.get("read.goal", 20)
    readonly property string folders: { const f = Prefs.get("read.folders", ""); return Array.isArray(f) ? f.join(", ") : f }
    readonly property bool rtl: Prefs.get("read.manga_rtl", false)
    readonly property string font: Prefs.get("read.font", "serif")
    readonly property int size: Prefs.get("read.text_size", 17)

    Section {
        SettingRow {
            title: "Pages a day"
            hint: "The daily reading quest. Only new pages count, in any reader. 0 turns it off."
            Stepper { from: 0; to: 200; implicitWidth: 130; value: page.goal; label: v => v === 0 ? "off" : v + " pages"; onMoved: v => Prefs.set("read.goal", v) }
        }
        SettingRow {
            title: "Shelves"
            hint: "Folders to look in, with commas. Empty: ~/Books, ~/Documents, ~/Downloads."
            Field { implicitWidth: 300; value: page.folders; placeholder: "~/Books, ~/Documents, ~/Downloads"; onEdited: v => Prefs.set("read.folders", v) }
        }
        SettingRow {
            title: "AO3 works go to"
            line: false
            Field { implicitWidth: 300; value: Prefs.get("read.ao3_folder", ""); placeholder: "~/Books/AO3"; onEdited: v => Prefs.set("read.ao3_folder", v) }
        }
    }

    Section {
        SettingRow {
            title: "Manga order"
            hint: "Right to left: Left turns to the next page. R in the reader switches too."
            Toggle { on: page.rtl; onToggled: v => Prefs.set("read.manga_rtl", v) }
        }
        SettingRow {
            title: "Text font"
            hint: "For AO3 works in the reader."
            Segmented {
                model: [{ value: "serif", label: "Book" }, { value: "sans", label: "Plain" }, { value: "mono", label: "Typewriter" }]
                value: page.font; onPicked: v => Prefs.set("read.font", v)
            }
        }
        SettingRow {
            title: "Text size"
            hint: "+ and - in the reader change it too."
            Slider { from: 12; to: 30; suffix: " px"; value: page.size; onMoved: v => Prefs.set("read.text_size", v) }
        }
        SettingRow {
            title: "PDFs and EPUBs open in"
            hint: "Empty: Zathura (in your theme's colours) or the first reader found."
            line: false
            Field { implicitWidth: 300; value: Prefs.get("read.app", ""); placeholder: "zathura"; onEdited: v => Prefs.set("read.app", v) }
        }
    }
}
