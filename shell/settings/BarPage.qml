import QtQuick
import qs.services
import qs.retro
import qs.settings.controls

Page {
    id: page
    name: "bar"; icon: ""
    title: "Bar"
    blurb: "Where the bar sits, its shape, and the island in the middle of it."
    keys: ["bar.position", "bar.shape", "bar.height", "bar.margin", "bar.radius", "bar.workspaces", "bar.volume_step", "sound.apps", "sound.app_rows", "bar.clock24h", "bar.tray", "bar.system"]

    readonly property int barHeight: Prefs.get("bar.height", 28)
    readonly property int barMargin: Prefs.get("bar.margin", 6)
    readonly property int barRadius: Prefs.get("bar.radius", 0)
    readonly property int dots: Prefs.get("bar.workspaces", 9)
    readonly property bool clock24h: Prefs.get("bar.clock24h", true)
    readonly property bool tray: Prefs.get("bar.tray", true)
    readonly property bool system: Prefs.get("bar.system", false)
    readonly property string position: Prefs.get("bar.position", "top")
    readonly property string shape: Prefs.get("bar.shape", "strip")
    readonly property var shapeHints: ({
        island: "Chips at the two ends and the island between them.",
        strip: "A classic bar from edge to edge.",
        segmented: "Floating pieces: one for each thing.",
        pill: "One floating pill in the middle, like a dock.",
        capsule: "A rounded bar with a gap all around it.",
        line: "Only a thin line of colour. The island still opens from its middle."
    })
    readonly property bool upright: position === "left" || position === "right"

    // A picture of that edge of the screen, in real size
    Rectangle {
        id: scene
        width: parent.width; height: page.upright ? 300 : 104
        radius: 18
        color: Theme.bg
        border.width: 1; border.color: Theme.outline
        clip: true
        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        BarPicture {
            anchors.fill: parent
            detailed: true
            position: page.position; shape: page.shape
            thick: page.barHeight; margin: page.barMargin; corner: page.barRadius
            dots: page.dots
            clockText: page.clock24h ? "16:05" : "4:05 PM"
        }
        Text {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: page.upright ? 0 : page.position === "bottom" ? -30 : 30
            text: "Preview"
            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Medium
            color: Theme.muted
        }
    }

    Section {
        SettingRow {
            title: "Position"
            hint: "Which edge of the screen the bar sits on."
            Segmented {
                model: [{ value: "top", label: "Top" }, { value: "bottom", label: "Bottom" },
                        { value: "left", label: "Left" }, { value: "right", label: "Right" }]
                value: page.position
                onPicked: v => Prefs.set("bar.position", v)
            }
        }
        // Shape: six small pictures to pick from
        Item {
            width: parent.width
            implicitHeight: shapes.y + shapes.height + 16
            Column {
                x: 20; y: 11
                spacing: 2
                Text {
                    text: "Shape"
                    font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    text: page.shapeHints[page.shape] ?? ""
                    font.family: Theme.uiFont; font.pixelSize: 12
                    color: Theme.muted
                }
            }
            Row {
                id: shapes
                x: 20; y: 58
                spacing: 10
                Repeater {
                    model: [{ value: "island", label: "Island" }, { value: "strip", label: "Strip" },
                            { value: "segmented", label: "Segmented" }, { value: "pill", label: "Pill" },
                            { value: "capsule", label: "Capsule" }, { value: "line", label: "Line" }]
                    Rectangle {
                        id: card
                        required property var modelData
                        readonly property bool on: page.shape === modelData.value
                        width: (shapes.parent.width - 40 - shapes.spacing * 5) / 6
                        height: 104; radius: 16
                        color: on ? Theme.alpha(Theme.accent, 0.16) : cardHover.hovered ? Theme.faint : "transparent"
                        border.width: on ? 2 : 1
                        border.color: on ? Theme.accent : Theme.outline
                        Behavior on color { ColorAnimation { duration: 160 } }

                        // a tiny screen with the bar on it
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 10
                            width: Math.min(96, parent.width - 16); height: 60; radius: 8
                            color: Theme.bg
                            border.width: 1; border.color: Theme.outline
                            BarPicture {
                                anchors.fill: parent; anchors.margins: 3
                                position: page.position; shape: card.modelData.value
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 9
                            text: card.modelData.label
                            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: card.on ? Theme.accent : Theme.text
                        }
                        HoverHandler { id: cardHover; cursorShape: Qt.PointingHandCursor }
                        activeFocusOnTab: true
                        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Prefs.set("bar.shape", card.modelData.value); event.accepted = true } }
                        FocusRing {}
                        TapHandler { onTapped: Prefs.set("bar.shape", card.modelData.value) }
                    }
                }
            }
            Rectangle {
                x: 20; width: parent.width - 40; height: 1
                anchors.bottom: parent.bottom
                color: Theme.outline
            }
        }
        SettingRow {
            title: "Height"
            hint: "How thick the bar and the island are."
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
            title: "Volume step"
            hint: "How much one turn of the mouse wheel over the bar's volume changes it."
            Stepper { from: 1; to: 20; implicitWidth: 120; value: Prefs.get("bar.volume_step", 5); label: v => v + "%"; onMoved: v => Prefs.set("bar.volume_step", v) }
        }
        SettingRow {
            title: "Apps in quick settings"
            hint: "A volume slider for each app playing sound, under the speakers (Super + I, or a right click on the bar's volume)."
            Toggle { on: Prefs.get("sound.apps", true); onToggled: v => Prefs.set("sound.apps", v) }
        }
        SettingRow {
            title: "App sliders before scrolling"
            hint: "With more apps playing than this, the list scrolls."
            Stepper { from: 2; to: 10; implicitWidth: 120; value: Prefs.get("sound.app_rows", 4); onMoved: v => Prefs.set("sound.app_rows", v) }
        }
        SettingRow {
            title: "24-hour clock"
            hint: "16:05 instead of 4:05 PM."
            Toggle { on: page.clock24h; onToggled: v => Prefs.set("bar.clock24h", v) }
        }
        SettingRow {
            title: "App icons"
            hint: "Apps that sit in the tray, like Steam or Discord."
            Toggle { on: page.tray; onToggled: v => Prefs.set("bar.tray", v) }
        }
        SettingRow {
            title: "CPU, memory and temperature"
            hint: "Small live numbers next to the clock."
            line: false
            Toggle { on: page.system; onToggled: v => Prefs.set("bar.system", v) }
        }
    }
}
