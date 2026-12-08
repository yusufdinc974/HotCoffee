import QtQuick
import qs.services
import qs.settings.controls

Page {
    id: page
    name: "bar"; icon: ""
    title: "Bar"
    blurb: "The chips in the corners and the island between them."
    keys: ["bar.height", "bar.margin", "bar.radius", "bar.workspaces", "bar.clock24h"]

    readonly property int barHeight: Prefs.get("bar.height", 34)
    readonly property int barMargin: Prefs.get("bar.margin", 8)
    readonly property int barRadius: Prefs.get("bar.radius", 17)
    readonly property int dots: Prefs.get("bar.workspaces", 9)
    readonly property bool clock24h: Prefs.get("bar.clock24h", true)

    // A picture of the top of the screen, in real size
    Rectangle {
        id: scene
        width: parent.width; height: 104
        radius: 18
        color: Theme.bg
        border.width: 1; border.color: Theme.outline
        clip: true

        component MiniChip: Rectangle {
            y: page.barMargin
            height: page.barHeight
            radius: Math.min(page.barRadius, height / 2)
            color: Theme.surface
            border.width: 1; border.color: Theme.outline
            Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        }

        MiniChip {
            x: page.barMargin + 4
            width: dotRow.implicitWidth + 28
            Row {
                id: dotRow
                anchors.centerIn: parent
                spacing: 8
                Repeater {
                    model: page.dots
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: index === 0 ? 22 : 8; height: 8; radius: 4
                        color: index === 0 ? Theme.accent : Theme.alpha(Theme.text, index < 3 ? 0.55 : 0.2)
                    }
                }
            }
        }
        MiniChip {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 150
            Row {
                anchors.centerIn: parent
                spacing: 7
                Repeater {
                    model: [Theme.working, Theme.needs, Theme.done]
                    Rectangle { required property var modelData; width: 8; height: 8; radius: 4; color: modelData }
                }
            }
        }
        MiniChip {
            x: parent.width - width - page.barMargin - 4
            width: clock.implicitWidth + 28
            Text {
                id: clock
                anchors.centerIn: parent
                text: page.clock24h ? "16:05" : "4:05 PM"
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                color: Theme.text
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 8
            text: "Preview"
            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Medium
            color: Theme.muted
        }
    }

    Section {
        SettingRow {
            title: "Position"
            hint: "Where the bar sits. More layouts are coming."
            enabled: false
            Segmented { model: [{ value: "top", label: "Top" }, { value: "soon", label: "More soon" }]; value: "top"; enabled: false }
        }
        SettingRow {
            title: "Height"
            hint: "How thick the chips and the island are."
            Slider { from: 24; to: 56; value: page.barHeight; onMoved: v => Prefs.set("bar.height", v) }
        }
        SettingRow {
            title: "Distance from the edge"
            hint: "The gap between the bar and the edge of the screen."
            Slider { from: 0; to: 30; value: page.barMargin; onMoved: v => Prefs.set("bar.margin", v) }
        }
        SettingRow {
            title: "Corner roundness"
            hint: "0 is square, a high number makes pills."
            Slider { from: 0; to: 28; value: page.barRadius; onMoved: v => Prefs.set("bar.radius", v) }
        }
        SettingRow {
            title: "Workspace dots"
            hint: "How many workspaces the left chip shows."
            Stepper { from: 1; to: 10; value: page.dots; onMoved: v => Prefs.set("bar.workspaces", v) }
        }
        SettingRow {
            title: "24-hour clock"
            hint: "16:05 instead of 4:05 PM."
            line: false
            Toggle { on: page.clock24h; onToggled: v => Prefs.set("bar.clock24h", v) }
        }
    }
}
