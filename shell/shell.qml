//@ pragma UseQApplication
//@ pragma IconTheme Adwaita
import Quickshell
import QtQuick
import qs.bar
import qs.island
import qs.agents
import qs.notifications
import qs.osd

// One program draws the whole interface: the corner chips and the island.
ShellRoot {
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Bar    { screen: perScreen.modelData }
            Desk   { screen: perScreen.modelData }
            Board  { id: board; screen: perScreen.modelData }
            Island { screen: perScreen.modelData; onOpenBoard: key => board.show(key) }
        }
    }
    Notifications {}   // pop-ups and the centre, on the screen you are looking at
    Osd {}             // volume and brightness pill
}
