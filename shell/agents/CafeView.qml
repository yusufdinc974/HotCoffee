import QtQuick
import QtQuick.Layouts
import qs.services

// The Coffee Bar: every agent is a cup on the counter, with a speech bubble
// saying what it is doing and its progress line on the counter front.
Item {
    id: root
    signal picked(string key)
    readonly property int seat: Math.max(260, Math.min(380, (width - 40) / Math.max(1, Agents.count)))

    // The counter
    Rectangle {
        id: counter
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 200
        radius: 22
        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.92)
        border.width: 1; border.color: Theme.outline
        Rectangle {   // the counter's top edge
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
            height: 6; radius: 3
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: row.width
        clip: true
        Row {
            id: row
            x: Math.max(0, (root.width - width) / 2)
            height: root.height
            Repeater {
                model: Agents.sessions
                Item {
                    id: place
                    required property var modelData
                    readonly property var s: modelData
                    width: root.seat; height: row.height

                    // Speech bubble
                    Rectangle {
                        id: bubble
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: cupBox.top
                        anchors.bottomMargin: 66
                        width: parent.width - 36
                        height: said.implicitHeight + 28
                        radius: 20
                        color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.95)
                        border.width: place.s.state === "needs" ? 2 : 1
                        border.color: place.s.state === "needs" ? Theme.needs : Theme.outline
                        Rectangle {   // the bubble's tail
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - 9
                            width: 16; height: 16; rotation: 45
                            color: Theme.surface
                            border.width: bubble.border.width; border.color: bubble.border.color
                        }
                        Rectangle {   // hides the tail's upper half
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - 14
                            width: 30; height: 12
                            color: Theme.surface
                        }
                        ColumnLayout {
                            id: said
                            x: 16; y: 14; width: parent.width - 32
                            spacing: 10
                            NowText { session: place.s; Layout.fillWidth: true }
                            RowLayout {
                                visible: place.s.state === "needs"
                                spacing: 8
                                PillButton {
                                    text: "Answer in terminal"; primary: true; tint: Theme.needs
                                    visible: place.s.window !== ""
                                    onPressed: Agents.focusWindow(place.s.key)
                                }
                                PillButton { text: "Details"; onPressed: root.picked(place.s.key) }
                            }
                        }
                    }

                    // The cup, sitting on the counter edge
                    Item {
                        id: cupBox
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - counter.height - 150
                        width: 170; height: 170
                        Cup { state_: place.s.state; scale: 1.25; transformOrigin: Item.Bottom }
                    }

                    // Name plate and progress, on the counter front
                    ColumnLayout {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - counter.height + 44
                        width: parent.width - 48
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: Agents.label(place.s.agent) + " · " + (place.s.project || "no project")
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: Agents.stateText(place.s.state) + " · " + Agents.elapsed(place.s.since)
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                            color: Agents.colorOf(place.s.state)
                        }
                        Track { session: place.s; Layout.fillWidth: true; Layout.topMargin: 10; bubble: 26 }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.picked(place.s.key) }
                }
            }
        }
    }
}
