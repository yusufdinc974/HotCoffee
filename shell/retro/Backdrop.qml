import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// The desk behind the windows: the theme's colour with its drawn pattern
// (grid, dots, checks, stripes, scan lines or a weave). It shows when you
// picked the pattern, and while the theme's wallpaper is not downloaded yet.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: Theme.desk
    visible: Settings.background === "pattern" || Theme.wallpaper === ""
    WlrLayershell.namespace: Theme.riceId + "-backdrop"
    WlrLayershell.layer: WlrLayer.Bottom   // above the wallpaper program, below the desktop pages

    Canvas {
        id: canvas
        anchors.fill: parent
        readonly property var p: Theme.pattern
        readonly property string key: JSON.stringify(p) + Theme.desk + width + "x" + height
        onKeyChanged: requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.clearRect(0, 0, width, height)
            const s = Math.max(2, p.size ?? 24)
            c.fillStyle = p.color ?? "#ffffff"
            c.strokeStyle = p.color ?? "#ffffff"
            c.globalAlpha = p.alpha ?? 0.4
            c.lineWidth = 1
            const kind = p.kind ?? "grid"
            if (kind === "grid" || kind === "lines") {
                for (let y = 0.5; y < height; y += s) c.fillRect(0, Math.floor(y), width, 1)
                if (kind === "grid") for (let x = 0.5; x < width; x += s) c.fillRect(Math.floor(x), 0, 1, height)
            } else if (kind === "dots") {
                for (let y = s / 2; y < height; y += s)
                    for (let x = s / 2; x < width; x += s) { c.beginPath(); c.arc(x, y, 1.6, 0, Math.PI * 2); c.fill() }
            } else if (kind === "check") {
                for (let y = 0, r = 0; y < height; y += s, r++)
                    for (let x = (r % 2) * s; x < width; x += s * 2) c.fillRect(x, y, s, s)
            } else if (kind === "stripes" || kind === "weave") {
                c.lineWidth = kind === "stripes" ? 2 : 1
                c.beginPath()
                for (let d = -height; d < width; d += s) {
                    c.moveTo(d, height); c.lineTo(d + height, 0)
                    if (kind === "weave") { c.moveTo(d, 0); c.lineTo(d + height, height) }
                }
                c.stroke()
            }
        }
    }
}
