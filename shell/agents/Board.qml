import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// The Agents view: every session on the left, the selected one in detail
// on the right (what it was asked, what it is doing, its timeline).
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-agents"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property bool shown: false
    property string selectedKey: ""
    readonly property var selected: Agents.sessions.find(s => s.key === selectedKey) ?? Agents.sessions[0] ?? null

    function show(key) { if (key) selectedKey = key; shown = true }

    IpcHandler {
        target: "agents"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }

    // Dimmed backdrop: click it to close
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Theme.dark ? 0.45 : 0.25)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        TapHandler { onTapped: win.shown = false }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 160, 1040)
        height: Math.min(parent.height - 160, 640)
        radius: 26
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.96)
        border.width: 1
        border.color: Theme.outline
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        focus: true
        Keys.onEscapePressed: win.shown = false
        TapHandler {}   // clicks on the card do not reach the backdrop

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 18

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Text {
                    text: "Agents"
                    font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Item { Layout.fillWidth: true }
                Repeater {
                    model: [
                        { n: Agents.needing.length,  t: Agents.needing.length === 1 ? "needs you" : "need you", s: "needs" },
                        { n: Agents.working.length,  t: "working",  s: "working" },
                        { n: Agents.finished.length, t: "done",     s: "done" },
                    ]
                    Row {
                        required property var modelData
                        spacing: 6
                        visible: modelData.n > 0
                        Lamp { state_: modelData.s; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: modelData.n + " " + modelData.t
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                            color: Theme.text
                        }
                    }
                }
            }

            // Empty state
            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                visible: Agents.count === 0
                spacing: 8
                Item { Layout.fillHeight: true }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "No agents running"
                    font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Start an agent in a terminal and it appears here."
                    font.family: Theme.uiFont; font.pixelSize: 13
                    color: Theme.muted
                }
                Item { Layout.fillHeight: true }
            }

            RowLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                visible: Agents.count > 0
                spacing: 18

                // Sessions
                ListView {
                    Layout.preferredWidth: 330
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    model: Agents.sessions
                    delegate: AgentRow {
                        required property var modelData
                        session: modelData
                        width: ListView.view.width
                        implicitHeight: 52
                        selected: win.selected !== null && modelData.key === win.selected.key
                        onPressed: win.selectedKey = modelData.key
                    }
                }

                Rectangle { Layout.fillHeight: true; width: 1; color: Theme.outline }

                // Detail
                ColumnLayout {
                    id: detail
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 14
                    readonly property var s: win.selected

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            text: detail.s ? Agents.label(detail.s.agent) + "  ·  " + (detail.s.project || "no project") : ""
                            font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Rectangle {
                            implicitHeight: 22; implicitWidth: stateLabel.implicitWidth + 18; radius: 11
                            readonly property color tint: detail.s ? Agents.colorOf(detail.s.state) : Theme.muted
                            color: Qt.rgba(tint.r, tint.g, tint.b, 0.18)
                            Text {
                                id: stateLabel
                                anchors.centerIn: parent
                                text: detail.s ? Agents.stateText(detail.s.state) + "  " + Agents.elapsed(detail.s.since) : ""
                                font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                                color: parent.tint
                            }
                        }
                        Item { Layout.fillWidth: true }
                        PillButton {
                            text: "Jump to window"
                            primary: true
                            visible: detail.s && detail.s.window !== ""
                            onPressed: { Agents.focusWindow(detail.s.key); win.shown = false }
                        }
                    }

                    // Facts
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 16; rowSpacing: 5
                        component Key: Text { font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted }
                        component Val: Text {
                            Layout.fillWidth: true; elide: Text.ElideMiddle
                            font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.text
                        }
                        Key { text: "Folder" }
                        Val { text: detail.s ? detail.s.cwd.replace(Quickshell.env("HOME"), "~") : "" }
                        Key { text: "Branch"; visible: detail.s && detail.s.branch !== "" }
                        Val { text: detail.s?.branch ?? ""; visible: detail.s && detail.s.branch !== "" }
                        Key { text: "Model"; visible: detail.s && (detail.s.model ?? "") !== "" }
                        Val { text: detail.s?.model ?? ""; visible: detail.s && (detail.s.model ?? "") !== "" }
                        Key { text: "Session" }
                        Val {
                            text: detail.s ? "started " + Agents.elapsed(detail.s.started) + " ago  ·  "
                                + detail.s.prompts + (detail.s.prompts === 1 ? " prompt" : " prompts") + "  ·  "
                                + detail.s.tools + (detail.s.tools === 1 ? " tool call" : " tool calls") : ""
                        }
                    }

                    // Last prompt
                    Rectangle {
                        Layout.fillWidth: true
                        visible: detail.s && detail.s.prompt !== ""
                        implicitHeight: promptText.implicitHeight + 20
                        radius: 12
                        color: Theme.faint
                        Text {
                            id: promptText
                            x: 12; y: 10; width: parent.width - 24
                            text: detail.s?.prompt ?? ""
                            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.text
                        }
                    }

                    Text {
                        text: "Timeline"
                        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                        color: Theme.muted
                    }
                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: detail.s ? detail.s.events.slice().reverse() : []
                        delegate: RowLayout {
                            required property var modelData
                            width: ListView.view.width
                            spacing: 10
                            Text {
                                text: Agents.clock(modelData.t)
                                font.family: Theme.monoFont; font.pixelSize: 11
                                color: Theme.muted
                            }
                            Rectangle {
                                width: 7; height: 7; radius: 3.5
                                color: modelData.kind === "needs" ? Theme.needs : modelData.kind === "done" ? Theme.done
                                     : modelData.kind === "prompt" ? Theme.accent : Theme.muted
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.kind === "prompt" ? "You: " + modelData.text : modelData.text
                                elide: Text.ElideRight
                                font.family: modelData.kind === "tool" || modelData.kind === "needs" ? Theme.monoFont : Theme.uiFont
                                font.pixelSize: 12
                                color: Theme.text
                            }
                        }
                    }
                }
            }
        }
    }
}
