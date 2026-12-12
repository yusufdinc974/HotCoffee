import QtQuick
import QtQuick.Layouts
import qs.services

// A closer look at one item: what it runs, which variables it needs (names
// only, never their values), how it starts, and what each agent makes of it.
Rectangle {
    id: pane
    property var item: null
    readonly property var d: item ? item.detail : ({})
    readonly property bool server: item !== null && item.kind === "mcp"

    radius: 0
    color: Theme.paper
    border.width: 1; border.color: Theme.ink
    clip: true

    // Nothing picked yet
    Column {
        anchors.centerIn: parent
        width: parent.width - 60
        spacing: 12
        visible: pane.item === null
        KindTile { anchors.horizontalCenter: parent.horizontalCenter; kind: "skill"; glyph: ""; tint: Theme.muted; size: 64 }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "Click a row to look inside"
            font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
            color: Theme.text
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "The switches turn a thing on or off for one agent. Nothing is ever deleted, and every change is shown to you before it is written."
            font.family: Theme.uiFont; font.pixelSize: 13
            color: Theme.muted
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 22
        visible: pane.item !== null
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                KindTile { kind: pane.item ? pane.item.kind : "mcp"; size: 52 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: pane.item ? pane.item.name : ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 19; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        Layout.fillWidth: true
                        text: pane.item ? Kit.kind(pane.item.kind).one + "  ·  counts " + pane.item.scope_label.replace("only ", "only on ") : ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: text !== "" && pane.item.kind !== "mcp" && pane.item.kind !== "hook"
                text: pane.item ? pane.item.desc : ""
                wrapMode: Text.Wrap
                font.family: Theme.uiFont; font.pixelSize: 13
                color: Theme.text
            }

            // Something it needs is missing on this computer
            Rectangle {
                Layout.fillWidth: true
                visible: pane.item !== null && pane.item.needs.length > 0
                implicitHeight: needText.implicitHeight + 22
                radius: 0
                color: Theme.alpha(Theme.needs, 0.16)
                Text {
                    id: needText
                    x: 14; y: 11; width: parent.width - 28
                    wrapMode: Text.Wrap
                    text: pane.item ? "  Needs " + pane.item.needs.join(", ") + ", which is not installed here. It stays listed, but will not start until it is." : ""
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                    color: Theme.text
                }
            }

            // MCP server: what it runs or where it connects
            Label { visible: pane.server && !!pane.d.command; text: "Runs this command" }
            CodeBox { Layout.fillWidth: true; visible: pane.server && !!pane.d.command; text: [pane.d.command ?? ""].concat(pane.d.args ?? []).join(" ") }
            Label { visible: !!pane.d.url; text: "Connects to" }
            CodeBox { Layout.fillWidth: true; visible: !!pane.d.url; text: pane.d.url ?? "" }
            Label {
                visible: (pane.d.env ?? []).length + (pane.d.headers ?? []).length > 0
                text: "Needs these secrets (names only, values are never shown)"
            }
            Flow {
                Layout.fillWidth: true
                visible: (pane.d.env ?? []).length + (pane.d.headers ?? []).length > 0
                spacing: 6
                Repeater {
                    model: (pane.d.env ?? []).concat((pane.d.headers ?? []).map(h => h + " header"))
                    Rectangle {
                        required property string modelData
                        width: secret.implicitWidth + 20; height: 26; radius: 0
                        color: Theme.alpha(Theme.accent, 0.16)
                        Text {
                            id: secret
                            anchors.centerIn: parent
                            text: "  " + parent.modelData + "  ••••"
                            font.family: Theme.monoFont; font.pixelSize: 11
                            color: Theme.text
                        }
                    }
                }
            }

            // Hook: when it fires and the exact command
            Label { visible: !!pane.d.event; text: "Runs on " + (pane.d.event ?? "") + (pane.d.matcher ? ", for " + pane.d.matcher : "") + ". The exact command" }
            CodeBox { Layout.fillWidth: true; visible: !!pane.d.event; text: pane.d.command ?? "" }
            Label {
                visible: pane.d.master === true
                text: pane.d.counts ? pane.d.counts.claude + " Claude Code hooks and " + pane.d.counts.codex + " Codex hooks listed below" : ""
            }

            // Skill, subagent, instruction file: how it starts
            Label {
                visible: !!pane.d.first_lines
                text: "First lines" + (pane.d.tokens !== undefined ? "  ·  about " + pane.d.tokens + " tokens in all" : "")
            }
            CodeBox { Layout.fillWidth: true; visible: !!pane.d.first_lines; text: pane.d.first_lines ?? "" }

            Rectangle {   // write once, use in both
                Layout.fillWidth: true
                visible: pane.item !== null && pane.item.kind === "skill"
                implicitHeight: 54; radius: 0
                color: Theme.alpha(Theme.done, 0.14)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14; anchors.rightMargin: 10
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: pane.d.shared === true ? "  One copy on disk, used by both agents."
                            : (pane.item && pane.item.link ? "Write once, use in both: link it instead of copying." : "Each agent has its own copy of this skill.")
                        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                        color: Theme.text
                    }
                    KitButton {
                        visible: pane.item !== null && !!pane.item.link
                        icon: ""; tint: Theme.done
                        text: pane.item && pane.item.link ? pane.item.link.label : ""
                        onPressed: Kit.link(pane.item.id)
                    }
                }
            }

            // What each agent makes of it
            Repeater {
                model: pane.item ? [{ name: "Claude Code", side: pane.item.claude }, { name: "Codex", side: pane.item.codex }] : []
                RowLayout {
                    id: agentLine
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 10
                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: 3
                        width: 10; height: 10; radius: 0
                        color: !agentLine.modelData.side.has ? Theme.alpha(Theme.text, 0.2) : (agentLine.modelData.side.on ? Theme.done : Theme.needs)
                    }
                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: {
                            const s = agentLine.modelData.side
                            const state = !s.has ? "not used" : (s.on ? "on" : "off")
                            const more = (!s.has || !s.can ? s.why : (s.note ?? ""))
                            return agentLine.modelData.name + ": " + state + (more ? ". " + more : "")
                        }
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: agentLine.modelData.side.has ? Theme.text : Theme.muted
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: pane.item !== null && !!pane.item.file
                text: pane.item && pane.item.file ? "Lives in " + pane.item.file : ""
                elide: Text.ElideMiddle
                font.family: Theme.monoFont; font.pixelSize: 11
                color: Theme.muted
            }
        }
    }

    component Label: Text {
        Layout.fillWidth: true
        Layout.topMargin: 4
        wrapMode: Text.Wrap
        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
        color: Theme.muted
    }
}
