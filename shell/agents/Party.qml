import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// The Party: every agent you run, drawn as a little monitor, in a real window
// you can move and tile. When one of them asks something, "Your call" sits on
// top: A allows, D denies, O opens its terminal. Super + Shift + A.
FloatingWindow {
    id: party
    title: "HotCoffee Party"
    implicitWidth: 1120; implicitHeight: 720
    minimumSize: Qt.size(520, 360)
    color: Theme.paper
    visible: shown
    ShownSync { owner: party }    // closed by the compositor: the next open still shows it

    property bool shown: false
    signal newAgent()
    property string openKey: ""
    property int tab: 0                 // 0 Party, 1 Today, 2 Toolkit, 3 Usage
    readonly property var openSession: Agents.sessions.find(s => s.key === openKey) ?? null
    function show(key) { tab = 0; openKey = key || ""; shown = true }
    function showPanel(name) {
        tab = Math.max(0, ["party", "history", "toolkit", "usage"].indexOf(name)); openKey = ""; shown = true
    }

    IpcHandler {
        target: "agents"
        function toggle(): void { party.shown = !party.shown }
        function open(): void   { party.shown = true }
        function close(): void  { party.shown = false }
        function story(key: string): void { party.show(key) }
        function today(): void { party.showPanel("history") }
        function panel(name: string): void { party.showPanel(name) }   // toolkit | usage | history
    }

    // The question at the front of the line, and whom it belongs to
    readonly property var asking: Agents.needing.find(s => Agents.canAnswer(s)) ?? Agents.needing[0] ?? null
    function decide(behavior) {
        const s = asking
        if (!s) return
        const key = s.helper ? s.parentKey : s.key
        if (behavior === "terminal") Agents.focusWindow(key)
        else if (Agents.canAnswer(s)) Agents.answer(key, behavior)
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: "Party"
        fill: Theme.paper
        padding: 0
        tabs: ["Party", "Today", "Toolkit", "Usage"]
        tab: party.tab
        onTabPicked: i => { party.tab = i; party.openKey = "" }
        onClosed: party.shown = false
        onTitleDragged: party.startSystemMove()

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) { if (party.openKey !== "") party.openKey = ""; else party.shown = false }
                else if (party.tab !== 0 || !party.asking) return
                else if (e.key === Qt.Key_A) party.decide("allow")
                else if (e.key === Qt.Key_D) party.decide("deny")
                else if (e.key === Qt.Key_O) party.decide("terminal")
                else return
                e.accepted = true
            }

            // ---------- Party ----------
            Flickable {
                id: list
                visible: party.tab === 0 && !party.openSession
                anchors.fill: parent; anchors.bottomMargin: foot.height
                contentHeight: col.implicitHeight + 28
                clip: true
                ColumnLayout {
                    id: col
                    x: 14; y: 14
                    width: list.width - 28
                    spacing: 14

                    YourCall { Layout.fillWidth: true; session: party.asking; visible: !!party.asking; onDecided: b => party.decide(b) }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 14; rowSpacing: 14
                        Repeater {
                            model: Agents.tree
                            Member {
                                required property var modelData
                                required property int index
                                node: modelData
                                fill: Theme.fill(index % 5)
                                Layout.fillWidth: true; Layout.fillHeight: true
                                Layout.preferredWidth: 1
                                onOpened: key => party.openKey = key
                            }
                        }
                    }

                    // nobody here yet
                    ColumnLayout {
                        visible: Agents.tree.length === 0
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 40
                        spacing: 10
                        Monitor { Layout.alignment: Qt.AlignHCenter; state_: "idle"; tint: Theme.fill(2) }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "The party is empty."
                            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.ink
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Start claude or codex in a terminal and it joins here."
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }
                    }
                }
            }

            // ---------- one agent's story ----------
            Loader {
                anchors.fill: parent; anchors.margins: 14; anchors.bottomMargin: foot.height + 14
                active: party.tab === 0 && !!party.openSession
                sourceComponent: StoryView { session: party.openSession; onClosed: party.openKey = "" }
            }

            // ---------- Today, Toolkit, Usage ----------
            Loader {
                anchors.fill: parent; anchors.margins: 14; anchors.bottomMargin: foot.height + 14
                active: party.tab > 0
                sourceComponent: party.tab === 1 ? today : party.tab === 2 ? toolkit : usage
            }
            Component { id: today;   HistoryView { onClosed: party.tab = 0 } }
            Component { id: toolkit; ToolkitView { onClosed: party.tab = 0 } }
            Component { id: usage;   UsageView   { onClosed: party.tab = 0 } }

            // ---------- the line at the bottom ----------
            Rectangle {
                id: foot
                anchors.bottom: parent.bottom
                width: parent.width; height: 24
                color: Theme.fill(3)
                Rectangle { width: parent.width; height: Theme.line; color: Theme.ink }
                Text {
                    anchors.verticalCenter: parent.verticalCenter; x: 10
                    text: {
                        const p = [Agents.count + (Agents.count === 1 ? " member" : " members")]
                        if (Agents.needing.length) p.push(Agents.needing.length + " waiting on you")
                        if (Agents.working.length) p.push(Agents.working.length + " working")
                        if (Agents.finished.length) p.push(Agents.finished.length + " done")
                        return p.join("  ·  ")
                    }
                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink
                }
                Text {   // start one: who, where, and a first prompt
                    id: newOne
                    anchors.verticalCenter: parent.verticalCenter; anchors.right: keysHint.visible ? keysHint.left : parent.right; anchors.rightMargin: 12
                    text: "[+ New agent]"
                    font.family: Theme.monoFont; font.pixelSize: 11; font.weight: Font.DemiBold; color: Theme.ink
                    font.underline: newHover.hovered
                    HoverHandler { id: newHover; cursorShape: Qt.PointingHandCursor }
                    activeFocusOnTab: true
                    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { party.newAgent(); event.accepted = true } }
                    FocusRing {}
                    TapHandler { onTapped: party.newAgent() }
                }
                Text {
                    id: keysHint
                    anchors.verticalCenter: parent.verticalCenter; anchors.right: parent.right; anchors.rightMargin: 10
                    visible: !!party.asking && party.tab === 0
                    text: "A allow  ·  D deny  ·  O terminal  ·  Esc close"
                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.muted
                }
            }
        }
    }
    onVisibleChanged: if (visible) { if (party.asking) body.forceActiveFocus(); else frame.focusTabs() }
}
