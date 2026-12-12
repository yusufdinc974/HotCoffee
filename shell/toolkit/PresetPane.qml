import QtQuick
import QtQuick.Layouts
import qs.services

// The inside of one preset in plain words, before you apply it.
Rectangle {
    id: pane
    property var preset: null

    radius: 0
    color: Theme.paper
    border.width: 1; border.color: Theme.ink
    clip: true

    Column {
        anchors.centerIn: parent
        width: parent.width - 60
        spacing: 12
        visible: pane.preset === null
        KindTile { anchors.horizontalCenter: parent.horizontalCenter; glyph: ""; tint: Theme.muted; size: 64 }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "A preset sets a project up in one go"
            font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
            color: Theme.text
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: "Preview one to read what it brings. Apply shows every file it would change first, and Undo takes all of it back."
            font.family: Theme.uiFont; font.pixelSize: 13
            color: Theme.muted
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 22
        visible: pane.preset !== null
        contentHeight: col.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 10

            Text {
                Layout.fillWidth: true
                text: pane.preset ? pane.preset.name : ""
                font.family: Theme.uiFont; font.pixelSize: 19; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                text: pane.preset ? pane.preset.description : ""
                wrapMode: Text.Wrap
                font.family: Theme.uiFont; font.pixelSize: 13
                color: Theme.muted
            }

            Repeater {
                model: pane.preset ? pane.preset.mcp : []
                ColumnLayout {
                    id: server
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 6
                    Part { kind: "mcp"; title: server.modelData.name; note: "added to .mcp.json (Claude Code) and .codex/config.toml (Codex)" }
                    CodeBox { Layout.fillWidth: true; text: server.modelData.url ?? [server.modelData.command].concat(server.modelData.args ?? []).join(" ") }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                visible: pane.preset !== null && pane.preset.needs.length > 0
                implicitHeight: needText.implicitHeight + 22
                radius: 0
                color: Theme.alpha(Theme.needs, 0.16)
                Text {
                    id: needText
                    x: 14; y: 11; width: parent.width - 28
                    wrapMode: Text.Wrap
                    text: pane.preset ? "  Needs " + pane.preset.needs.map(n => n.label).join(", ")
                          + ", which is not installed here. You can still apply the preset: the server starts working once it is installed." : ""
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                    color: Theme.text
                }
            }
            Repeater {
                model: pane.preset ? pane.preset.skills : []
                ColumnLayout {
                    id: skill
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4
                    Part { kind: "skill"; title: skill.modelData.name; note: "one copy in .claude/skills, linked into .agents/skills" }
                    Text {
                        Layout.fillWidth: true
                        text: skill.modelData.description
                        wrapMode: Text.Wrap
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.text
                    }
                }
            }
            Part {
                visible: pane.preset !== null && pane.preset.instructions !== null
                kind: "doc"
                title: pane.preset && pane.preset.instructions ? pane.preset.instructions.title : ""
                note: pane.preset && pane.preset.instructions
                      ? "added to " + pane.preset.instructions.files.join(" and ") + "  ·  about " + pane.preset.instructions.tokens + " tokens" : ""
            }
            CodeBox {
                Layout.fillWidth: true
                visible: pane.preset !== null && pane.preset.instructions !== null
                maxLines: 40
                text: pane.preset && pane.preset.instructions ? pane.preset.instructions.text : ""
            }
            KitButton {
                Layout.alignment: Qt.AlignRight
                Layout.topMargin: 6
                text: Kit.project === "" ? "Pick a project to apply it" : "Apply to " + Kit.projectName + "…"
                primary: true
                enabled: Kit.project !== ""
                onPressed: Kit.applyPreset(pane.preset.id)
            }
        }
    }

    component Part: RowLayout {
        property string kind: "mcp"
        property string title: ""
        property string note: ""
        Layout.fillWidth: true
        Layout.topMargin: 6
        spacing: 10
        KindTile { kind: parent.kind; size: 32 }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Text {
                text: Kit.kind(kind).one + ": " + title
                font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                text: note
                elide: Text.ElideRight
                font.family: Theme.uiFont; font.pixelSize: 11
                color: Theme.muted
            }
        }
    }
}
