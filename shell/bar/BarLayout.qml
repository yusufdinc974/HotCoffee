pragma Singleton
import Quickshell
import QtQuick
import qs.services

// Where the bar sits and what shape it has, worked out once so the bar and
// the island agree. "Along" means along the screen edge, "across" away from it.
Singleton {
    readonly property string position: Settings.barPosition   // top | bottom | left | right
    readonly property string shape: Settings.barShape         // island | strip | segmented | pill | capsule | line
    readonly property bool vertical: Settings.barVertical
    readonly property bool far: position === "bottom" || position === "right"   // the edge where x or y is largest
    readonly property bool line: shape === "line"
    // strip, pill and capsule are one plate that the pieces sit on
    readonly property bool plated: shape === "strip" || shape === "pill" || shape === "capsule"

    readonly property int thick: Settings.barHeight
    readonly property int lineWidth: 4
    readonly property int zone: Settings.barZone
    // empty space between the screen edge and the pieces
    readonly property int gap: shape === "strip" || line ? 0 : Settings.barMargin

    // The island is its own window. On a plate it sits a little inside it.
    readonly property int islandInset: plated ? 3 : 0
    readonly property int islandThick: line ? lineWidth : thick - islandInset * 2
    readonly property int islandGap: gap + islandInset
    readonly property int lineIsland: 260      // the stretch of the line that shows the agents

    property real islandLen: 120     // the closed island's length; the island tells us
    property real islandShift: 0     // how far from the middle its slot is; the bar tells us (pill)
}
