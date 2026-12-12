import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.services
import qs.retro

// A record player on the desktop, behind the windows: the song's cover as
// the record's label, the arm down while it plays, the title on a strip.
// Paused, it stands still and costs nothing; with no song it goes away.
PanelWindow {
    id: win
    readonly property string corner: Settings.musicRecord
    readonly property bool onTop: corner.startsWith("top")
    readonly property bool onRight: corner.endsWith("right")
    readonly property bool covered: Hyprland.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false
    readonly property bool active: Settings.musicEffects && corner !== "off" && !Settings.musicPausedByMode
                                   && !covered && (loaded || Media.demo)
    // a song that is playing or paused; a stopped player puts the record away
    readonly property bool loaded: Media.hasTrack && Media.player.playbackState !== MprisPlaybackState.Stopped
    readonly property bool turning: Media.playing || Media.demo

    readonly property int size: Settings.musicRecordSize
    readonly property int pad: Math.round(size * 0.09)
    // keep clear of the level band when they share an edge
    readonly property int band: Settings.musicDesktop !== "off" && Media.effectsOn
                                && (Settings.musicDesktop === "top") === onTop
                                ? Math.round((screen?.height ?? 1080) * Settings.musicHeight / 100) : 0

    anchors { top: win.onTop; bottom: !win.onTop; left: !win.onRight; right: win.onRight }
    margins { top: 24 + band; bottom: 24 + band; left: 24; right: 24 }
    implicitWidth: deck.width + Theme.drop
    implicitHeight: deck.height + Theme.drop
    color: "transparent"
    mask: Region {}
    visible: active
    WlrLayershell.namespace: Theme.riceId + "-turntable"
    WlrLayershell.layer: WlrLayer.Bottom

    Box {
        id: deck
        width: win.size + win.pad * 2 + Math.round(win.size * 0.26)
        height: win.size + win.pad * 2 + strip.height
        fill: Theme.paper

        Record {
            id: record
            x: win.pad; y: win.pad
            width: win.size; height: win.size
            art: Media.hasTrack ? (Media.player?.trackArtUrl ?? "") : ""
            spinning: win.turning
        }

        // the arm: a post, then a bar that swings onto the record
        Rectangle {
            id: post
            width: Math.round(win.size * 0.11); height: width
            radius: width / 2
            x: deck.width - win.pad - width; y: win.pad
            color: Theme.fill(1)
            border.width: Theme.line; border.color: Theme.ink
        }
        Item {
            id: arm
            x: post.x + post.width / 2 - width / 2; y: post.y + post.height / 2
            width: Math.max(5, Math.round(win.size * 0.035)); height: win.size * 0.72
            transformOrigin: Item.Top
            rotation: win.turning ? 22 : 4
            Behavior on rotation { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
            Rectangle {
                anchors.fill: parent
                color: Theme.paper
                border.width: Theme.line; border.color: Theme.ink
            }
            Rectangle {   // the head
                width: parent.width * 2.6; height: parent.width * 3.2
                x: (parent.width - width) / 2; y: parent.height - height / 2
                color: Theme.titleFill
                border.width: Theme.line; border.color: Theme.ink
            }
        }
        Rectangle {   // a little speed light: lit while it turns
            width: 8; height: 8
            x: deck.width - win.pad - width; y: win.pad + win.size - height
            color: win.turning ? Theme.done : Theme.alpha(Theme.ink, 0.15)
            border.width: Theme.line; border.color: Theme.ink
        }

        // the title strip
        Rectangle {
            id: strip
            y: deck.height - height
            width: deck.width; height: 26
            color: Theme.titleFill
            border.width: Theme.line; border.color: Theme.ink
            Text {
                anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                text: Media.hasTrack ? (Media.player?.trackTitle ?? "") + ((Media.player?.trackArtist ?? "") ? "  ·  " + Media.player.trackArtist : "")
                                     : "Demo levels"
                font.family: Theme.monoFont; font.pixelSize: 11
                color: Theme.ink
            }
        }
    }
}
