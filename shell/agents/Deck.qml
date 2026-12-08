import QtQuick
import QtQuick.Layouts
import qs.services

// The Agents deck: a header, then the agents drawn in the style you chose
// (Coffee Bar or Studio). Clicking an agent opens its story.
Item {
    id: deck
    property string openKey: ""
    readonly property var openSession: Agents.sessions.find(s => s.key === openKey) ?? null
    function open(key) { openKey = key }
    // A panel over the deck: "" | "history" | "toolkit" | "usage"
    property string panel: ""
    function show(name) { panel = name }

    ColumnLayout {
        anchors.fill: parent
        spacing: 18
        opacity: deck.openSession || deck.panel !== "" ? 0.25 : 1
        Behavior on opacity { NumberAnimation { duration: 200 } }

        RowLayout {
            Layout.fillWidth: true
            spacing: 18
            Text {
                text: "Agents"
                font.family: Theme.uiFont; font.pixelSize: 28; font.weight: Font.DemiBold
                color: Theme.text
            }
            Repeater {
                model: [
                    { n: Agents.needing.length,  t: Agents.needing.length === 1 ? "needs you" : "need you", s: "needs" },
                    { n: Agents.working.length,  t: "working", s: "working" },
                    { n: Agents.finished.length, t: "done",    s: "done" },
                ]
                Row {
                    required property var modelData
                    spacing: 7
                    visible: modelData.n > 0
                    Lamp { state_: modelData.s; size: 9; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: modelData.n + " " + modelData.t
                        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                        color: Theme.text
                    }
                }
            }
            Repeater {   // something went wrong
                model: Agents.troubled.length > 0 ? [Agents.troubled.length] : []
                Row {
                    required property int modelData
                    spacing: 7
                    Lamp { state_: "needs"; size: 9; anchors.verticalCenter: parent.verticalCenter }
                    Text {
                        text: modelData + " stopped"
                        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                        color: Theme.text
                    }
                }
            }
            Item { Layout.fillWidth: true }
            PillButton { text: "Toolkit"; onPressed: deck.panel = "toolkit" }
            PillButton { text: "Usage"; onPressed: deck.panel = "usage" }
            PillButton { text: "Today"; onPressed: deck.panel = "history" }

            // Style switch
            Rectangle {
                implicitHeight: 34; implicitWidth: styles.implicitWidth + 8; radius: 17
                color: Theme.panel
                border.width: 1; border.color: Theme.outline
                Row {
                    id: styles
                    anchors.centerIn: parent
                    Repeater {
                        model: [{ id: "cafe", name: "Coffee Bar" }, { id: "studio", name: "Studio" }]
                        Rectangle {
                            required property var modelData
                            readonly property bool on: Settings.agentsStyle === modelData.id
                            width: label.implicitWidth + 28; height: 26; radius: 13
                            color: on ? Theme.accent : "transparent"
                            Behavior on color { ColorAnimation { duration: 160 } }
                            Text {
                                id: label
                                anchors.centerIn: parent
                                text: parent.modelData.name
                                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: parent.on ? Theme.bg : Theme.text
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: Settings.set("agents.style", parent.modelData.id) }
                        }
                    }
                }
            }
        }

        // Nobody here yet
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: Agents.count === 0
            spacing: 10
            Item { Layout.fillHeight: true }
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 170; height: 170
                Cup { visible: Settings.agentsStyle === "cafe"; state_: "idle"; tint: Theme.accent }
                Robot { visible: Settings.agentsStyle !== "cafe"; anchors.centerIn: parent; state_: "idle"; tint: Theme.accent }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "No agents running"
                font.family: Theme.uiFont; font.pixelSize: 20; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Start claude or codex in a terminal and it takes a seat here."
                font.family: Theme.uiFont; font.pixelSize: 14
                color: Theme.muted
            }
            Item { Layout.fillHeight: true }
        }

        Loader {
            Layout.fillWidth: true; Layout.fillHeight: true
            active: Agents.count > 0
            visible: active
            sourceComponent: Settings.agentsStyle === "studio" ? studio : cafe
        }
        Component { id: cafe;   CafeView   { onPicked: key => deck.open(key) } }
        Component { id: studio; StudioView { onPicked: key => deck.open(key) } }
    }

    // The story of one agent, over the deck
    Item {
        anchors.fill: parent
        visible: deck.openSession !== null
        TapHandler { onTapped: deck.openKey = "" }
        Loader {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 1100)
            height: Math.min(parent.height - 20, 720)
            active: deck.openSession !== null
            sourceComponent: StoryView {
                session: deck.openSession
                onClosed: deck.openKey = ""
            }
        }
    }

    // Toolkit, Usage and Today open as a panel over the deck
    Item {
        anchors.fill: parent
        visible: deck.panel !== ""
        TapHandler { onTapped: deck.panel = "" }
        Loader {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, deck.panel === "history" ? 1100 : 1500)
            height: Math.min(parent.height - 20, deck.panel === "history" ? 720 : 860)
            active: deck.panel !== ""
            sourceComponent: deck.panel === "toolkit" ? toolkit : deck.panel === "usage" ? usage : history
        }
        Component { id: history; HistoryView { onClosed: deck.panel = "" } }
        Component { id: toolkit; ToolkitView { onClosed: deck.panel = "" } }
        Component { id: usage;   UsageView   { onClosed: deck.panel = "" } }
    }
}
