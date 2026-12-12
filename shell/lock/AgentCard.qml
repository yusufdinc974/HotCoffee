import QtQuick
import qs.services
import qs.retro
import qs.agents

// One agent on the lock screen's board. Only what is safe to show to the
// room: its kind, its state, how long, what KIND of step it is on, and a
// strip of its recent steps as coloured squares. Never a prompt, a file
// name, a command or an answer.
Box {
    id: card
    required property var s
    required property string name
    property int tone: 0

    readonly property string state_: Agents.quiet(s) ? "quiet" : s.state
    readonly property string kind: s.state === "working" ? Agents.category(s.tool, s.detail) : ""
    readonly property var verbs: ({
        look: "reading", edit: "writing", run: "running a command", test: "running tests",
        helper: "working with helpers", other: "thinking", skip: "tidying up its notes"
    })
    readonly property string doing: state_ === "quiet" ? "quiet for " + Agents.elapsed(s.updated)
        : s.state === "needs" ? "waiting for you"
        : s.state === "working" ? (verbs[kind] ?? "thinking")
        : s.state === "done" ? "finished"
        : s.state === "error" || s.state === "lost" ? "stopped"
        : "resting"
    readonly property string icon: s.state === "needs" ? Agents.icons.needs
        : s.state === "done" ? Agents.icons.done
        : s.state === "working" ? (Agents.icons[kind] ?? Agents.icons.other)
        : s.state === "error" || s.state === "lost" ? Agents.icons.error : Agents.icons.idle
    readonly property int helpersBusy: (s.helpers ?? []).filter(h => h.state === "working").length
    // The last steps, oldest first, as kinds only
    readonly property var track: (s.events ?? []).filter(e => e.kind === "tool").slice(-28).map(e => Agents.category(e.tool, e.detail))

    fill: s.state === "needs" ? Theme.mix(Theme.paper, Theme.needs, 0.22) : Theme.paper
    implicitHeight: 168

    // Name plate
    Rectangle {
        id: plate
        x: card.outline; y: card.outline
        width: card.width - card.outline * 2; height: 30
        color: Theme.fill(card.tone)
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
        Lamp { id: lamp; x: 10; anchors.verticalCenter: parent.verticalCenter; state_: card.s.state; size: 11 }
        Text {
            anchors { left: lamp.right; leftMargin: 9; right: stateWord.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
            text: card.name
            elide: Text.ElideRight
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
            color: Theme.ink
        }
        Text {
            id: stateWord
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            text: Agents.stateText(card.s.state)
            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
            color: Theme.ink
        }
    }

    // How long, big; what kind of step, in words
    Text {
        id: time
        x: 16; y: plate.y + plate.height + 12
        text: Agents.elapsed(card.s.since)
        font.family: Theme.uiFont; font.pixelSize: 34; font.weight: Font.Light
        color: Theme.text
    }
    Text {
        anchors { left: time.right; leftMargin: 8; baseline: time.baseline }
        text: card.s.state === "working" ? "at it" : card.s.state === "needs" ? "waiting" : "ago"
        font.family: Theme.uiFont; font.pixelSize: 12
        color: Theme.muted
    }
    Row {
        id: doingRow
        x: 16; y: time.y + time.height + 4
        spacing: 8
        Text {
            text: card.icon
            font.family: Theme.iconFont; font.pixelSize: 14
            color: card.s.state === "needs" ? Theme.needs : Theme.text
        }
        Text {
            text: card.doing + (card.helpersBusy > 0 && card.kind !== "helper"
                                ? " · " + card.helpersBusy + (card.helpersBusy === 1 ? " helper" : " helpers") : "")
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
            color: card.s.state === "needs" ? Theme.needs : Theme.text
        }
    }

    // Recent steps: one square each, coloured by kind; the newest one breathes
    Row {
        id: strip
        x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
        spacing: 3
        Repeater {
            model: card.track
            Rectangle {
                required property var modelData
                required property int index
                width: 8; height: 14
                color: AgentKinds.color(modelData)
                border.width: Theme.line; border.color: Theme.ink
                SequentialAnimation on opacity {
                    running: index === card.track.length - 1 && card.s.state === "working"
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.35; duration: 700 }
                    NumberAnimation { to: 1; duration: 700 }
                }
            }
        }
    }
    Text {
        anchors { right: parent.right; rightMargin: 14; verticalCenter: strip.verticalCenter }
        text: (card.s.tools ?? 0) + ((card.s.tools ?? 0) === 1 ? " step" : " steps")
        font.family: Theme.uiFont; font.pixelSize: 12
        color: Theme.muted
    }
}
