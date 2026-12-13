import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// Focus timer (Super + H): rounds of work with short breaks, and a long
// break after a few rounds. While a round runs, do not disturb and focus
// mode are on (Settings > Focus). A finished round is XP, and a tomato on
// the quest it was for.
FloatingWindow {
    id: win
    title: "HotCoffee Focus"
    implicitWidth: 560; implicitHeight: 560
    minimumSize: Qt.size(500, 500)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    IpcHandler {
        target: "focus"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }
    onVisibleChanged: if (visible) Qt.callLater(() => mainBtn.forceActiveFocus())

    // A finished round rebuilds the quest list: the keys go back to the row they were on
    property int keysOn: -1
    KeepFocus {
        id: keeper
        fallback: mainBtn
        pick: () => { for (let i = 0; i < pickRows.count; i++) { const r = pickRows.itemAt(i); if (r && r.modelData.id === win.keysOn) return r } return null }
    }
    readonly property var quests: Game.openQuests
    readonly property var questNow: quests.find(q => q.id === Focus.quest) ?? null
    readonly property string mainWord: !Focus.active ? "Start " + Focus.names[Focus.ready].toLowerCase()
                                     : Focus.paused ? "Go on" : "Pause"

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: "Focus"
        titleFill: Theme.needs
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent
            spacing: 12

            Box {   // the clock
                Layout.fillWidth: true; implicitHeight: 170
                fill: Theme.screen
                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: (Focus.active ? Focus.name : "Next: " + Focus.names[Focus.ready]).toUpperCase()
                              + (Focus.working ? "  ·  ROUND " + (Focus.round % Focus.rounds + 1) + " OF " + Focus.rounds : "")
                              + (Focus.paused ? "  ·  PAUSED" : "")
                        font.family: Theme.monoFont; font.pixelSize: 12; font.letterSpacing: 2
                        color: Theme.screenText; opacity: 0.8
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: Focus.active ? Focus.leftText : Focus.clock(Focus.minutesOf(Focus.ready) * 60)
                        font.family: Theme.monoFont; font.pixelSize: 64; font.weight: Font.Bold
                        color: Theme.screenText
                        opacity: Focus.paused ? 0.5 : 1
                    }
                    Row {   // twenty blocks fill up as the time goes
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 3
                        Repeater {
                            model: 20
                            Rectangle {
                                required property int index
                                width: 12; height: 8
                                color: Focus.active && index < Math.round(Focus.progress * 20) ? Theme.screenText : "transparent"
                                border.width: 1; border.color: Theme.screenText
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Repeater {
                    model: Focus.rounds
                    Tomato { required property int index; full: index < Focus.round % Focus.rounds || (Focus.round > 0 && Focus.round % Focus.rounds === 0 && Focus.phase === "long") }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Today: " + Focus.todayRounds + (Focus.todayRounds === 1 ? " round" : " rounds") + " · " + Focus.todayMinutes + " min"
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink
                }
            }

            RowLayout {
                spacing: 10
                Button { id: mainBtn; text: win.mainWord; key: "P"; fill: Theme.fill(1); onClicked: Focus.toggle() }
                Button { text: "Skip"; key: "N"; enabled: Focus.active; opacity: enabled ? 1 : 0.5; onClicked: Focus.skip() }
                Button { text: "+5 min"; key: "M"; enabled: Focus.active; opacity: enabled ? 1 : 0.5; onClicked: Focus.more() }
                Button { text: "Stop"; key: "S"; enabled: Focus.active; opacity: enabled ? 1 : 0.5; onClicked: Focus.stop() }
                Item { Layout.fillWidth: true }
            }

            Text {
                text: "For which quest?"
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink
            }
            Box {
                Layout.fillWidth: true; Layout.fillHeight: true
                drop: 0
                Flickable {
                    anchors.fill: parent; anchors.margins: 6
                    contentHeight: picks.implicitHeight
                    clip: true
                    Column {
                        id: picks
                        width: parent.width
                        Repeater {
                            id: pickRows
                            model: [{ id: 0, text: "No quest, just focus" }].concat(win.quests)
                            Rectangle {
                                id: pick
                                required property var modelData
                                readonly property bool on: Focus.quest === modelData.id
                                width: picks.width; height: 28
                                color: on ? Theme.ink : hover.hovered ? Theme.fill(4) : "transparent"
                                activeFocusOnTab: true
                                onActiveFocusChanged: if (activeFocus) win.keysOn = modelData.id
                                Component.onDestruction: if (activeFocus) keeper.lost()
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Focus.setQuest(modelData.id); event.accepted = true }
                                }
                                Text {
                                    x: 10; width: parent.width - 70; anchors.verticalCenter: parent.verticalCenter
                                    text: (pick.on ? "▶  " : "     ") + pick.modelData.text
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 12
                                    color: pick.on ? Theme.paper : Theme.ink
                                }
                                Row {
                                    anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    visible: (pick.modelData.tomatoes ?? 0) > 0
                                    Tomato { size: 10; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: " " + (pick.modelData.tomatoes ?? 0); font.family: Theme.monoFont; font.pixelSize: 11; color: pick.on ? Theme.paper : Theme.ink }
                                }
                                FocusRing { gap: 1 }
                                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: Focus.setQuest(pick.modelData.id) }
                            }
                        }
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: Focus.workMinutes + " min rounds, " + Focus.shortMinutes + " min breaks, a " + Focus.longMinutes
                      + " min break after " + Focus.rounds + ".  Settings > Focus changes them."
                font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
            }
        }

        Keys.onPressed: event => {
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
            const k = event.key
            if (k === Qt.Key_P) Focus.toggle()
            else if (k === Qt.Key_N && Focus.active) Focus.skip()
            else if (k === Qt.Key_M && Focus.active) Focus.more()
            else if (k === Qt.Key_S && Focus.active) Focus.stop()
            else return
            event.accepted = true
        }
    }
}
