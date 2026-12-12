//@ pragma UseQApplication
//@ pragma IconTheme Adwaita
import Quickshell
import QtQuick
import qs.bar
import qs.island
import qs.agents
import qs.launcher
import qs.settings
import qs.lock
import qs.power
import qs.desk
import qs.notifications
import qs.osd
import qs.retro
import qs.game

// One program draws the whole interface: the corner chips and the island.
ShellRoot {
    Launcher {}   // one for all screens: it opens on the focused one
    SettingsWindow {}   // one for the whole desktop, on the default screen
    Party { id: party }   // the agents, in a real window you can move
    QuestLog {}           // quests, XP, badges (or a plain to-do list with the game off)
    CalendarWindow {}     // the calendar, over khal
    Lock { id: lock }
    PowerMenu { onLock: lock.lock() }
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Backdrop { screen: perScreen.modelData }   // first: the pages are drawn over it
            Bar    { screen: perScreen.modelData }
            HomePage     { screen: perScreen.modelData }
            ProjectsPage { screen: perScreen.modelData }
            Island { screen: perScreen.modelData; onOpenBoard: key => party.show(key); onDeck: party.visible }
        }
    }
    Notifications {}   // pop-ups and the centre, on the screen you are looking at
    Osd {}             // volume and brightness pill
}
