import QtQuick
import qs.services
import qs.retro

// A small retro box: the building block of the bar. Ink outline, paper fill
// and a hard shadow. On a left or right bar it stands upright and its content stacks.
Box {
    id: chip
    default property alias content: row.data
    property int padding: 12
    property bool vertical: BarLayout.vertical
    property bool bare: false          // no box of its own: it sits on a plate
    readonly property real len: vertical ? height : width

    implicitHeight: vertical ? row.implicitHeight + padding * 2 : Settings.barHeight
    implicitWidth: vertical ? Settings.barHeight : row.implicitWidth + padding * 2
    fill: bare ? "transparent" : Theme.barPaper
    outline: bare ? 0 : Theme.line
    outlineColor: Theme.barInk
    drop: bare ? 0 : 3 + Math.round(Media.kick * 3)   // the beat pushes the shadow out (Settings > Music)

    Grid {
        id: row
        anchors.centerIn: parent
        columns: chip.vertical ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
        spacing: 12
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
    }
}
