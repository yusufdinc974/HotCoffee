import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// The Quest log: you as a player (level, title, XP, streak), your quests,
// today's board, badges and the log of what earned what. With the game off
// it is a plain to-do list. Super + O.
FloatingWindow {
    id: log
    title: "HotCoffee Quests"
    implicitWidth: 640; implicitHeight: 600
    minimumSize: Qt.size(440, 380)
    color: Theme.paper
    visible: shown
    ShownSync { owner: log }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property int tab: 0
    readonly property var tabs: Game.on ? ["Quests", "Today", "Worlds", "Badges", "Log"] : (GitHub.ready ? ["To-do", "Repos"] : ["To-do"])
    readonly property string page_: ["quests", "today", "worlds", "badges", "log"][Game.on ? tab : ([0, 2][tab] ?? 0)] ?? "quests"
    onTabsChanged: if (tab >= tabs.length) tab = 0

    IpcHandler {
        target: "quests"
        function toggle(): void { log.shown = !log.shown }
        function open(): void   { log.shown = true }
        function close(): void  { log.shown = false }
        function page(name: string): void { log.tab = Math.max(0, ["quests", "today", "worlds", "badges", "log"].indexOf(name)); log.shown = true }
    }

    // Agents at work are quests too: whatever you asked them
    readonly property var agentQuests: Agents.sessions.filter(s => !s.helper && (s.state === "working" || s.state === "needs"))

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: Game.word("Quest log", "To-do")
        fill: Theme.paper
        padding: 0
        tabs: log.tabs
        tab: log.tab
        onTabPicked: i => log.tab = i
        onClosed: log.shown = false
        onTitleDragged: log.startSystemMove()

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: log.shown = false

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14
                spacing: 14

                Operator { Layout.fillWidth: true; visible: Game.on }

                // ---------- Quests ----------
                Flickable {
                    visible: log.page_ === "quests"
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentHeight: quests.implicitHeight
                    clip: true
                    ColumnLayout {
                        id: quests
                        width: parent.width
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Box {
                                Layout.fillWidth: true
                                implicitHeight: 28
                                drop: 0
                                FocusRing { target: entry; x: -3; y: -3; width: parent.width + 6; height: parent.height + 6 }
                                TextInput {
                                    id: entry
                                    activeFocusOnTab: true
                                    anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.ink
                                    selectionColor: Theme.accent
                                    clip: true
                                    onAccepted: { Game.addQuest(text); text = "" }
                                    Text {
                                        visible: entry.text === ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: Game.word("A new quest: anything you want to get done", "Something to do")
                                        font: entry.font; color: Theme.muted
                                    }
                                }
                            }
                            Button { text: "Add"; fill: Theme.fill(2); onClicked: { Game.addQuest(entry.text); entry.text = "" } }
                        }

                        Heading { text: Game.word("Your quests", "To do") ; count: Game.openQuests.length }
                        Repeater {
                            model: Game.quests
                            QuestRow {
                                required property var modelData
                                Layout.fillWidth: true
                                text: modelData.text
                                done: !!modelData.done
                                reward: Game.on && !modelData.done ? "+20 XP" : ""
                                tomatoes: modelData.tomatoes ?? 0
                                focusable: !modelData.done
                                focusing: Focus.working && Focus.quest === modelData.id
                                onFocused: { Focus.start(modelData.id); Quickshell.execDetached([Theme.riceId, "focus", "open"]) }
                                onTicked: Game.finishQuest(modelData.id)
                                onDropped: Game.dropQuest(modelData.id)
                            }
                        }
                        Text {
                            visible: Game.quests.length === 0
                            text: "Nothing yet. Type one above and press Enter."
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }

                        Heading { visible: Reading.goal > 0 || Reading.underway.length > 0; text: Game.word("Reading quests", "Reading"); count: (Reading.goal > 0 && !Reading.goalMet ? 1 : 0) + Math.min(3, Reading.underway.length); Layout.topMargin: 8 }
                        QuestRow {
                            visible: Reading.goal > 0
                            Layout.fillWidth: true
                            text: "Read " + Reading.goal + " pages today"
                            agent: true
                            done: Reading.goalMet
                            tint: Theme.fill(2)
                            status: Reading.today + " / " + Reading.goal
                            reward: Game.on && !Reading.goalMet ? "+15 XP" : ""
                            opens: true
                            onOpened: Quickshell.execDetached([Theme.riceId, "read", "toggle"])
                        }
                        Repeater {
                            model: Reading.underway.slice(0, 3)
                            QuestRow {
                                required property var modelData
                                Layout.fillWidth: true
                                text: "Finish " + modelData.name
                                agent: true
                                tint: Theme.fill(3)
                                status: Reading.percent(modelData) + "%"
                                reward: Game.on ? "+25 XP" : ""
                                opens: true
                                onOpened: Reading.open(modelData.path)
                            }
                        }

                        Heading { visible: Calendar.today.length > 0; text: Game.word("Today's meetings", "Today"); count: Calendar.today.length; Layout.topMargin: 8 }
                        Repeater {
                            model: Calendar.today
                            QuestRow {
                                required property var modelData
                                Layout.fillWidth: true
                                text: Calendar.when(modelData) + "  ·  " + modelData.title
                                agent: true
                                done: Calendar.over(modelData)
                                tint: Theme.fill(1)
                                status: modelData.all_day ? "all day" : ""
                                reward: Game.on && !modelData.all_day && !Calendar.over(modelData) ? "+10 XP" : ""
                            }
                        }

                        Heading { visible: GitHub.ready; text: "GitHub"; count: GitHub.quests.length; Layout.topMargin: 8 }
                        Repeater {
                            model: GitHub.quests
                            QuestRow {
                                required property var modelData
                                Layout.fillWidth: true
                                text: modelData.title + "  ·  " + modelData.repo.split("/")[1] + " #" + modelData.number
                                agent: true
                                tint: modelData.kind === "review" ? Theme.fill(1) : modelData.kind === "pr" ? Theme.fill(2) : Theme.fill(3)
                                status: GitHub.kindWord(modelData.kind)
                                reward: Game.on ? (modelData.kind === "pr" ? "+15 XP" : modelData.kind === "assigned" ? "+10 XP" : "") : ""
                                link: modelData.url
                            }
                        }
                        Text {
                            visible: GitHub.ready && GitHub.quests.length === 0
                            text: "Nothing on GitHub waits on you."
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }

                        Heading { text: Game.word("Agent quests", "Agents at work"); count: log.agentQuests.length; Layout.topMargin: 8 }
                        Repeater {
                            model: log.agentQuests
                            QuestRow {
                                required property var modelData
                                Layout.fillWidth: true
                                text: (modelData.prompt || "Working") + "  ·  " + (modelData.project || "no project")
                                tint: Agents.identity(modelData)
                                agent: true
                                status: modelData.state === "needs" ? "needs you" : "working"
                                reward: Game.on ? "+10 XP" : ""
                            }
                        }
                        Text {
                            visible: log.agentQuests.length === 0
                            text: "No agent is working right now."
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }
                    }
                }

                // ---------- Today ----------
                GridLayout {
                    visible: log.page_ === "today"
                    Layout.fillWidth: true
                    columns: 2; columnSpacing: 14; rowSpacing: 14
                    Repeater {
                        model: [
                            { n: "+" + Game.today.xp, t: "XP today" },
                            { n: Game.streak, t: Game.streak === 1 ? "day in a row" : "days in a row" },
                            { n: Game.today.agent_done, t: "requests finished by agents" },
                            { n: Game.today.call, t: "questions you answered" },
                            { n: Game.today.quest, t: "quests done" },
                            { n: Game.badgeCount + " / " + Game.badges.length, t: "badges" },
                        ]
                        Box {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 70
                            fill: Theme.fill(index % 5)
                            Column {
                                x: 12; anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                Text { text: String(modelData.n); font.family: Theme.monoFont; font.pixelSize: 22; font.weight: Font.DemiBold; color: Theme.ink }
                                Text { text: modelData.t; font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.ink }
                            }
                        }
                    }
                }
                Contributions { visible: log.page_ === "today" && GitHub.ready; Layout.fillWidth: true }
                Item { visible: log.page_ === "today"; Layout.fillHeight: true }

                // ---------- Worlds: your repositories ----------
                Flickable {
                    visible: log.page_ === "worlds"
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentHeight: worldList.implicitHeight + 6
                    clip: true
                    ColumnLayout {
                        id: worldList
                        width: parent.width - 6
                        spacing: 12
                        Text {
                            visible: !GitHub.ready
                            Layout.fillWidth: true; wrapMode: Text.Wrap
                            text: GitHub.on ? (GitHub.error || "Waiting for the first sync with GitHub (through gh auth login).") : "GitHub is off in Settings."
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }
                        Repeater {
                            model: GitHub.worlds
                            World { required property var modelData; required property int index; Layout.fillWidth: true; repo: modelData; fill: Theme.fill(index % 5) }
                        }
                    }
                }

                // ---------- Badges ----------
                Flickable {
                    visible: log.page_ === "badges"
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentHeight: badgeGrid.implicitHeight + 6
                    clip: true
                    GridLayout {
                        id: badgeGrid
                        width: parent.width - 6
                        columns: 3; columnSpacing: 12; rowSpacing: 12
                        Repeater {
                            model: Game.badges
                            Box {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                implicitHeight: 74
                                fill: modelData.got ? Theme.fill(index % 5) : Theme.paper
                                drop: modelData.got ? 3 : 0
                                opacity: modelData.got ? 1 : 0.55
                                Column {
                                    x: 10; y: 9; width: parent.width - 20
                                    spacing: 3
                                    Text { text: modelData.got ? modelData.name : "? ? ?"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                                    Text { width: parent.width; text: modelData.hint; wrapMode: Text.Wrap; font.family: Theme.uiFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.8 }
                                }
                            }
                        }
                    }
                }

                // ---------- Log ----------
                Box {
                    visible: log.page_ === "log"
                    Layout.fillWidth: true; Layout.fillHeight: true
                    fill: Theme.screen
                    drop: 0
                    ListView {
                        anchors.fill: parent; anchors.margins: 10
                        clip: true
                        model: Game.events
                        spacing: 3
                        delegate: RowLayout {
                            required property var modelData
                            width: ListView.view.width
                            spacing: 10
                            Text { text: Qt.formatDateTime(new Date(modelData.t * 1000), "ddd HH:mm"); font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.screenText; opacity: 0.6 }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.text; font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.screenText }
                            Text { visible: modelData.xp > 0; text: "+" + modelData.xp; font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.done }
                        }
                        Text {
                            visible: Game.events.length === 0
                            text: "> nothing yet. Finish a quest, or let an agent finish something."
                            font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.screenText
                        }
                    }
                }
            }
        }
    }
    onVisibleChanged: if (visible) frame.focusTabs()

    component Heading: RowLayout {
        property alias text: label.text
        property int count: 0
        Layout.fillWidth: true
        spacing: 8
        Text { id: label; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
        Text { text: parent.count; font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.muted }
        Rectangle { Layout.fillWidth: true; implicitHeight: Theme.line; color: Theme.ink; opacity: 0.4 }
    }
}
