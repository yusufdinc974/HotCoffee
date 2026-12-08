//@ pragma UseQApplication
import Quickshell
import QtQuick
import qs.bar
import qs.island
import qs.agents
import qs.launcher

// One program draws the whole interface: the corner chips and the island.
ShellRoot {
    Launcher {}   // one for all screens: it opens on the focused one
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
}
