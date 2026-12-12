pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Colours of the current theme. The command line tool writes theme.json;
// this file watches it, so a theme switch recolours everything at once.
Singleton {
    id: root

    readonly property string riceId: Quickshell.env("RICE_ID") || "hotcoffee"
    readonly property string stateDir:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/" + riceId

    property var tokens: ({})
    readonly property bool dark: (tokens.mode ?? "dark") === "dark"
    readonly property string name: tokens.name ?? "Lavender Haze"

    property color bg:      tokens.bg      ?? "#191430"
    property color surface: tokens.surface ?? "#221b40"
    property color text:    tokens.text    ?? "#efe9ff"
    property color muted:   tokens.muted   ?? "#a99cc9"
    property color accent:  tokens.accent  ?? "#a98bff"
    property color working: tokens.working ?? "#a98bff"
    property color needs:   tokens.needs   ?? "#ff7ab0"
    property color done:    tokens.done    ?? "#6fe3b4"

    // The retro look: ink outlines, paper windows, pastel fills, a hard shadow,
    // a desk colour with a drawn pattern, and the "screen" of terminals and monitors.
    property color ink:     tokens.ink     ?? text
    property color paper:   tokens.paper   ?? surface
    property color shadow:  tokens.shadow  ?? ink
    property color titleFill: tokens.title ?? accent
    property color desk:    tokens.desk    ?? bg
    property color screen:  tokens.screen  ?? "#1d1730"
    property color screenText: tokens.screen_text ?? "#c8ffe0"
    readonly property var fills: tokens.fills ?? ["#eafff4", "#fff1c9", "#ffd9e8", "#d9ccff", "#c9f5e0"]
    function fill(i) { return Qt.tint(fills[((i % fills.length) + fills.length) % fills.length], "transparent") }   // a color, so mix() can take it
    readonly property var pattern: tokens.pattern ?? ({ kind: "grid", color: "#ffffff", alpha: 0.4, size: 24 })
    readonly property string wallpaper: tokens.wallpaper ?? ""
    readonly property int line: 1           // outline width
    readonly property int drop: 4           // how far the hard shadow falls

    // The bar's own colours: the theme's (paper bar, ink words), or a light or a
    // dark bar whatever the theme, chosen per theme (`hotcoffee theme bar dark`)
    readonly property string barTone: tokens.bar_tone ?? "theme"
    function lum(c) { return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b }
    readonly property bool barSwap: barTone !== "theme" && ((barTone === "light") !== (lum(paper) >= lum(ink)))
    readonly property color barPaper: barSwap ? ink : paper
    readonly property color barInk: barSwap ? paper : ink
    readonly property color barMuted: mix(barInk, barPaper, 0.35)

    // Derived colours used by every panel
    readonly property color panel:   tokens.paper ? paper : Qt.rgba(surface.r, surface.g, surface.b, 0.86)
    readonly property color outline: tokens.ink ? ink : Qt.rgba(text.r, text.g, text.b, dark ? 0.10 : 0.14)
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    readonly property color faint:   Qt.rgba(text.r, text.g, text.b, 0.08)

    readonly property int fade: 350
    Behavior on bg      { ColorAnimation { duration: root.fade } }
    Behavior on surface { ColorAnimation { duration: root.fade } }
    Behavior on text    { ColorAnimation { duration: root.fade } }
    Behavior on muted   { ColorAnimation { duration: root.fade } }
    Behavior on accent  { ColorAnimation { duration: root.fade } }
    Behavior on working { ColorAnimation { duration: root.fade } }
    Behavior on needs   { ColorAnimation { duration: root.fade } }
    Behavior on done    { ColorAnimation { duration: root.fade } }
    Behavior on ink     { ColorAnimation { duration: root.fade } }
    Behavior on paper   { ColorAnimation { duration: root.fade } }
    Behavior on desk    { ColorAnimation { duration: root.fade } }

    readonly property string uiFont: "JetBrainsMono Nerd Font"     // one plain mono face everywhere
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    FileView {
        id: file
        path: root.stateDir + "/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.tokens = JSON.parse(file.text()) } catch (e) { retry.restart() }
        }
    }
    // The file can be caught half-written; read it again a moment later.
    Timer { id: retry; interval: 120; onTriggered: file.reload() }
}
