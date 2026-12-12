import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.services
import qs.retro

// A small "now playing" card that slides in from a corner when the song
// changes, then leaves by itself. It never takes the keys (you may be typing);
// a click on it opens the Media window, which Super + P also opens.
PanelWindow {
    id: win
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    readonly property string corner: Settings.musicCard
    readonly property bool onTop: corner.startsWith("top")
    readonly property bool onRight: corner.endsWith("right")
    anchors { top: win.onTop; bottom: !win.onTop; right: win.onRight; left: !win.onRight }
    margins { top: 10; bottom: 10; left: 10; right: 10 }
    implicitWidth: 340
    implicitHeight: 118
    color: "transparent"
    mask: Region { item: card }
    visible: shown || away.running
    WlrLayershell.namespace: Theme.riceId + "-nowplaying"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property var player: Media.player
    property bool shown: false
    readonly property string song: Media.hasTrack ? (player.trackTitle ?? "") + "|" + (player.trackArtist ?? "") : ""

    // with the demo running and no song, it shows a stand-in so the card can be seen
    readonly property bool stand: !Media.hasTrack && Media.demo
    function show() {
        if (!Media.hasTrack && !Media.demo) return
        shown = true
        stay.restart()
    }
    // A new song while one plays; not the one already playing when the shell starts
    property bool settled: false
    Timer { running: true; interval: 4000; onTriggered: win.settled = true }
    onSongChanged: {
        if (song !== "" && settled && Media.playing && corner !== "off" && Settings.musicEffects
                && !Settings.musicPausedByMode && !Notifs.quiet)
            Qt.callLater(show)   // let the cover and artist arrive too
    }
    Timer { id: stay; interval: 6000; onTriggered: win.shown = false }
    Timer { id: away; interval: 300 }
    onShownChanged: if (!shown) away.restart()

    IpcHandler {
        target: "nowplaying"
        function open(): void  { win.show() }
        function close(): void { win.shown = false }
    }

    Item {
        id: slot
        anchors.fill: parent
        clip: true
        Box {
            id: card
            width: parent.width - Theme.drop; height: parent.height - Theme.drop
            fill: Theme.paper
            // slides in from its side of the screen
            x: win.shown ? 0 : (win.onRight ? slot.width : -slot.width)
            Behavior on x { NumberAnimation { duration: 260; easing.type: win.shown ? Easing.OutCubic : Easing.InCubic } }

            // title bar like every window
            Rectangle {
                id: titleBar
                x: Theme.line; y: Theme.line
                width: parent.width - Theme.line * 2; height: 20
                color: Theme.titleFill
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.bottomMargin: Theme.line
                    spacing: 8
                    Stripes { Layout.fillWidth: true }
                    Text { text: "Now playing"; font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.ink }
                    Stripes { Layout.fillWidth: true }
                }
            }
            RowLayout {
                anchors { left: parent.left; right: parent.right; top: titleBar.bottom; bottom: parent.bottom; margins: 10 }
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 64; Layout.preferredHeight: 64
                    color: Theme.fill(3); border.width: Theme.line; border.color: Theme.ink
                    clip: true
                    Image {
                        anchors.fill: parent; anchors.margins: Theme.line
                        source: win.shown || win.visible ? (win.player?.trackArtUrl ?? "") : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 128; sourceSize.height: 128
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        Layout.fillWidth: true
                        text: win.stand ? "Demo levels" : (win.player?.trackTitle ?? "")
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.ink
                    }
                    Text {
                        Layout.fillWidth: true
                        text: win.stand ? "hotcoffee music demo" : (win.player?.trackArtist ?? "")
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 11
                        color: Theme.mix(Theme.ink, Theme.paper, 0.35)
                    }
                    Levels {
                        Layout.fillWidth: true; Layout.preferredHeight: 14
                        count: 24; cell: 2; gap: 1; spacing: 2
                        live: win.visible
                        style: "bars"
                        outlined: false
                        colours: Settings.musicColour === "cover" ? "cover" : "theme"
                        gain: 0.5 + 0.8 * Settings.musicIntensity
                    }
                }
            }
            TapHandler {
                onTapped: { win.shown = false; Quickshell.execDetached([Theme.riceId, "media", "playing"]) }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor; onHoveredChanged: if (hovered) stay.stop(); else if (win.shown) stay.restart() }
        }
    }
}
