import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// History: every request that finished, newest first. Search it, pick a day,
// unfold a row for its result and steps, and pick a conversation up again.
Rectangle {
    id: root
    signal closed()
    color: "transparent"
    TapHandler { onTapped: root.forceActiveFocus() }
    Component.onCompleted: Agents.loadHistory()

    readonly property var shown: Agents.historyShown
    readonly property int total: shown.reduce((n, h) => n + (h.took ?? 0), 0)
    readonly property int spent: shown.reduce((n, h) => n + Agents.fresh(h.tokens), 0)
    readonly property var ranges: [{ id: "today", name: "Today" }, { id: "yesterday", name: "Yesterday" },
                                   { id: "week", name: "This week" }, { id: "all", name: "All" }]
    readonly property string rangeName: ranges.find(r => r.id === Agents.historyRange)?.name ?? "Today"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 34
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Text {
                text: root.rangeName
                font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                visible: root.shown.length > 0
                elide: Text.ElideRight
                text: root.shown.length + (root.shown.length === 1 ? " request finished" : " requests finished") + "  ·  " + Agents.took(root.total) + " of agent work"
                    + (root.spent > 0 ? "  ·  " + Agents.tokens(root.spent) + " tokens" : "")
                font.family: Theme.uiFont; font.pixelSize: 14
                color: Theme.muted
            }
            Item { Layout.fillWidth: true; visible: root.shown.length === 0 }
            PillButton { text: "Back"; onPressed: root.closed() }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            // Search: what was asked, the project, the agent
            Rectangle {
                Layout.preferredWidth: 360; Layout.preferredHeight: 38
                color: Theme.alpha(Theme.text, 0.06)
                border.width: input.activeFocus ? 2 : 1
                border.color: input.activeFocus ? Theme.accent : Theme.outline
                Text {
                    id: lens
                    x: 15
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: Theme.iconFont; font.pixelSize: 13
                    color: input.activeFocus ? Theme.accent : Theme.muted
                }
                TextInput {
                    id: input
                    activeFocusOnTab: true
                    anchors { left: lens.right; leftMargin: 10; right: wipe.left; rightMargin: 6; verticalCenter: parent.verticalCenter }
                    clip: true
                    font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
                    color: Theme.text
                    selectionColor: Theme.accent; selectedTextColor: Theme.bg
                    selectByMouse: true
                    // Follows a search set from outside, except while you are typing
                    Binding on text { value: Agents.historyQuery; when: !input.activeFocus }
                    onTextEdited: Agents.historyQuery = text
                    Keys.onEscapePressed: event => {
                        if (text !== "") Agents.historyQuery = text = ""
                        else event.accepted = false
                    }
                    Text {
                        visible: input.text === ""
                        text: "Search requests, projects, agents"
                        font: input.font
                        color: Theme.muted
                    }
                }
                Text {
                    id: wipe
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    visible: Agents.historyQuery !== ""
                    width: visible ? implicitWidth : 0
                    text: ""
                    font.family: Theme.iconFont; font.pixelSize: 12
                    color: Theme.muted
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    activeFocusOnTab: true
                    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Agents.historyQuery = ""; input.text = ""; event.accepted = true } }
                    FocusRing {}
                    TapHandler { onTapped: { Agents.historyQuery = ""; input.text = "" } }
                }
                HoverHandler { cursorShape: Qt.IBeamCursor }
                TapHandler { onTapped: input.forceActiveFocus() }
            }
            Item { width: 6 }
            Repeater {
                model: root.ranges
                PillButton {
                    required property var modelData
                    implicitHeight: 32
                    text: modelData.name
                    primary: Agents.historyRange === modelData.id
                    onPressed: Agents.historyRange = modelData.id
                }
            }
            Item { Layout.fillWidth: true }
        }

        Text {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: root.shown.length === 0
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            text: Agents.historyQuery !== "" ? "Nothing matches “" + Agents.historyQuery + "” in " + root.rangeName.toLowerCase() + "."
                : Agents.historyRange === "today" ? "Nothing finished yet today." : "Nothing finished in this time."
            font.family: Theme.uiFont; font.pixelSize: 16
            color: Theme.muted
        }

        ListView {
            id: list
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: root.shown.length > 0
            clip: true
            spacing: 8
            boundsBehavior: Flickable.StopAtBounds
            model: root.shown
            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool failed: modelData.outcome === "error"
                readonly property bool open: Agents.historyOpen === modelData.t
                readonly property color tint: Agents.identity(modelData)
                readonly property bool otherDay: modelData.t < Agents.midnight
                width: ListView.view.width
                height: 64 + (open ? more.implicitHeight + 14 : 0)
                color: open ? Theme.mix(Theme.surface, tint, Theme.dark ? 0.16 : 0.12) : (hover.hovered ? Theme.alpha(Theme.text, 0.08) : Theme.alpha(Theme.text, 0.05))
                border.width: open ? 1 : 0
                border.color: Theme.alpha(tint, 0.7)
                clip: true
                Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }

                Item {
                    id: head
                    width: parent.width; height: 64
                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    activeFocusOnTab: true
                    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Agents.historyOpen = row.open ? 0 : row.modelData.t; event.accepted = true } }
                    FocusRing {}
                    TapHandler { onTapped: Agents.historyOpen = row.open ? 0 : row.modelData.t }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16; anchors.rightMargin: 18
                        spacing: 14
                        Text {
                            Layout.preferredWidth: row.otherDay ? 92 : 40
                            text: Qt.formatDateTime(new Date(row.modelData.t * 1000), row.otherDay ? "d MMM HH:mm" : "HH:mm")
                            font.family: Theme.monoFont; font.pixelSize: 13
                            color: Theme.muted
                        }
                        Rectangle {
                            width: 34; height: 34
                            color: row.failed ? Theme.needs : Theme.done
                            Text {
                                anchors.centerIn: parent
                                text: row.failed ? Agents.icons.error : Agents.icons.done
                                font.family: Theme.iconFont; font.pixelSize: 15
                                color: Theme.bg
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.prompt || "(no request text)"
                                elide: Text.ElideRight
                                font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Text {
                                Layout.fillWidth: true
                                textFormat: Text.StyledText
                                text: "<font color='" + row.tint + "'>●</font>  " + Agents.label(row.modelData.agent) + (row.modelData.origin === "thread" ? " thread" : "") + " · " + (row.modelData.project || "no project")
                                    + (row.modelData.result && !row.open ? "  ·  " + row.modelData.result.split("\n")[0].replace(/</g, "&lt;") : "")
                                elide: Text.ElideRight
                                font.family: Theme.uiFont; font.pixelSize: 12
                                color: Theme.muted
                            }
                        }
                        Text {
                            text: Agents.took(row.modelData.took) + "  ·  " + row.modelData.steps + (row.modelData.steps === 1 ? " step" : " steps")
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: row.failed ? Theme.needs : Theme.text
                        }
                        Text {
                            text: row.open ? "" : ""
                            font.family: Theme.iconFont; font.pixelSize: 11
                            color: Theme.muted
                        }
                    }
                }

                // Unfolded: how it ended, the steps in plain words, and a way back in
                ColumnLayout {
                    id: more
                    anchors { left: parent.left; right: parent.right; top: head.bottom; leftMargin: 70; rightMargin: 22 }
                    visible: row.open || row.height > 66
                    opacity: row.open ? 1 : 0
                    spacing: 12
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: row.modelData.result ?? ""
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 9; elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 14
                        lineHeight: 1.25
                        color: Theme.text
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            // the same few big steps as in an agent's story
                            model: !row.open ? [] : Agents.steps({ state: "done", events: (row.modelData.events ?? []) }).slice(0, 12)
                            Rectangle {
                                required property var modelData
                                width: Math.min(stepRow.implicitWidth + 22, more.width); height: 30
                                color: Theme.alpha(Theme.text, 0.07)
                                Row {
                                    id: stepRow
                                    x: 11
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 7
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon ?? ""
                                        font.family: Theme.iconFont; font.pixelSize: 12
                                        color: row.tint
                                    }
                                    Text {
                                        text: modelData.title
                                        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                        color: Theme.text
                                    }
                                    Text {
                                        visible: text !== ""
                                        width: Math.min(implicitWidth, 260)
                                        elide: Text.ElideMiddle
                                        text: modelData.sub ?? ""
                                        font.family: Theme.uiFont; font.pixelSize: 12
                                        color: Theme.muted
                                    }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            readonly property var tk: row.modelData.tokens ?? null
                            text: (tk && Agents.fresh(tk) > 0
                                    ? Agents.tokens(Agents.fresh(tk)) + " tokens" + (tk.cost > 0 ? "  ·  about " + Agents.money(tk.cost) + " at API prices" : "")
                                    : "tokens not counted")
                                + (row.modelData.model ? "  ·  " + row.modelData.model.replace(/^claude-/, "") : "")
                                + (row.modelData.cwd ? "  ·  " + row.modelData.cwd.replace(/^\/home\/[^\/]+/, "~") : "")
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.muted
                        }
                        PillButton {
                            visible: Agents.canResume(row.modelData)
                            text: "Resume"
                            primary: true; tint: row.tint
                            onPressed: Agents.resume(row.modelData)
                        }
                    }
                }
            }
        }
    }
}
