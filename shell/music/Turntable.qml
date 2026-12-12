import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.services
import qs.retro

// The record on the desktop, behind the windows, made from the song's cover.
// "picture": a picture disc with the cover printed on it, turning.
// "sleeve": the cover as a record sleeve, the record sliding out of it to play.
// Paused, it stands still and costs nothing; a stopped player puts it away.
PanelWindow {
    id: win
    readonly property string corner: Settings.musicRecord
    readonly property bool sleeve: Settings.musicRecordStyle === "sleeve"
    readonly property bool onTop: corner.startsWith("top")
    readonly property bool onRight: corner.endsWith("right")
    readonly property bool covered: Hyprland.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false
    // a song that is playing or paused; a stopped player puts the record away
    readonly property bool loaded: Media.hasTrack && Media.player.playbackState !== MprisPlaybackState.Stopped
    readonly property bool active: Settings.musicEffects && corner !== "off" && !Settings.musicPausedByMode
                                   && !covered && (loaded || Media.demo)
    readonly property bool turning: Media.playing || Media.demo
    readonly property string art: Media.hasTrack ? (Media.player?.trackArtUrl ?? "") : Media.demoArt

    readonly property int size: Settings.musicRecordSize
    // keep clear of the level band when they share an edge
    readonly property int band: Settings.musicDesktop !== "off" && Media.effectsOn
                                && (Settings.musicDesktop === "top") === onTop
                                ? Math.round((screen?.height ?? 1080) * Settings.musicHeight / 100) : 0

    anchors { top: win.onTop; bottom: !win.onTop; left: !win.onRight; right: win.onRight }
    margins { top: 24 + band; bottom: 24 + band; left: 24; right: 24 }
    implicitWidth: (sleeve ? Math.round(size * 1.55) : size) + Theme.drop
    implicitHeight: size + 12 + tag.height + Theme.drop
    color: "transparent"
    mask: Region {}
    visible: active
    WlrLayershell.namespace: Theme.riceId + "-turntable"
    WlrLayershell.layer: WlrLayer.Bottom

    // On the right side of the screen the record slides out to the left
    readonly property real out: win.turning ? win.size * 0.5 : win.size * 0.08
    Record {
        id: record
        width: win.size; height: win.size
        x: !win.sleeve ? 0 : win.onRight ? (win.width - Theme.drop - win.size) - win.out : win.out
        Behavior on x { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
        art: win.art
        picture: !win.sleeve
        spinning: win.turning
        shadow: !win.sleeve
    }
    Box {
        id: cover
        visible: win.sleeve
        width: win.size; height: win.size
        x: win.onRight ? win.width - Theme.drop - win.size : 0
        fill: Theme.titleFill
        Image {
            anchors.fill: parent; anchors.margins: Theme.line
            source: win.sleeve ? win.art : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 512; sourceSize.height: 512
        }
    }

    // the song on a small tag under it
    Box {
        id: tag
        y: win.size + 12
        x: win.onRight ? win.width - Theme.drop - width : 0
        width: Math.min(win.size * (win.sleeve ? 1.4 : 1.1), label.implicitWidth + 20)
        height: 24
        drop: 3
        fill: Theme.paper
        Text {
            id: label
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
