import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// The desktop visualiser: a band of levels along the bottom (or top) of the
// screen, behind every window. Its window is only as tall as the band and
// lets every click through; it exists only while music plays.
PanelWindow {
    id: win
    readonly property bool top: Settings.musicDesktop === "top"
    // a fullscreen window hides the desktop: then there is nothing to draw
    readonly property bool covered: Hyprland.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false
    readonly property bool active: Media.effectsOn && Settings.musicDesktop !== "off" && !covered

    anchors { left: true; right: true; top: win.top; bottom: !win.top }
    implicitHeight: Math.round((screen?.height ?? 1080) * Settings.musicHeight / 100)
    exclusionMode: ExclusionMode.Normal   // keeps clear of the bar
    exclusiveZone: 0
    color: "transparent"
    mask: Region {}
    // stays until the band has faded out
    visible: active || levels.energy > 0.01
    WlrLayershell.namespace: Theme.riceId + "-music"
    WlrLayershell.layer: WlrLayer.Bottom   // over the wallpaper, under the windows

    // "Cover" colours: a 12 x 12 copy of the album art gives its colour.
    // Nearly invisible, but drawn, so the canvas really paints.
    Canvas {
        id: sampler
        width: 12; height: 12
        opacity: 0.01
        property string source: Settings.musicColour === "cover" && win.active && Media.hasTrack ? (Media.player?.trackArtUrl ?? "") : ""
        onSourceChanged: {
            if (source === "") return
            if (isImageLoaded(source)) requestPaint()
            else loadImage(source)
        }
        onImageLoaded: requestPaint()
        onPaint: {
            if (source === "" || !isImageLoaded(source)) return
            const ctx = getContext("2d")
            ctx.drawImage(source, 0, 0, width, height)
            Media.readArt(ctx.getImageData(0, 0, width, height).data)
        }
    }

    Levels {
        id: levels
        anchors.fill: parent
        anchors.margins: 14
        anchors.bottomMargin: win.top ? 0 : 14
        anchors.topMargin: win.top ? 14 : 0
        count: Math.max(16, Math.min(64, Math.round(width / 34)))
        down: win.top
        style: Settings.musicStyle
        gain: 0.45 + 0.9 * Settings.musicIntensity
        opacity: 0.45 + 0.55 * Settings.musicIntensity
        cell: 7; gap: 3; spacing: 6
        live: win.active
        energy: win.active && Media.levels.length > 0 ? 1 : 0
    }
}
