//@ pragma UseQApplication
import Quickshell
import QtQuick
import qs.bar
import qs.island

// One program draws the whole interface: the corner chips and the island.
ShellRoot {
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Bar    { screen: perScreen.modelData }
            Island { screen: perScreen.modelData }
        }
    }
}
