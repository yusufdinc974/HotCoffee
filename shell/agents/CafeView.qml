import QtQuick
import QtQuick.Layouts
import qs.services

// The Coffee Bar: every agent is a cup on a wooden counter under its own
// lamp, with a speech bubble saying what it is doing and its progress line
// on the counter front. Agents of one project share a tray.
Item {
    id: root
    signal picked(string key)
    readonly property int seat: Math.max(270, Math.min(380, (width - 60) / Math.max(1, Agents.count)))
    readonly property int counterHeight: 250
    readonly property int ledge: 30                      // the counter's top surface
    readonly property color wood: Theme.mix(Theme.surface, Theme.accent, Theme.dark ? 0.16 : 0.22)
    readonly property real spare: (width - Agents.count * seat) / 2

    // Lamps hang behind everything else
    Row {
        x: row.x
        Repeater {
            model: Agents.sessions
            Item {
                required property var modelData
                width: root.seat; height: 10
                Pendant {
                    anchors.horizontalCenter: parent.horizontalCenter
                    tint: Agents.colorOf(parent.modelData.state)
                    drop: Math.max(20, root.height - root.counterHeight - 470)
                    reach: 470
                }
            }
        }
    }

    // The counter
    Item {
        id: counter
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: root.counterHeight
        Rectangle {   // front
            anchors.fill: parent
            anchors.topMargin: root.ledge - 12
            radius: 24
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.alpha(root.wood, 0.97) }
                GradientStop { position: 1; color: Theme.alpha(Theme.mix(root.wood, Theme.bg, 0.45), 0.97) }
            }
            border.width: 1; border.color: Theme.outline
            Row {   // plank seams
                anchors.fill: parent; anchors.topMargin: 14; anchors.bottomMargin: 2
                Repeater {
                    model: Math.ceil(counter.width / 190)
                    Item {
                        width: 190; height: parent.height
                        Rectangle { width: 1; height: parent.height; color: Theme.alpha(Theme.text, 0.05) }
                    }
                }
            }
        }
        Rectangle {   // top surface
            x: -6; width: parent.width + 12; height: root.ledge; radius: 12
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.mix(root.wood, Theme.text, 0.22) }
                GradientStop { position: 1; color: Theme.mix(root.wood, Theme.text, 0.08) }
            }
            Rectangle { x: 12; y: 3; width: parent.width - 24; height: 2; radius: 1; color: Qt.rgba(1, 1, 1, 0.18) }
        }
    }

    // Something green at the end of the counter, when there is room
    Plant {
        visible: root.spare > 150
        x: Math.max(24, root.spare - 150)
        y: root.height - root.counterHeight - 148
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
                    required property int index
                    readonly property var s: modelData
                    readonly property string link: Agents.linkOf(index)
                    readonly property color tint: Agents.colorOf(s.state)
                    width: root.seat; height: row.height

                    readonly property bool openLeft: link === "middle" || link === "last"
                    readonly property bool openRight: link === "middle" || link === "first"
                    readonly property var helpers: Agents.helpersOf(s)
                    readonly property bool minor: Agents.isMinor(s)

                    // Agents of one project share a tray on the counter...
                    Rectangle {
                        visible: place.link !== ""
                        x: place.openLeft ? 0 : 22
                        width: parent.width - x - (place.openRight ? 0 : 22)
                        y: parent.height - root.counterHeight + 3
                        height: 22
                        topLeftRadius: place.openLeft ? 0 : 11; bottomLeftRadius: topLeftRadius
                        topRightRadius: place.openRight ? 0 : 11; bottomRightRadius: topRightRadius
                        color: Theme.mix(root.wood, Theme.text, 0.38)
                    }
                    // ...and a framed section of the counter front, with the project's name
                    Rectangle {
                        visible: place.link !== ""
                        x: place.openLeft ? 0 : 12
                        width: parent.width - x - (place.openRight ? 0 : 12)
                        y: parent.height - root.counterHeight + root.ledge + 8
                        height: root.counterHeight - root.ledge - 20
                        topLeftRadius: place.openLeft ? 0 : 18; bottomLeftRadius: topLeftRadius
                        topRightRadius: place.openRight ? 0 : 18; bottomRightRadius: topRightRadius
                        color: Theme.alpha(Theme.text, Theme.dark ? 0.07 : 0.06)
                        Text {
                            visible: place.link === "first"
                            x: 16; y: parent.height - 26
                            text: (place.s.project || "project").toUpperCase() + "   ·   " + Agents.groupSize(place.s) + " AGENTS TOGETHER"
                            font.family: Theme.uiFont; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2
                            color: Theme.muted
                        }
                    }

                    // Speech bubble
                    Rectangle {
                        id: bubble
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: cupBox.top
                        anchors.bottomMargin: place.minor ? 2 : 58
                        width: parent.width - 36
                        height: said.implicitHeight + 30
                        radius: 22
                        color: Theme.alpha(Theme.surface, 0.96)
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
                        RowLayout {
                            id: said
                            x: 16; y: 15; width: parent.width - 32
                            spacing: 12
                            Rectangle {
                                Layout.alignment: Qt.AlignTop
                                width: 40; height: 40; radius: 14
                                color: Theme.alpha(place.tint, 0.18)
                                Text {
                                    anchors.centerIn: parent
                                    text: Agents.nowOf(place.s).icon
                                    font.family: Theme.iconFont; font.pixelSize: 18
                                    color: place.tint
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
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
                    }

                    // The cup, on the counter. A thread of a main agent is a smaller cup.
                    Item {
                        id: cupBox
                        readonly property real size: place.minor ? 0.86 : 1.14
                        x: (parent.width - width) / 2 - (place.helpers.length > 0 ? 44 : 0)
                        y: parent.height - root.counterHeight - 200 + 20
                        width: 200; height: 200
                        Cup { state_: place.s.state; tint: Agents.identity(place.s)
                              scale: cupBox.size * (hover.hovered ? 1.05 : 1); transformOrigin: Item.Bottom
                              Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } } }
                    }
                    // Its helpers: little cups standing next to it
                    Row {
                        x: cupBox.x + 200 + 2
                        y: parent.height - root.counterHeight - 62 + 20
                        spacing: -6
                        Repeater {
                            model: place.helpers.slice(-3)
                            Item {
                                required property var modelData
                                required property int index
                                width: 62; height: 62
                                Cup {
                                    state_: modelData.state; tint: Agents.helperColor(place.s, index)
                                    scale: 0.31; transformOrigin: Item.TopLeft
                                }
                            }
                        }
                    }
                    Rectangle {   // how many helpers
                        visible: place.helpers.length > 0
                        x: cupBox.x + 200 + 4
                        y: parent.height - root.counterHeight - 62 - 8
                        width: tag.implicitWidth + 16; height: 20; radius: 10
                        color: Theme.alpha(Theme.surface, 0.9)
                        border.width: 1; border.color: Theme.outline
                        Text {
                            id: tag
                            anchors.centerIn: parent
                            text: place.helpers.length + (place.helpers.length === 1 ? " helper" : " helpers")
                            font.family: Theme.uiFont; font.pixelSize: 10; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                    }

                    // Name plate and progress, on the counter front
                    ColumnLayout {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - root.counterHeight + root.ledge + 22
                        width: parent.width - 48
                        spacing: 4
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            implicitWidth: Math.min(parent.width, plate.implicitWidth + 30)
                            implicitHeight: 58; radius: 16
                            color: Theme.alpha(Theme.bg, Theme.dark ? 0.35 : 0.5)
                            border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
                            ColumnLayout {
                                id: plate
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, place.width - 78)
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    textFormat: Text.StyledText
                                    text: "<font color='" + Agents.identity(place.s) + "'>●</font>  " + Agents.nameOf(place.s) + " · " + (place.s.project || "no project")
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: Agents.stateText(place.s.state) + " · " + Agents.elapsed(place.s.since)
                                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                    color: place.tint
                                }
                            }
                        }
                        Track { session: place.s; Layout.fillWidth: true; Layout.topMargin: 14; bubble: 26 }
                    }

                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.picked(place.s.key) }
                }
            }
        }
    }
}
