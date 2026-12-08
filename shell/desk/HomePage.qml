import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import qs.services
import qs.agents

// The Home workspace: a calm dashboard that is part of the desktop. The cards
// stand in two columns at the sides, so a window in the middle hides little.
Page {
    id: page
    pageName: "home"
    heading: "Home"
    workspace: Settings.homeWorkspace
    enabled: Settings.homeEnabled
    showsProjects: true

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property int hour: clock.hours
    readonly property string greeting: hour < 5 ? "Good night" : hour < 12 ? "Good morning"
                                     : hour < 18 ? "Good afternoon" : "Good evening"

    readonly property var player: {
        const all = Mpris.players.values
        return all.find(p => p.isPlaying) ?? all[0] ?? null
    }
    readonly property bool hasMedia: player !== null && (player.trackTitle ?? "") !== ""
    readonly property int column: Math.min(520, Math.round((width - 96) * 0.36))

    function run(...words) { Quickshell.execDetached([Theme.riceId].concat(words)) }

    headerItems: [
        Text {
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
            color: Theme.text
        }
    ]

    component Title: Text {
        font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
        color: Theme.text
        elide: Text.ElideRight
    }
    component Quiet: Text {
        font.family: Theme.uiFont; font.pixelSize: 13
        color: Theme.muted
        elide: Text.ElideRight
    }

    // ---------- left: the time, the agents, the machine ----------
    Column {
        width: page.column
        spacing: 18

        Card {   // clock and greeting
            width: parent.width; height: 232
            Row {
                spacing: 14
                SkyMark { night: page.hour < 6 || page.hour >= 18; live: page.here; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        text: page.greeting
                        font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        text: Qt.formatDateTime(clock.date, "dddd, d MMMM yyyy")
                        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                        color: Theme.muted
                    }
                }
            }
            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -14
                text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
                font.family: Theme.uiFont; font.pixelSize: 104; font.weight: Font.Bold
                font.letterSpacing: -3
                color: Theme.accent
            }
        }

        Card {   // agents: click to go to their workspace
            id: agentsCard
            width: parent.width; height: 204
            title: "Agents"
            clickable: true
            tint: Agents.attention ? Theme.needs : Theme.accent
            onPressed: Hyprland.dispatch("hl.dsp.focus({ workspace = " + Settings.agentsWorkspace + " })")

            Row {
                id: counts
                spacing: 12
                Repeater {
                    model: [
                        { n: Agents.needing.length,  t: Agents.needing.length === 1 ? "needs you" : "need you", s: "needs" },
                        { n: Agents.working.length,  t: "working", s: "working" },
                        { n: Agents.finished.length, t: "done",    s: "done" },
                    ]
                    Rectangle {
                        required property var modelData
                        width: (agentsCard.width - 48 - 24) / 3; height: 76; radius: 18
                        color: modelData.n > 0 ? Theme.alpha(Agents.colorOf(modelData.s), Theme.dark ? 0.2 : 0.16) : Theme.faint
                        Column {
                            x: 16
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 0
                            Text {
                                text: modelData.n
                                font.family: Theme.uiFont; font.pixelSize: 30; font.weight: Font.Bold
                                color: modelData.n > 0 ? Theme.text : Theme.muted
                            }
                            Row {
                                spacing: 7
                                Lamp { state_: modelData.n > 0 ? modelData.s : "idle"; size: 8; anchors.verticalCenter: parent.verticalCenter }
                                Text {
                                    text: modelData.t
                                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                                    color: modelData.n > 0 ? Theme.text : Theme.muted
                                }
                            }
                        }
                    }
                }
            }
            Title {
                anchors.bottom: parent.bottom
                width: parent.width
                color: Agents.attention ? Theme.needs : Agents.count > 0 ? Theme.text : Theme.muted
                font.weight: Agents.attention ? Font.DemiBold : Font.Medium
                font.pixelSize: 14
                text: {
                    const a = Agents.attention
                    if (a) return Agents.label(a.agent) + " in " + (a.project || "a folder") + " needs you"
                    if (Agents.count === 0) return "No agents running. Start claude or codex in a terminal."
                    if (Agents.working.length > 0) return "Nobody needs you right now."
                    return "All quiet."
                }
            }
        }

        Card {   // the machine, and today's look
            width: parent.width; height: 212
            title: "This computer"

            component Stat: Row {
                property string glyph
                property string label
                property color tone: Theme.text
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.glyph
                    font.family: Theme.iconFont; font.pixelSize: 17
                    color: parent.tone
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.label
                    font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                    color: Theme.text
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 170)
                }
            }

            Row {
                id: stats
                spacing: 26
                Stat {
                    id: bat
                    readonly property var dev: UPower.displayDevice
                    readonly property real pct: dev?.percentage ?? 0
                    readonly property bool charging: dev && (dev.state === UPowerDeviceState.Charging || dev.state === UPowerDeviceState.FullyCharged)
                    visible: dev?.isLaptopBattery ?? false
                    glyph: charging ? "" : pct > 0.85 ? "" : pct > 0.6 ? "" : pct > 0.35 ? "" : pct > 0.12 ? "" : ""
                    tone: charging ? Theme.done : pct <= 0.12 ? Theme.needs : Theme.text
                    label: Math.round(pct * 100) + "%" + (charging ? " charging" : "")
                }
                Stat {
                    id: vol
                    readonly property var sink: Pipewire.defaultAudioSink
                    readonly property bool muted: sink?.audio?.muted ?? false
                    readonly property real level: sink?.audio?.volume ?? 0
                    PwObjectTracker { objects: [vol.sink] }
                    glyph: muted || level === 0 ? "" : level < 0.5 ? "" : ""
                    tone: muted ? Theme.muted : Theme.text
                    label: muted ? "Muted" : Math.round(level * 100) + "%"
                    TapHandler { onTapped: if (vol.sink?.audio) vol.sink.audio.muted = !vol.sink.audio.muted }
                }
                Stat {
                    id: net
                    property string kind: "none"      // wifi | ethernet | none
                    property string where: ""
                    glyph: kind === "wifi" ? "" : kind === "ethernet" ? "" : ""
                    tone: kind === "none" ? Theme.muted : Theme.text
                    label: kind === "none" ? "Offline" : (where || (kind === "wifi" ? "Wi-Fi" : "Wired"))
                    // Asks NetworkManager, only while the page is on screen
                    Process {
                        id: nmcli
                        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"]
                        stdout: StdioCollector {
                            onStreamFinished: {
                                const up = text.split("\n").map(l => l.split(":")).filter(f => f[1] === "connected")
                                const best = up.find(f => f[0] === "ethernet") ?? up.find(f => f[0] === "wifi") ?? null
                                net.kind = best ? best[0] : "none"
                                net.where = best ? best.slice(2).join(":") : ""
                            }
                        }
                    }
                    Timer { interval: 15000; running: page.here; repeat: true; triggeredOnStart: true; onTriggered: nmcli.running = true }
                }
            }

            Rectangle { y: 40; width: parent.width; height: 1; color: Theme.outline }

            Row {   // the theme's colours
                id: swatches
                y: 58
                spacing: -8
                Repeater {
                    model: [Theme.accent, Theme.needs, Theme.done, Theme.surface]
                    Rectangle {
                        required property color modelData
                        width: 26; height: 26; radius: 13
                        color: modelData
                        border.width: 2; border.color: Theme.bg
                    }
                }
            }
            Column {
                anchors.left: swatches.right; anchors.leftMargin: 14
                anchors.verticalCenter: swatches.verticalCenter
                Title { text: Theme.name }
                Quiet {
                    readonly property string file: Settings.all.wallpaper?.[Theme.tokens.id ?? ""] ?? ""
                    visible: file !== ""
                    text: "wallpaper " + file.replace(/\.[^.]*$/, "")
                    font.pixelSize: 12
                }
            }
            Row {
                anchors.bottom: parent.bottom
                spacing: 8
                PillButton { text: "Next wallpaper"; height: 32; radius: 16; onPressed: page.run("wallpaper", "next") }
                PillButton { text: "Next theme"; height: 32; radius: 16; onPressed: page.run("theme", "next") }
            }
        }
    }

    // ---------- right: music and projects ----------
    Column {
        anchors.right: parent.right
        width: page.column
        spacing: 18

        Card {   // now playing
            width: parent.width; height: 196
            title: "Now playing"

            Row {
                anchors.fill: parent
                spacing: 18
                visible: page.hasMedia
                Rectangle {
                    id: cover
                    width: 112; height: 112; radius: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.faint
                    Image {
                        anchors.fill: parent
                        anchors.margins: 4
                        source: page.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // A frame in the card's colour rounds the cover's corners
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"; radius: parent.radius
                        border.width: 4; border.color: Theme.surface
                    }
                }
                Column {
                    width: parent.width - cover.width - 18
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Title { width: parent.width; text: page.player?.trackTitle ?? ""; font.pixelSize: 18 }
                    Quiet { width: parent.width; text: page.player?.trackArtist || "Unknown artist"; font.pixelSize: 14 }
                    Item { width: 1; height: 9 }
                    Row {
                        spacing: 8
                        RoundButton { glyph: ""; onPressed: page.player?.previous() }
                        RoundButton { glyph: page.player?.isPlaying ? "" : ""; primary: true; onPressed: page.player?.togglePlaying() }
                        RoundButton { glyph: ""; onPressed: page.player?.next() }
                    }
                }
            }

            // Nothing playing: a record at rest
            Row {
                anchors.fill: parent
                spacing: 18
                visible: !page.hasMedia
                Rectangle {
                    width: 104; height: 104; radius: 52
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.mix(Theme.text, Theme.bg, Theme.dark ? 0.82 : 0.12)
                    Rectangle { anchors.centerIn: parent; width: 78; height: 78; radius: 39; color: "transparent"; border.width: 1; border.color: Theme.alpha(Theme.surface, 0.25) }
                    Rectangle { anchors.centerIn: parent; width: 58; height: 58; radius: 29; color: "transparent"; border.width: 1; border.color: Theme.alpha(Theme.surface, 0.25) }
                    Rectangle { anchors.centerIn: parent; width: 38; height: 38; radius: 19; color: Theme.accent }
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Theme.surface }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Title { text: "Nothing playing"; font.pixelSize: 18 }
                    Quiet { text: "Start some music and it shows up here."; font.pixelSize: 14 }
                }
            }
        }

        Card {   // the projects you touched last
            id: recent
            width: parent.width
            height: 126 + Math.max(1, Math.min(4, Projects.list.length)) * 66
            title: "Projects"

            Quiet {
                visible: Projects.list.length === 0
                y: 8
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: 14
                text: Projects.loaded ? "No projects found yet. Git repositories in your home folder show up here."
                                      : "Looking for your projects…"
            }
            Column {
                width: parent.width
                Repeater {
                    model: Projects.list.slice(0, 4)
                    Rectangle {
                        id: row
                        required property var modelData
                        width: parent.width + 24; x: -12
                        height: 66; radius: 16
                        color: rowHover.hovered ? Theme.faint : "transparent"
                        Behavior on color { ColorAnimation { duration: 150 } }

                        FolderTile { id: tile; x: 12; name: row.modelData.name; size: 40; anchors.verticalCenter: parent.verticalCenter }
                        Column {
                            anchors.left: tile.right; anchors.leftMargin: 14
                            anchors.right: when.left; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Title { width: parent.width; text: row.modelData.name }
                            Row {
                                spacing: 6
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 8; height: 8; radius: 4
                                    color: row.modelData.dirty > 0 ? Theme.needs : row.modelData.dirty === 0 ? Theme.done : Theme.muted
                                }
                                Quiet { text: (row.modelData.branch || "no branch") + "  ·  " + Projects.changes(row.modelData); width: Math.min(implicitWidth, row.width - 230) }
                            }
                        }
                        Quiet {
                            id: when
                            anchors.right: parent.right; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: "edited " + Projects.ago(row.modelData.activity)
                            font.pixelSize: 12
                        }
                        HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Projects.openTerminal(row.modelData) }
                    }
                }
            }
            PillButton {
                anchors.bottom: parent.bottom
                visible: Settings.projectsEnabled
                text: "All projects"; height: 32; radius: 16
                onPressed: Hyprland.dispatch("hl.dsp.focus({ workspace = " + Settings.projectsWorkspace + " })")
            }
        }
    }
}
