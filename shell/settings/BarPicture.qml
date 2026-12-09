import QtQuick
import qs.services

// A drawing of the bar on its edge of the screen, in any position and shape.
// Small, it is the picture on a shape button; `detailed`, it is the real-size
// preview with dots, lamps and a clock. It follows the same rules as the bar.
Item {
    id: pic
    property string position: "top"
    property string shape: "island"
    property real thick: 7
    property real margin: 3
    property real corner: 4
    property bool detailed: false
    property int dots: 9
    property string clockText: "16:05"
    clip: true

    readonly property bool v: position === "left" || position === "right"
    readonly property bool far: position === "bottom" || position === "right"
    readonly property bool line: shape === "line"
    readonly property bool plated: shape === "strip" || shape === "pill" || shape === "capsule"
    readonly property real edge: v ? height : width
    readonly property real gap: shape === "strip" || line ? 0 : margin
    readonly property real inset: gap + (detailed ? 4 : 1)                        // free space at both ends
    readonly property real pad: detailed ? (shape === "strip" ? 6 : 4) : 1.5      // plate end to first piece
    readonly property real inner: detailed ? 14 : 3                               // padding inside a piece
    readonly property real dot: detailed ? 8 : 2.5
    readonly property real lineWidth: detailed ? 4 : 2
    readonly property real zone: line ? lineWidth : shape === "strip" ? thick : thick + margin
    readonly property real across: far ? (v ? width : height) - gap - thick : gap
    readonly property color fill: detailed ? Theme.surface : Theme.alpha(Theme.text, 0.2)
    readonly property color mark: detailed ? Theme.alpha(Theme.text, 0.55) : Theme.alpha(Theme.text, 0.7)

    // A piece of the bar: `along` the edge, `len` long
    component Piece: Rectangle {
        property real along
        property real len
        x: pic.v ? pic.across : along
        y: pic.v ? along : pic.across
        width: pic.v ? pic.thick : len
        height: pic.v ? len : pic.thick
        radius: Math.min(pic.corner, pic.thick / 2)
        color: pic.plated ? "transparent" : pic.fill
        border.width: pic.detailed && !pic.plated ? 1 : 0
        border.color: Theme.outline
    }
    component Stack: Grid {
        anchors.centerIn: parent
        rows: pic.v ? -1 : 1
        columns: pic.v ? 1 : -1
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
    }
    component Dot: Rectangle {
        property real stretch: 1
        width: pic.v ? pic.dot : pic.dot * stretch
        height: pic.v ? pic.dot * stretch : pic.dot
        radius: pic.dot / 2
        color: pic.mark
    }

    // A window, so it shows how much room the bar takes
    Rectangle {
        visible: !pic.detailed
        readonly property real keep: pic.zone + 2
        x: pic.position === "left" ? keep : 2
        y: pic.position === "top" ? keep : 2
        width: parent.width - 2 - (pic.v ? keep : 2)
        height: parent.height - 2 - (pic.v ? 2 : keep)
        radius: 4
        color: Theme.alpha(Theme.text, 0.07)
    }

    Piece {
        id: plate
        visible: pic.plated
        len: pic.shape === "strip" ? pic.edge
           : pic.shape === "pill" ? spaces.len + island.len + ends.len + pic.pad * 2
           : pic.edge - pic.inset * 2
        along: (pic.edge - len) / 2
        radius: pic.shape === "strip" ? 0 : Math.min(pic.corner, pic.thick / 2)
        color: pic.fill
        border.width: pic.detailed ? 1 : 0
    }

    Piece {
        id: spaces
        visible: !pic.line
        len: (pic.v ? spaceDots.height : spaceDots.width) + pic.inner * 2
        along: pic.plated ? plate.along + pic.pad : pic.inset
        Stack {
            id: spaceDots
            spacing: pic.detailed ? 7 : 1.5
            Repeater {
                model: pic.detailed ? pic.dots : 3
                Dot {
                    required property int index
                    stretch: index === 0 ? 3 : 1
                    color: index === 0 ? Theme.accent : Theme.alpha(Theme.text, pic.detailed && index >= 3 ? 0.2 : 0.55)
                }
            }
        }
    }

    // The island; on a plate it sits a little inside it
    Rectangle {
        id: island
        visible: !pic.line
        readonly property real sink: pic.plated ? (pic.detailed ? 3 : 1) : 0
        readonly property real t: pic.thick - sink * 2
        readonly property real len: pic.detailed ? (pic.v ? 64 : 150) : (pic.v ? 12 : 18)
        readonly property real shift: pic.shape === "pill" ? (spaces.len - ends.len) / 2 : 0
        readonly property real along: (pic.edge - len) / 2 + shift
        readonly property real c: pic.across + sink
        x: pic.v ? c : along
        y: pic.v ? along : c
        width: pic.v ? t : len
        height: pic.v ? len : t
        radius: Math.min(pic.corner, t / 2)
        color: pic.detailed ? (pic.plated ? Theme.mix(Theme.surface, Theme.bg, 0.5) : Theme.surface) : Theme.accent
        border.width: pic.detailed ? 1 : 0
        border.color: Theme.outline
        Stack {
            visible: pic.detailed
            spacing: 7
            Repeater {
                model: [Theme.working, Theme.needs, Theme.done]
                Dot { required property var modelData; color: modelData }
            }
        }
    }

    // Status and clock: one piece, or one each when segmented
    Grid {
        id: ends
        visible: !pic.line
        readonly property real len: pic.v ? height : width
        readonly property real along: pic.plated ? plate.along + plate.len - pic.pad - len : pic.edge - len - pic.inset
        x: pic.v ? pic.across : along
        y: pic.v ? along : pic.across
        rows: pic.v ? -1 : 1
        columns: pic.v ? 1 : -1
        spacing: pic.detailed ? 6 : 1.5
        Repeater {
            model: pic.shape === "segmented" ? [["dot"], ["dot"], ["clock"]] : [["dot", "dot", "clock"]]
            Rectangle {
                id: group
                required property var modelData
                width: pic.v ? pic.thick : things.width + pic.inner * 2
                height: pic.v ? things.height + pic.inner * 2 : pic.thick
                radius: Math.min(pic.corner, pic.thick / 2)
                color: pic.plated ? "transparent" : pic.fill
                border.width: pic.detailed && !pic.plated ? 1 : 0
                border.color: Theme.outline
                Stack {
                    id: things
                    spacing: pic.detailed ? 10 : 1.5
                    Repeater {
                        model: group.modelData
                        Item {
                            id: thing
                            required property string modelData
                            readonly property bool clock: modelData === "clock"
                            width: clock && pic.detailed ? time.implicitWidth : pic.v ? pic.dot : clock ? pic.dot * 2.4 : pic.dot
                            height: clock && pic.detailed ? time.implicitHeight : !pic.v ? pic.dot : clock ? pic.dot * 2.4 : pic.dot
                            Dot { visible: !time.visible; anchors.fill: parent }
                            Text {
                                id: time
                                visible: thing.clock && pic.detailed
                                // upright, the clock stacks: hours over minutes
                                text: pic.v ? pic.clockText.replace(/ .*/, "").replace(":", "\n") : pic.clockText
                                horizontalAlignment: Text.AlignHCenter
                                lineHeight: 0.95
                                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                        }
                    }
                }
            }
        }
    }

    // The line shape: workspaces, agents, then a volume meter, lying on the edge
    Rectangle {
        visible: pic.line
        width: pic.edge
        height: pic.lineWidth
        color: pic.detailed ? Theme.surface : Theme.alpha(Theme.text, 0.12)
        transformOrigin: Item.TopLeft
        rotation: pic.v ? 90 : 0
        x: pic.position === "left" ? height : pic.position === "right" ? pic.width : 0
        y: pic.position === "bottom" ? pic.height - height : 0

        readonly property real middle: pic.detailed ? 260 : width * 0.3
        readonly property real side: (width - middle) / 2 - (pic.detailed ? 8 : 2)
        readonly property real space: pic.detailed ? 4 : 1
        component Dash: Rectangle { height: parent.height; radius: height / 2 }

        Row {
            id: dashes
            spacing: parent.space
            readonly property int count: pic.detailed ? pic.dots : 4
            Repeater {
                model: dashes.count
                Dash {
                    required property int index
                    width: (dashes.parent.side - dashes.spacing * (dashes.count - 1)) / dashes.count
                    color: index === 0 ? Theme.accent : Theme.alpha(Theme.text, index < 3 ? 0.6 : 0.2)
                }
            }
        }
        Row {
            x: (parent.width - parent.middle) / 2
            spacing: parent.space
            Repeater {
                model: [Theme.working, Theme.needs, Theme.done]
                Dash {
                    required property var modelData
                    width: (parent.parent.middle - parent.spacing * 2) / 3
                    color: modelData
                }
            }
        }
        Dash {
            x: parent.width - parent.side
            width: parent.side
            color: Theme.alpha(Theme.text, 0.2)
            Dash { width: parent.width * 0.4; color: Theme.accent }
        }
    }
}
