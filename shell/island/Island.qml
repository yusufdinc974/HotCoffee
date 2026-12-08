import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.services
import qs.agents

// The island: a pill at the top centre that grows when there is something
// to show: an agent that needs you, the agents at work, what is playing.
PanelWindow {
    id: win
    anchors.top: true
    implicitWidth: 560
    implicitHeight: 560
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: Theme.riceId + "-island"
    WlrLayershell.layer: WlrLayer.Top

    mask: Region { item: pill }

    readonly property var player: {
        const all = Mpris.players.values
        return all.find(p => p.isPlaying) ?? all[0] ?? null
    }
    readonly property bool hasMedia: player !== null && (player.trackTitle ?? "") !== ""
    property bool pinned: false          // held open from a keybind
    property bool alert: false           // an agent just asked for you
    // On the Agents workspace the deck already shows who is asking
    readonly property bool onDeck: Hyprland.focusedWorkspace?.id === Settings.agentsWorkspace
    property bool open: hover.hovered || pinned || (alert && !onDeck)
    signal openBoard(string key)

    readonly property var asking: Agents.attention
    readonly property string askingKey: asking ? asking.key + ":" + asking.since : ""
    onAskingKeyChanged: {
        alert = askingKey !== ""
        if (alert) { calm.interval = 12000; calm.restart() }
    }
    Timer { id: calm; interval: 12000; onTriggered: win.alert = false }
    // ...and briefly when one finishes, so you notice without watching
    readonly property string doneKey: Agents.lastDone ? Agents.lastDone.key + ":" + Agents.lastDone.since : ""
    onDoneKeyChanged: {
        if (doneKey !== "" && Agents.loaded && (Settings.agentsShowDone && !Notifs.dnd) && !alert) { alert = true; calm.interval = 5000; calm.restart() }
    }

    IpcHandler {
        target: "island"
        function toggle(): void { win.pinned = !win.pinned }
        function open(): void   { win.pinned = true }
        function close(): void  { win.pinned = false }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: Settings.barMargin
        width: win.open ? 440 : Math.max(120, collapsed.implicitWidth + 32)
        height: win.open ? expanded.implicitHeight + 28 : Settings.barHeight
        radius: win.open ? 24 : Math.min(Settings.barRadius, Settings.barHeight / 2)
        color: Theme.panel
        border.width: win.asking ? 2 : 1
        border.color: win.asking ? Theme.needs : Theme.outline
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
            y: (Settings.barHeight - height) / 2
            spacing: 8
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
                width: 8; height: 8; radius: 4
                visible: Agents.count === 0
                anchors.verticalCenter: parent.verticalCenter
                color: win.hasMedia && win.player.isPlaying ? Theme.accent : Theme.muted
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
                color: win.asking ? Theme.needs : Theme.text
            }
        }

        // Expanded: clock, then now playing
        ColumnLayout {
            id: expanded
            x: 20; y: 14
            width: 400
            spacing: 12
            opacity: win.open ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
                    font.family: Theme.uiFont; font.pixelSize: 30; font.weight: Font.DemiBold
                    color: Theme.text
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

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.outline }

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

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.outline; visible: Agents.count > 0 }

            // Now playing
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: win.hasMedia

                Rectangle {
                    width: 44; height: 44; radius: 10
                    color: Theme.faint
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
                        width: 30; height: 30; radius: 15
                        color: primary ? Theme.accent : (mb.hovered ? Theme.faint : "transparent")
                        Text {
                            anchors.centerIn: parent
                            text: parent.glyph
                            font.family: Theme.iconFont; font.pixelSize: 13
                            color: parent.primary ? Theme.bg : Theme.text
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
