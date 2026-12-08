import QtQuick
import qs.services

// The progress line: from your request, through a few big steps, to done.
// The current station is larger and carries its name.
Item {
    id: root
    required property var session
    property int bubble: 30
    property int maxShown: 5
    property bool showLabel: true

    readonly property color tint: Agents.colorOf(session.state)
    readonly property var all: Agents.steps(session)
    readonly property bool finished: session.state === "done"
    // Keep the line short: the request, then only the latest steps
    readonly property var shown: {
        let list = all
        if (list.length > maxShown)
            list = [list[0], { cat: "more", icon: Agents.icons.more, title: "", current: false }].concat(list.slice(-(maxShown - 2)))
        if (!finished)
            list = list.concat([{ cat: "goal", icon: Agents.icons.done, title: "Done", current: false, goal: true }])
        return list
    }
    readonly property int big: Math.round(bubble * 1.35)
    readonly property real span: width - big
    function xOf(i) { return shown.length < 2 ? 0 : big / 2 + span * i / (shown.length - 1) }
    readonly property int currentIndex: finished ? shown.length - 1 : Math.max(0, shown.length - 2)

    opacity: all.length > 0 ? 1 : 0
    implicitHeight: big + (showLabel ? 24 : 0)
    implicitWidth: 300

    Rectangle {   // the rail
        x: root.big / 2; y: root.big / 2 - 2
        width: root.span; height: 4; radius: 2
        color: Theme.faint
    }
    Rectangle {   // how far it got
        x: root.big / 2; y: root.big / 2 - 2
        width: root.xOf(root.currentIndex) - root.big / 2; height: 4; radius: 2
        color: root.tint
        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
    }

    Repeater {
        model: root.shown
        Rectangle {
            id: station
            required property var modelData
            required property int index
            readonly property bool current: index === root.currentIndex
            readonly property bool goal: modelData.goal ?? false
            readonly property int size: current ? root.big : root.bubble
            x: root.xOf(index) - size / 2
            y: (root.big - size) / 2
            width: size; height: size; radius: size / 2
            color: goal ? Theme.surface : root.tint
            border.width: goal ? 2 : 0
            border.color: Theme.outline

            Rectangle {   // soft halo around the current station
                visible: station.current
                anchors.centerIn: parent
                width: parent.width + 12; height: width; radius: width / 2
                color: "transparent"
                border.width: 4
                border.color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0.25)
            }
            Text {
                anchors.centerIn: parent
                text: station.modelData.icon
                font.family: Theme.iconFont
                font.pixelSize: station.size * 0.42
                color: station.goal ? Theme.muted : Theme.bg
            }
        }
    }

    Text {
        id: label
        visible: root.showLabel && root.shown.length > 0
        readonly property real centre: root.xOf(root.currentIndex)
        x: Math.max(0, Math.min(root.width - width, centre - width / 2))
        y: root.big + 6
        width: Math.min(implicitWidth, root.width)
        text: root.shown[root.currentIndex]?.title ?? ""
        elide: Text.ElideRight
        font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
        color: Theme.text
    }
}
