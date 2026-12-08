import QtQuick
import Quickshell
import qs.services
import qs.agents

Page {
    id: page
    name: "about"; icon: ""
    title: "About"
    blurb: "What this is and where it keeps things."

    readonly property var words: Prefs.version.split(" ")
    readonly property string product: words.length > 1 ? words.slice(0, -1).join(" ") : "HotCoffee"
    readonly property string release: words.length > 1 ? words[words.length - 1] : "dev"

    component Value: Text {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        width: Math.min(implicitWidth, 400)
        elide: Text.ElideLeft          // a long path keeps its end, the part that matters
        font.family: Theme.monoFont; font.pixelSize: 12
        color: Theme.text
    }

    Section {
        Item {
            width: parent.width; height: 150
            Cup { x: 26; y: 16; scale: 0.6; transformOrigin: Item.TopLeft; state_: "done"; tint: Theme.accent }
            Column {
                x: 170
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 190
                spacing: 4
                Text {
                    text: page.product
                    font.family: Theme.uiFont; font.pixelSize: 30; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    width: parent.width
                    text: "A Hyprland desktop built around AI coding agents and your own projects."
                    font.family: Theme.uiFont; font.pixelSize: 13
                    color: Theme.muted
                    wrapMode: Text.WordWrap
                }
            }
        }
    }

    Section {
        SettingRow {
            title: "Version"
            hint: "The exact build you are running."
            Value { text: page.release }
        }
        SettingRow {
            title: "Project"
            hint: "Source code, issues and new themes."
            Value { text: "github.com/yusufdinc974/HotCoffee" }
        }
        SettingRow {
            title: "Settings file"
            hint: "Everything in this window is saved here. You can edit it by hand: changes show at once."
            Value { text: Settings.path.replace(Quickshell.env("HOME"), "~") }
        }
        SettingRow {
            title: "From a terminal"
            hint: "Every setting also has a command. \"unset\" brings a default back."
            line: false
            Value { text: Prefs.cli + " set bar.height 40" }
        }
    }
}
