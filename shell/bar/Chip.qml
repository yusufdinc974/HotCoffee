import QtQuick
import qs.services

// A small rounded panel: the building block of the bar.
// On a left or right bar it stands upright and its content stacks.
Rectangle {
    id: chip
    default property alias content: row.data
    property int padding: 14
    property bool vertical: BarLayout.vertical
    property bool bare: false          // no panel of its own: it sits on a plate
    readonly property real len: vertical ? height : width

    implicitHeight: vertical ? row.implicitHeight + padding * 2 : Settings.barHeight
    implicitWidth: vertical ? Settings.barHeight : row.implicitWidth + padding * 2
    radius: Math.min(Settings.barRadius, (vertical ? width : height) / 2)
    color: bare ? "transparent" : Theme.panel
    border.width: bare ? 0 : 1
    border.color: Theme.outline

    Grid {
        id: row
        anchors.centerIn: parent
        rows: chip.vertical ? -1 : 1
        columns: chip.vertical ? 1 : -1
        spacing: 12
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
    }
}
