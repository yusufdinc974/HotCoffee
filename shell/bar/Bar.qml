import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.music

// The bar: workspaces at one end, status and clock at the other, and room in
// the middle for the island (its own window). It can sit on any edge and take
// one of six shapes; see BarLayout. The window itself is invisible and lets
// clicks through; it reserves the space so windows do not sit under the bar.
PanelWindow {
    id: bar
    readonly property bool v: BarLayout.vertical
    readonly property string shape: BarLayout.shape

    anchors {
        top: BarLayout.position !== "bottom"
        bottom: BarLayout.position !== "top"
        left: BarLayout.position !== "right"
        right: BarLayout.position !== "left"
    }
    implicitHeight: BarLayout.zone     // counts on a top or bottom edge
    implicitWidth: BarLayout.zone      // counts on a left or right edge
    exclusiveZone: BarLayout.zone
    color: "transparent"
    visible: Modes.barShown      // focus, zen and cinema put the bar away (shell/modes draws what replaces it)
    WlrLayershell.namespace: Theme.riceId + "-bar"

    Region {
        id: pieces
        Region { item: plate }
        Region { item: start }
        Region { item: end }
    }
    // the line is so thin that all of it takes clicks
    mask: BarLayout.line ? null : pieces

    readonly property real edge: v ? height : width                   // how long the screen edge is
    readonly property real across: BarLayout.far ? 0 : BarLayout.gap  // from the window's near side to the pieces
    readonly property real inset: BarLayout.gap + 4                   // free space at both ends of the edge
    readonly property real pad: shape === "strip" ? 6 : 4             // from the end of a plate to the first piece

    // The plate's hard shadow (not for the edge-to-edge strip)
    Rectangle {
        visible: plate.visible && bar.shape !== "strip"
        readonly property int kick: Math.round(Media.kick * 3)   // the beat pushes the shadow out
        x: plate.x + 3 + kick; y: plate.y + 3 + kick; width: plate.width; height: plate.height
        color: Theme.shadow
    }
    // Strip, capsule and pill: one plate under all the pieces
    Rectangle {
        id: plate
        visible: BarLayout.plated
        readonly property real len: !BarLayout.plated ? 0
            : bar.shape === "strip" ? bar.edge
            : bar.shape === "pill" ? start.len + BarLayout.islandLen + end.len + bar.pad * 2
            : bar.edge - bar.inset * 2
        readonly property real from: Math.round((bar.edge - len) / 2)
        x: bar.v ? bar.across : from
        y: bar.v ? from : bar.across
        width: bar.v ? BarLayout.thick : len
        height: bar.v ? len : BarLayout.thick
        radius: bar.shape === "strip" ? 0 : Math.min(Settings.barRadius, BarLayout.thick / 2)
        color: Theme.barPaper
        border.width: bar.shape === "strip" ? 0 : Theme.line
        border.color: Theme.barInk

        // An edge-to-edge strip only needs a line on the side that faces the windows
        Rectangle {
            visible: bar.shape === "strip"
            color: Theme.barInk
            width: bar.v ? 1 : parent.width
            height: bar.v ? parent.height : 1
            x: bar.v && !BarLayout.far ? parent.width - 1 : 0
            y: !bar.v && !BarLayout.far ? parent.height - 1 : 0
        }
    }
    // In a pill the island's slot is not in the middle of the screen: tell the island
    Binding {
        target: BarLayout
        property: "islandShift"
        value: bar.shape === "pill" ? Math.round((start.len - end.len) / 2) : 0
    }

    Chip {
        id: start
        visible: !BarLayout.line
        bare: BarLayout.plated
        readonly property real along: BarLayout.plated ? plate.from + bar.pad : bar.inset
        x: bar.v ? bar.across : along
        y: bar.v ? along : bar.across
        Workspaces {}
    }

    // Status and clock: one chip, or one chip each when segmented
    Grid {
        id: end
        visible: !BarLayout.line
        readonly property real len: bar.v ? height : width
        readonly property real along: BarLayout.plated ? plate.from + plate.len - bar.pad - len : bar.edge - len - bar.inset
        x: bar.v ? bar.across : along
        y: bar.v ? along : bar.across
        columns: bar.v ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
        spacing: 6

        // while music plays: a small level meter (Settings > Music puts it here or in the island)
        Chip {
            visible: Media.effectsOn && Settings.musicMeter === "bar" && Media.levels.length > 0
            bare: BarLayout.plated
            Levels {
                width: bar.v ? 14 : 44; height: bar.v ? 40 : Settings.barHeight - 12
                count: bar.v ? 4 : 9; cell: 2; gap: 1; spacing: 2
                style: "bars"
                outlined: false
                colours: "theme"
                tint: Theme.barInk
                gain: 0.5 + 0.8 * Settings.musicIntensity
            }
        }
        Chip {
            visible: tray.shown
            bare: BarLayout.plated
            Tray { id: tray }
        }
        Chip {
            visible: Game.on
            bare: BarLayout.plated
            Level {}
        }
        Repeater {
            model: bar.shape === "segmented" ? [["priv"], ["focus"], ["dnd"], ["kbd"], ["sys"], ["weather"], ["upd"], ["vpn"], ["net"], ["vol"], ["bat"], ["clock"]] : [["priv", "focus", "dnd", "kbd", "sys", "weather", "upd", "vpn", "net", "vol", "bat", "clock"]]
            Chip {
                id: chip
                required property var modelData
                visible: status.shown
                bare: BarLayout.plated
                Status { id: status; parts: chip.modelData }
            }
        }
    }

    Line {
        visible: BarLayout.line
        length: bar.edge
        transformOrigin: Item.TopLeft
        rotation: bar.v ? 90 : 0
        x: bar.v ? BarLayout.lineWidth : 0
    }
}
