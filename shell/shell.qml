//@ pragma UseQApplication
import Quickshell
import QtQuick
import qs.bar
import qs.island
import qs.agents
import qs.desk

// One program draws the whole interface: the corner chips and the island.
ShellRoot {
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Bar    { screen: perScreen.modelData }
            Desk   { screen: perScreen.modelData }
            HomePage     { screen: perScreen.modelData }
            ProjectsPage { screen: perScreen.modelData }
            Board  { id: board; screen: perScreen.modelData }
            Island { screen: perScreen.modelData; onOpenBoard: key => board.show(key) }
        }
    }
}
