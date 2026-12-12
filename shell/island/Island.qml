import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.services
import qs.bar
import qs.agents
import qs.retro
import qs.music

// The island: a pill in the middle of the bar's edge that grows when there is
// something to show: an agent that needs you, the agents at work, what is
// playing. It opens away from its edge: down from the top, up from the bottom,
// sideways from a left or right bar (where it rests as an upright capsule).
PanelWindow {
    id: win
    anchors.top: BarLayout.position === "top"
    anchors.bottom: BarLayout.position === "bottom"
    anchors.left: BarLayout.position === "left"
    anchors.right: BarLayout.position === "right"
    implicitWidth: 560
    implicitHeight: 560
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Modes.islandShown   // focus, zen and cinema put the island away (shell/modes draws their alerts)
    WlrLayershell.namespace: Theme.riceId + "-island"
    WlrLayershell.layer: WlrLayer.Top

    mask: Region { item: pill }

    readonly property var player: {
        const all = Mpris.players.values
        return all.find(p => p.isPlaying) ?? all[0] ?? null
    }
    readonly property bool hasMedia: player !== null && (player.trackTitle ?? "") !== ""
    // the small level meter lives here unless Settings put it in the bar
    readonly property int kick: Math.round(Media.kick * 4)   // the beat pushes the shadow out
    readonly property bool meter: Media.effectsOn && Settings.musicMeter === "island" && Media.levels.length > 0
    property bool pinned: false          // held open from a keybind
    property bool alert: false           // an agent just asked for you
    // With the Party window open, its "Your call" already shows who is asking
    property bool onDeck: false
    property bool open: hover.hovered || pinned || (alert && !onDeck)
    signal openBoard(string key)

    readonly property var asking: Modes.holdsAlerts ? null : Agents.attention   // meeting, game: asked again when the mode ends
    readonly property string askingKey: asking ? asking.key + ":" + asking.since : ""
    onAskingKeyChanged: {
        alert = askingKey !== ""
        if (alert) { calm.interval = 12000; calm.restart() }
    }
    Timer { id: calm; interval: 12000; onTriggered: win.alert = false }
    // ...and briefly when one finishes, so you notice without watching
    readonly property string doneKey: Agents.lastDone ? Agents.lastDone.key + ":" + Agents.lastDone.since : ""
    onDoneKeyChanged: {
        if (doneKey !== "" && Agents.loaded && (Settings.agentsShowDone && !Notifs.quiet) && !alert) { alert = true; calm.interval = 5000; calm.restart() }
    }

    IpcHandler {
        target: "island"
        function toggle(): void { win.pinned = !win.pinned }
        function open(): void   { win.pinned = true }
        function close(): void  { win.pinned = false }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Where it rests and how big, for the bar's edge and shape
    readonly property bool vertical: BarLayout.vertical
    readonly property bool far: BarLayout.far
    readonly property real restThick: BarLayout.islandThick
    readonly property real restLen: BarLayout.line ? BarLayout.lineIsland
        : vertical ? Math.max(56, upright.implicitHeight + 28)
        : Math.max(120, collapsed.implicitWidth + 32)
    // In a pill-shaped bar the slot is a little off the middle
    readonly property real shift: Math.max(-60, Math.min(60, BarLayout.islandShift))
    // On the line it rests on the very edge, and steps off it to open
    property real gap: BarLayout.line ? (open ? Settings.barMargin : 0) : BarLayout.islandGap
    Behavior on gap { enabled: BarLayout.line; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
    // ...as a clear strip over the bar's own agent colours
    readonly property bool hidden: BarLayout.line && !open && (vertical ? pill.width : pill.height) <= restThick + 1
    Binding { target: BarLayout; property: "islandLen"; value: win.restLen }
    // The middle, on whole pixels the way an anchor would do it
    function centred(room, size) { return room / 2 - (Math.floor(size) % 2 ? (size + 1) / 2 : size / 2) }

    Rectangle {   // the hard shadow
        visible: !win.hidden
        x: pill.x + (win.open ? Theme.drop : 3) + win.kick; y: pill.y + (win.open ? Theme.drop : 3) + win.kick
        width: pill.width; height: pill.height
        color: Theme.shadow
    }
    Rectangle {
        id: pill
        x: win.vertical ? (win.far ? win.width - win.gap - width : win.gap) : win.centred(win.width, width) + win.shift
        y: win.vertical ? win.centred(win.height, height) + win.shift : (win.far ? win.height - win.gap - height : win.gap)
        width: win.open ? 440 : win.vertical ? win.restThick : win.restLen
        height: win.open ? expanded.implicitHeight + 22 + 28 : win.vertical ? win.restLen : win.restThick
        radius: win.open ? 0 : Math.min(Settings.barRadius, win.restThick / 2)
        color: win.hidden ? "transparent" : Theme.panel
        border.width: win.hidden ? 0 : Theme.line
        border.color: Theme.ink
        clip: true

        Behavior on border.color { ColorAnimation { duration: 250 } }
        Behavior on width  { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on radius { NumberAnimation { duration: 300 } }

        HoverHandler { id: hover }

        // Collapsed: one quiet line
        Row {
            id: collapsed
            anchors.horizontalCenter: parent.horizontalCenter
            // stays on the bar's side while the card opens away from it
            y: (win.far ? pill.height - win.restThick : 0) + (win.restThick - height) / 2
            spacing: 8
            visible: !win.vertical && !BarLayout.line
            opacity: win.open ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 160 } }

            // Agents take the line when there are any; otherwise music or the date
            Row {
                spacing: 5
                visible: Agents.count > 0
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: Agents.sessions.slice(0, 6)
                    Lamp { required property var modelData; state_: modelData.state; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Rectangle {
                width: 8; height: 8
                border.width: Theme.line; border.color: Theme.ink
                visible: Agents.count === 0 && !win.meter
                anchors.verticalCenter: parent.verticalCenter
                color: win.hasMedia && win.player.isPlaying ? Theme.accent : Theme.muted
            }
            // while music plays: a tiny level meter in front of the title
            Levels {
                visible: win.meter
                anchors.verticalCenter: parent.verticalCenter
                width: 34; height: Math.max(10, win.restThick - 8)
                count: 7; cell: 2; gap: 1; spacing: 2
                style: "bars"
                outlined: false
                colours: "theme"
                tint: Theme.ink
                gain: 0.5 + 0.8 * Settings.musicIntensity
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: {
                    if (win.asking)
                        return Agents.label(win.asking.agent) + " · " + win.asking.project + " needs you"
                    if (Agents.working.length === 1)
                        return Agents.label(Agents.working[0].agent) + " · " + Agents.working[0].project
                    if (Agents.working.length > 1)
                        return Agents.working.length + " agents working"
                    if (Agents.count > 0)
                        return Agents.count === 1 ? Agents.label(Agents.sessions[0].agent) + " is " + Agents.stateText(Agents.sessions[0].state)
                                                  : Agents.count + " agents, all quiet"
                    return win.hasMedia ? win.player.trackTitle : Qt.formatDateTime(clock.date, "ddd d MMM")
                }
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 280)
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
                color: Theme.ink
            }
        }

        // Collapsed on a left or right bar: only the lamps, stacked
        Column {
            id: upright
            x: (win.far ? pill.width - win.restThick : 0) + (win.restThick - width) / 2
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            visible: win.vertical && !BarLayout.line
            opacity: win.open ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 160 } }
            Repeater {
                model: Agents.sessions.slice(0, 6)
                Lamp { required property var modelData; state_: modelData.state }
            }
            Rectangle {
                width: 8; height: 8
                border.width: Theme.line; border.color: Theme.ink
                visible: Agents.count === 0 && !win.meter
                color: win.hasMedia && win.player.isPlaying ? Theme.accent : Theme.muted
            }
            Levels {
                visible: win.meter
                width: Math.max(10, win.restThick - 8); height: 26
                count: 4; cell: 2; gap: 1; spacing: 2
                style: "bars"
                outlined: false
                colours: "theme"
                tint: Theme.ink
                gain: 0.5 + 0.8 * Settings.musicIntensity
            }
        }

        // Open: a title bar like every window, then the card
        Rectangle {
            visible: win.open
            x: Theme.line; y: Theme.line
            width: pill.width - Theme.line * 2; height: 22
            color: win.asking ? Theme.needs : Theme.titleFill
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; anchors.bottomMargin: Theme.line
                spacing: 8
                Stripes { Layout.fillWidth: true }
                Text {
                    text: win.asking ? "Your call" : "Now"
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink
                }
                Stripes { Layout.fillWidth: true }
            }
        }

        // Expanded: clock, then now playing
        ColumnLayout {
            id: expanded
            x: 20; y: 22 + 14
            width: 400
            spacing: 12
            opacity: win.open ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
                    font.family: Theme.monoFont; font.pixelSize: 30; font.weight: Font.DemiBold
                    color: Theme.ink
                }
                Item { Layout.fillWidth: true }
                Column {
                    Layout.alignment: Qt.AlignVCenter
                    Text {
                        anchors.right: parent.right
                        text: Qt.formatDateTime(clock.date, "dddd")
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                        color: Theme.accent
                    }
                    Text {
                        anchors.right: parent.right
                        text: Qt.formatDateTime(clock.date, "d MMMM yyyy")
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
            }

            // what is next: a meeting, and where you stand in the game
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                visible: nextUp.text !== "" || Game.on
                Text {
                    id: nextUp
                    Layout.fillWidth: true; elide: Text.ElideRight
                    readonly property var e: Calendar.today.find(e => !e.all_day && !Calendar.over(e)) ?? null
                    text: e ? "Next: " + e.start + "  " + e.title : Game.openQuests.length ? Game.openQuests.length + (Game.openQuests.length === 1 ? " quest open" : " quests open") : ""
                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink
                }
                Text {
                    visible: Game.on
                    text: "Lv " + Game.level + "  " + Game.title
                    elide: Text.ElideRight; Layout.maximumWidth: 220
                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink; opacity: 0.75
                }
            }

            Rectangle { Layout.fillWidth: true; height: Theme.line; color: Theme.ink }

            // An agent is waiting for you
            ColumnLayout {
                Layout.fillWidth: true
                visible: win.asking !== null
                spacing: 8
                RowLayout {
                    spacing: 8
                    Lamp { state_: "needs"; size: 9 }
                    Text {
                        Layout.fillWidth: true
                        text: win.asking ? Agents.label(win.asking.agent) + " · " + win.asking.project + " needs you" : ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.needs
                    }
                }
                Text {
                    Layout.fillWidth: true
                    text: win.asking ? ((win.asking.tool ? win.asking.tool + ":  " : "") + win.asking.detail) : ""
                    wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideRight
                    font.family: Theme.monoFont; font.pixelSize: 12
                    color: Theme.text
                }
                RowLayout {
                    spacing: 8
                    AnswerButtons {
                        visible: win.asking !== null
                        session: win.asking ?? ({ key: "", state: "" })
                        compact: true
                        onActed: { win.alert = false; win.pinned = false }
                    }
                    PillButton { text: "Details"; onPressed: { win.openBoard(win.asking.key); win.alert = false; win.pinned = false } }
                    PillButton { text: "Later"; onPressed: { win.alert = false; win.pinned = false } }
                }
            }

            // The other agents
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                visible: others.count > 0
                Repeater {
                    id: others
                    model: Agents.sessions.filter(s => !win.asking || s.key !== win.asking.key).slice(0, 4)
                    AgentRow {
                        required property var modelData
                        session: modelData
                        Layout.fillWidth: true
                        onPressed: { win.openBoard(modelData.key); win.pinned = false }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: Theme.line; color: Theme.ink; visible: Agents.count > 0 }

            // Now playing
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: win.hasMedia

                Rectangle {
                    width: 44; height: 44
                    color: Theme.fill(3); border.width: Theme.line; border.color: Theme.ink
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: win.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        width: parent.width
                        text: win.player?.trackTitle ?? ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        width: parent.width
                        text: win.player?.trackArtist ?? ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
                Row {
                    spacing: 4
                    component MediaButton: Rectangle {
                        property string glyph
                        property bool primary: false
                        signal pressed()
                        width: 28; height: 28
                        color: primary ? Theme.fill(2) : (mb.hovered ? Theme.fill(4) : Theme.paper)
                        border.width: Theme.line; border.color: Theme.ink
                        Text {
                            anchors.centerIn: parent
                            text: parent.glyph
                            font.family: Theme.iconFont; font.pixelSize: 13
                            color: Theme.ink
                        }
                        HoverHandler { id: mb; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: parent.pressed() }
                    }
                    MediaButton { glyph: ""; onPressed: win.player?.previous() }
                    MediaButton { glyph: win.player?.isPlaying ? "" : ""; primary: true; onPressed: win.player?.togglePlaying() }
                    MediaButton { glyph: ""; onPressed: win.player?.next() }
                }
            }

            Text {
                visible: !win.hasMedia
                text: "Nothing playing"
                font.family: Theme.uiFont; font.pixelSize: 13
                color: Theme.muted
            }
        }
    }
}
