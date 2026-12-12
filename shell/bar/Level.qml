import QtQuick
import Quickshell
import qs.services

// The player in the bar: level, a short XP bar and the streak. A click opens
// the Quest log. Hidden with the game off.
Grid {
    id: lv
    readonly property bool vertical: BarLayout.vertical
    columns: vertical ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
    spacing: 7
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    Text {
        text: lv.vertical ? "L" + Game.level : "Lv " + Game.level
        font.family: Theme.monoFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.barInk
    }
    Rectangle {
        visible: !lv.vertical
        width: 44; height: 8
        color: Theme.barPaper; border.width: Theme.line; border.color: Theme.barInk
        Rectangle { x: 2; y: 2; height: parent.height - 4; width: Math.max(0, (parent.width - 4) * Math.min(1, Game.progress)); color: Theme.barInk }
    }
    Text {
        visible: Game.streak > 0
        text: lv.vertical ? Game.streak + "d" : Game.streak + "d streak"
        font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.barInk
    }
    TapHandler { onTapped: Quickshell.execDetached([Theme.riceId, "quest", "toggle"]) }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
