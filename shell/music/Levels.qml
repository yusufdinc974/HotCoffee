import QtQuick
import qs.services

// Sound levels as a row of columns: square blocks that stack like an old hi-fi,
// plain bars, or falling peak caps. Only one number per column changes each
// frame (how far it reaches); the blocks themselves never move, so the GPU
// redraws the same few rectangles and the CPU does almost nothing.
Item {
    id: lv
    property int count: 48
    property string style: "blocks"      // blocks | bars | peaks
    property bool down: false            // grow from the top edge downwards
    property real cell: 6                // a block's height
    property real gap: 3                 // between blocks
    property real spacing: 4             // between columns
    property real gain: 1                // the intensity
    property bool outlined: true         // ink edges, like every retro piece
    property string colours: Settings.musicColour   // theme | fills | cover
    property color tint: Theme.accent
    // false: does not even read the levels (they change every frame), so a
    // hidden meter costs nothing
    property bool live: visible
    property real energy: live && Media.levels.length > 0 ? 1 : 0   // fades in and out with the music
    Behavior on energy { NumberAnimation { duration: 450 } }

    readonly property real barWidth: Math.max(1, (width - spacing * (count - 1)) / count)
    readonly property real step: cell + gap
    readonly property int rows: Math.max(1, Math.floor((height + gap) / step))

    function level(i) {
        if (!live) return 0
        const all = Media.levels, n = all.length
        if (n === 0) return 0
        // the low end sits on the left; a column shows the loudest of the bands it covers
        const from = Math.floor(i * n / count), to = Math.max(from + 1, Math.floor((i + 1) * n / count))
        let v = 0
        for (let k = from; k < to && k < n; k++) v = Math.max(v, all[k])
        return Math.max(0, Math.min(1, v * gain * energy))
    }
    function colourOf(i) {
        if (colours === "fills") return Theme.fill(Math.floor(i * Theme.fills.length / count))
        if (colours === "cover" && Media.artTinted) return Media.artTint
        return tint
    }

    Repeater {
        model: lv.count
        Item {
            id: col
            required property int index
            readonly property real v: lv.level(index)
            readonly property color c: lv.colourOf(index)
            // peaks fall slowly after a hit, like a meter's needle
            property real peak: 0
            onVChanged: peak = Math.max(v, peak - 0.025)

            x: index * (lv.barWidth + lv.spacing)
            width: lv.barWidth; height: lv.height

            // blocks: a fixed stack, cut to the level
            Item {
                visible: lv.style === "blocks"
                width: parent.width
                height: Math.round(col.v * lv.rows) * lv.step
                y: lv.down ? 0 : parent.height - height
                clip: true
                Column {
                    y: lv.down ? 0 : parent.height - height
                    spacing: lv.gap
                    Repeater {
                        model: lv.style === "blocks" ? lv.rows : 0
                        Rectangle {
                            width: col.width; height: lv.cell
                            color: col.c
                            border.width: lv.outlined ? Theme.line : 0
                            border.color: Theme.ink
                        }
                    }
                }
            }
            // bars: one flat column
            Rectangle {
                visible: lv.style === "bars" && height >= 1
                width: parent.width
                height: Math.round(col.v * parent.height)
                y: lv.down ? 0 : parent.height - height
                color: col.c
                border.width: lv.outlined ? Theme.line : 0
                border.color: Theme.ink
            }
            // peaks: a thin column and a cap that hangs on a moment
            Rectangle {
                visible: lv.style === "peaks"
                x: (parent.width - width) / 2
                width: Math.max(1, Math.round(parent.width / 4))
                height: Math.round(col.v * (parent.height - lv.cell))
                y: lv.down ? 0 : parent.height - height
                color: Theme.alpha(col.c, 0.55)
            }
            Rectangle {
                visible: lv.style === "peaks" && col.peak > 0.01
                width: parent.width; height: lv.cell
                y: lv.down ? Math.round(col.peak * (parent.height - lv.cell)) : parent.height - lv.cell - Math.round(col.peak * (parent.height - lv.cell))
                color: col.c
                border.width: lv.outlined ? Theme.line : 0
                border.color: Theme.ink
            }
        }
    }
}
