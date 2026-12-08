import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services

// One agent's story instead of a log: what you asked, a few big steps in
// plain words, and what is happening now.
Rectangle {
    id: root
    required property var session
    signal closed()
    property bool everything: false   // "show every step"

    readonly property color tint: Agents.colorOf(session.state)
    readonly property var steps: Agents.steps(session).filter(s => s.cat !== "ask")
    radius: 30
    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.98)
    border.width: 1; border.color: Theme.outline
    TapHandler {}

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 34
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Text {
                text: (root.session.origin === "thread" ? "Thread · " + (root.session.parent_name || root.session.project || "project") : Agents.titleOf(root.session))
                font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
                color: Theme.text
            }
            Rectangle {
                implicitHeight: 24; implicitWidth: badge.implicitWidth + 22; radius: 12
                color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.2)
                Text {
                    id: badge
                    anchors.centerIn: parent
                    text: Agents.stateText(root.session.state) + " · " + Agents.elapsed(root.session.since)
                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                    color: root.tint
                }
            }
            Item { Layout.fillWidth: true }
            PillButton {
                text: "Open terminal"
                visible: root.session.window !== ""
                onPressed: { Agents.focusWindow(root.session.key); root.closed() }
            }
            PillButton { text: "Back"; onPressed: root.closed() }
        }

        Text {
            Layout.fillWidth: true
            text: root.session.cwd.replace(Quickshell.env("HOME"), "~")
                + (root.session.branch ? "   ·   " + root.session.branch : "")
                + (root.session.model ? "   ·   " + root.session.model : "")
            elide: Text.ElideMiddle
            font.family: Theme.monoFont; font.pixelSize: 12
            color: Theme.muted
        }

        // You asked
        Rectangle {
            Layout.fillWidth: true
            visible: root.session.prompt !== ""
            implicitHeight: asked.implicitHeight + 30
            radius: 18
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
            ColumnLayout {
                id: asked
                x: 20; y: 14; width: parent.width - 40
                spacing: 3
                Text { text: "You asked"; font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted }
                Text {
                    Layout.fillWidth: true
                    text: root.session.prompt
                    wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                    font.family: Theme.uiFont; font.pixelSize: 16
                    color: Theme.text
                }
            }
        }

        // Helpers it started
        Flow {
            Layout.fillWidth: true
            visible: (root.session.helpers ?? []).length > 0
            spacing: 10
            Repeater {
                model: (root.session.helpers ?? [])
                Rectangle {
                    required property var modelData
                    required property int index
                    readonly property color mood: Agents.colorOf(modelData.state)
                    width: Math.min(330, line.implicitWidth + 74); height: 54; radius: 18
                    color: Theme.alpha(Theme.text, 0.06)
                    Item {
                        x: 8; y: 6; width: 40; height: 44
                        Robot { state_: modelData.state; tint: Agents.childColor(Agents.identity(root.session), index); scale: 0.21; transformOrigin: Item.TopLeft }
                    }
                    Column {
                        id: line
                        x: 56; anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 260)
                        Text {
                            text: "Helper · " + modelData.type + (modelData.task ? " · " + modelData.task : "")
                            width: Math.min(implicitWidth, 260); elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.text
                        }
                        Text {
                            text: modelData.state === "done" ? "done · " + modelData.steps + " steps" : (modelData.tool ? modelData.tool + "  " + modelData.detail : "starting")
                            width: Math.min(implicitWidth, 260); elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 12; color: parent.parent.mood
                        }
                    }
                }
            }
        }

        // The story
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: !root.everything
            clip: true
            spacing: 12
            model: root.steps
            delegate: Rectangle {
                id: step
                required property var modelData
                readonly property bool hot: modelData.current
                width: ListView.view.width
                height: 76
                radius: 20
                color: hot ? Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.12) : "transparent"
                border.width: hot && root.session.state === "needs" ? 2 : 0
                border.color: root.tint
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8; anchors.rightMargin: 16
                    spacing: 18
                    Rectangle {
                        width: 58; height: 58; radius: 18
                        color: step.hot ? root.tint : Theme.faint
                        Text {
                            anchors.centerIn: parent
                            text: step.modelData.icon
                            font.family: Theme.iconFont; font.pixelSize: 24
                            color: step.hot ? Theme.bg : Theme.text
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: (step.hot && root.session.state !== "done" ? "Now: " : "") + step.modelData.title
                            font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: step.modelData.sub
                            elide: Text.ElideRight
                            font.family: ["run", "test", "needs"].includes(step.modelData.cat) ? Theme.monoFont : Theme.uiFont
                            font.pixelSize: 13
                            color: Theme.muted
                        }
                    }
                    PillButton {
                        visible: step.hot && root.session.state === "needs" && root.session.window !== ""
                        text: "Answer in terminal"; primary: true; tint: Theme.needs
                        onPressed: { Agents.focusWindow(root.session.key); root.closed() }
                    }
                }
            }
        }

        // Every single step, for when you want the raw record
        ListView {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: root.everything
            clip: true
            spacing: 5
            model: root.session.events.slice().reverse()
            delegate: RowLayout {
                required property var modelData
                width: ListView.view.width
                spacing: 10
                Text { text: Agents.clock(modelData.t); font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.muted }
                Text {
                    Layout.fillWidth: true
                    text: modelData.kind === "prompt" ? "You: " + modelData.text : modelData.text
                    elide: Text.ElideRight
                    font.family: Theme.monoFont; font.pixelSize: 12
                    color: Theme.text
                }
            }
        }

        Text {
            text: root.everything ? "‹ Back to the story" : "Show every step ›"
            font.family: Theme.uiFont; font.pixelSize: 13
            color: more.hovered ? Theme.text : Theme.muted
            HoverHandler { id: more; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.everything = !root.everything }
        }
    }
}
