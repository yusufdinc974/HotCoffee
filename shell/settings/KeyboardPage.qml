import QtQuick
import qs.services
import qs.settings.controls

Page {
    id: page
    name: "keyboard"; icon: ""
    title: "Keyboard"
    blurb: "Which letters your keys type."
    keys: ["keyboard.layout", "keyboard.variant"]

    property alias listOpen: picker.open
    readonly property string layout: Prefs.get("keyboard.layout", "us")
    readonly property string variant: Prefs.get("keyboard.variant", "")

    // A variant belongs to one layout, so a new layout starts without one.
    function pick(layout) {
        Prefs.set("keyboard.layout", layout)
        if (page.variant !== "") Prefs.set("keyboard.variant", "")
    }

    Section {
        SettingRow {
            title: "Layout"
            hint: "The language printed on your keys."
            Dropdown {
                id: picker
                implicitWidth: 320
                columns: 2
                value: page.layout
                model: [
                    { value: "us", label: "English (US)" }, { value: "gb", label: "English (UK)" },
                    { value: "tr", label: "Türkçe" },       { value: "de", label: "Deutsch" },
                    { value: "fr", label: "Français" },     { value: "es", label: "Español" },
                    { value: "it", label: "Italiano" },     { value: "pt", label: "Português" },
                    { value: "nl", label: "Nederlands" },   { value: "pl", label: "Polski" },
                    { value: "se", label: "Svenska" },      { value: "ru", label: "Русский" },
                ]
                onPicked: v => page.pick(v)
            }
        }
        SettingRow {
            title: "Another layout"
            hint: "Not in the list? Type its short code, like ch or jp, then press Enter."
            Field { implicitWidth: 320; value: page.layout; placeholder: "us"; onEdited: v => { if (v !== "") page.pick(v) } }
        }
        SettingRow {
            title: "Variant"
            hint: "A flavour of the layout, like f for Turkish F or dvorak. Empty is the usual one."
            line: false
            Field { implicitWidth: 320; value: page.variant; placeholder: "usual"; onEdited: v => Prefs.set("keyboard.variant", v) }
        }
    }

    Text {
        x: 20
        width: parent.width - 40
        text: "A code that does not exist leaves the keyboard on its last working layout."
        font.family: Theme.uiFont; font.pixelSize: 12
        color: Theme.muted
        wrapMode: Text.WordWrap
    }
}
