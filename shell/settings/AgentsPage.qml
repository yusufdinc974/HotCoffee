import QtQuick
import qs.services
import qs.agents
import qs.settings.controls

Page {
    id: page
    name: "agents"; icon: ""
    title: "Agents"
    blurb: "How your coding agents are drawn, and where they live."
    keys: ["agents.style", "agents.children", "agents.workspace", "agents.approve", "agents.sound", "agents.show_done", "agents.quiet_minutes"]

    readonly property string style: Prefs.get("agents.style", "cafe")

    // The two styles as pictures: click one to choose it
    Row {
        id: styles
        width: parent.width
        spacing: 14

        component StyleCard: Rectangle {
            id: card
            property string value
            property string label
            property string hint
            default property alias art: stage.data
            readonly property bool on: page.style === value

            width: (styles.width - 14) / 2; height: 176
            radius: 18
            color: Theme.mix(Theme.surface, Theme.bg, 0.45)
            border.width: on ? 3 : 1
            border.color: on ? Theme.accent : Theme.outline
            scale: hover.hovered && !on ? 1.02 : 1
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            Item { id: stage; x: 22; y: 28; width: 120; height: 120 }
            Column {
                x: 160
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 180
                spacing: 6
                Text {
                    text: card.label
                    font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    width: parent.width
                    text: card.hint
                    font.family: Theme.uiFont; font.pixelSize: 12
                    color: Theme.muted
                    wrapMode: Text.WordWrap
                }
                Rectangle {
                    height: 20; width: chosen.implicitWidth + 16; radius: 10
                    color: Theme.accent
                    opacity: card.on ? 1 : 0
                    Text {
                        id: chosen
                        anchors.centerIn: parent
                        text: "in use"
                        font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                        color: Theme.bg
                    }
                }
            }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Prefs.set("agents.style", card.value) }
        }

        StyleCard {
            value: "cafe"; label: "Coffee Bar"
            hint: "Every agent is a cup. Steam means working, a bell means it needs you."
            Cup { scale: 0.6; transformOrigin: Item.TopLeft; state_: "done"; tint: Theme.accent }
        }
        StyleCard {
            value: "studio"; label: "Studio"
            hint: "Every agent is a little robot with a picture of what it is doing."
            Robot { x: 6; scale: 0.6; transformOrigin: Item.TopLeft; state_: "done"; tint: Theme.accent }
        }
    }

    Section {
        SettingRow {
            title: "Little ones"
            hint: "Helpers and threads of an agent: tucked against it, or each with its own place."
            Segmented {
                model: [{ value: "folded", label: "Folded" }, { value: "open", label: "Open" }]
                value: Prefs.get("agents.children", "folded")
                onPicked: v => Prefs.set("agents.children", v)
            }
        }
        SettingRow {
            title: "Agents workspace"
            hint: "The workspace that shows the agents instead of windows."
            line: false
            Stepper { from: 1; to: 10; value: Prefs.get("agents.workspace", 2); onMoved: v => Prefs.set("agents.workspace", v) }
        }
    }

    Section {
        SettingRow {
            title: "Allow or Deny on the desktop"
            hint: "When an agent asks for permission, answer it from its cup or the island."
            Toggle { on: Prefs.get("agents.approve", true); onToggled: v => Prefs.set("agents.approve", v) }
        }
        SettingRow {
            title: "Chime"
            hint: "A soft sound when an agent newly needs you or fails."
            Toggle { on: Prefs.get("agents.sound", true); onToggled: v => Prefs.set("agents.sound", v) }
        }
        SettingRow {
            title: "Show when one finishes"
            hint: "The island opens for a moment when an agent is done."
            Toggle { on: Prefs.get("agents.show_done", true); onToggled: v => Prefs.set("agents.show_done", v) }
        }
        SettingRow {
            title: "Quiet after"
            hint: "Minutes without a sign of life before a working agent is marked quiet."
            line: false
            Stepper { from: 1; to: 120; value: Prefs.get("agents.quiet_minutes", 10); onMoved: v => Prefs.set("agents.quiet_minutes", v) }
        }
    }
}
