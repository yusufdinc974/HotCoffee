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
import qs.notifications
import qs.osd
import qs.retro
import qs.game
import qs.wallpapers
import qs.modes
import qs.media
import qs.places
import qs.quick
import qs.overview
import qs.music

// One program draws the whole interface: the corner chips and the island.
ShellRoot {
    Wallpapers {}   // the wallpaper picker, and the shuffle timer
    ThemePicker {}  // the theme picker, Super + Shift + T
    Launcher {}   // one for all screens: it opens on the focused one
    LaunchPad { id: launchPad }  // "New agent": who, where, and a first prompt
    SettingsWindow {}   // one for the whole desktop, on the default screen
    Party { id: party; onNewAgent: launchPad.open("", "", "") }   // the agents, in a real window you can move
    QuestLog {}           // quests, XP, badges (or a plain to-do list with the game off)
    MediaWindow {}        // what is playing, and the games shelf
    ProjectsWindow {      // a card per repository: layouts, Godot, agents, Toolkit
        onStartAgent: path => launchPad.open("", path, "")
        onOpenToolkit: party.showPanel("toolkit")
    }
    SchoolWindow {}
    ReadWindow {}
    NoteWindow {}
    Overview {}          // Super + Tab
    Switcher {}          // Alt + Tab
    QuickSettings {}      // Wi-Fi, Bluetooth, sound, night light: Super + I
    UpdatesWindow {}      // what can be updated: Super + U
    CaptureWindow {}      // screenshots, text, colour, recording: Super + X
    ClipWindow {}         // clipboard history: Super + Shift + V
    FocusWindow {}        // focus timer (Pomodoro): Super + H
    SnapWindow {}         // workspace snapshots: Super + Y
    ReaderWindow {}       // comics and AO3 works, from the reading corner
    GameWatch {}          // a game window opens: game mode; the last one closes: back to normal
    NetworkWindow {}      // Wi-Fi and Bluetooth in full, and pairing codes: Super + Shift + I
    KeysWindow {}         // the key sheet, Super + K
    CalendarWindow {}     // the calendar, over khal
    Lock { id: lock }
    PowerMenu { onLock: lock.lockAs("") }
    ModeMenu {}   // Super + M: normal, focus, zen, meeting, cinema, game
    Variants {
        model: Quickshell.screens
        Scope {
            id: perScreen
            required property var modelData
            Backdrop { screen: perScreen.modelData }   // first: the pages are drawn over it
            Visualiser { screen: perScreen.modelData } // music levels behind the windows, while a song plays
            Turntable  { screen: perScreen.modelData } // a record player with the song's cover
            Bar    { screen: perScreen.modelData }
            Island { screen: perScreen.modelData; onOpenBoard: key => party.show(key); onDeck: party.visible }
            ModeLayer { screen: perScreen.modelData }   // focus line, zen glow, meeting chip
        }
    }
    Notifications {}   // pop-ups and the centre, on the screen you are looking at
    Osd {}             // volume and brightness pill
    NowCard {}         // a small card in a corner when the song changes
}
