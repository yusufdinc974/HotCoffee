import QtQuick
import QtQuick.Layouts
import qs.services

// The Studio: every agent is a character on a big card. The face shows its
// mood, the picture shows what it is doing, the line shows how far it got.
Item {
    id: root
    signal picked(string key)
    readonly property int columns: Math.max(1, Math.min(Agents.count, Math.floor(width / 320), 5))
    readonly property int cardWidth: Math.min(380, (width - (columns - 1) * 22) / columns)

    Flickable {
        anchors.fill: parent
        contentHeight: grid.height
        clip: true
        Grid {
            id: grid
            x: Math.max(0, (root.width - width) / 2)
            y: Math.max(0, (root.height - height) / 2 - 30)
            columns: root.columns
            spacing: 22
            Repeater {
                model: Agents.sessions
                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var s: modelData
                    readonly property string link: Agents.linkOf(index)
                    readonly property color tint: Agents.colorOf(s.state)
                    width: root.cardWidth
                    height: Math.min(640, root.height)
                    radius: 26
                    color: Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, hover.hovered ? 0.98 : 0.92)
                    border.width: s.state === "needs" ? 2 : 1
                    border.color: s.state === "needs" ? Theme.needs : Theme.outline

                    // A stage light behind the robot, in its state colour
                    Rectangle {
                        x: 1; y: 1; width: parent.width - 2; height: 250
                        topLeftRadius: 25; topRightRadius: 25
                        gradient: Gradient {
                            GradientStop { position: 0; color: Theme.alpha(card.tint, Theme.dark ? 0.30 : 0.26) }
                            GradientStop { position: 1; color: Theme.alpha(card.tint, 0) }
                        }
                    }
                    Rectangle {   // the floor it stands on
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 212; width: 200; height: 24; radius: 12
                        color: Theme.alpha(card.tint, 0.16)
                    }
                    // Agents of one project stand inside one frame with the project's name
                    Rectangle {
                        z: -1
                        visible: card.link !== ""
                        readonly property bool openLeft: card.link === "middle" || card.link === "last"
                        readonly property bool openRight: card.link === "middle" || card.link === "first"
                        x: -11; y: -40; width: parent.width + 22; height: parent.height + 52
                        topLeftRadius: openLeft ? 0 : 30; bottomLeftRadius: topLeftRadius
                        topRightRadius: openRight ? 0 : 30; bottomRightRadius: topRightRadius
                        color: Theme.alpha(Theme.text, Theme.dark ? 0.08 : 0.10)
                        Text {
                            visible: card.link === "first"
                            x: 22; y: 13
                            text: (card.s.project || "project").toUpperCase() + "   ·   " + Agents.groupSize(card.s) + " AGENTS TOGETHER"
                            font.family: Theme.uiFont; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.2
                            color: Theme.muted
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 0

                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 212
                            Robot {
                                anchors.centerIn: parent; state_: card.s.state; tint: Agents.identity(card.s)
                                scale: (Agents.isMinor(card.s) ? 0.78 : 1) * (hover.hovered ? 1.06 : 1)
                                transformOrigin: Item.Bottom
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                            }
                        }
                        Text {
                            Layout.fillWidth: true; Layout.topMargin: 12
                            horizontalAlignment: Text.AlignHCenter
                            text: Agents.nameOf(card.s)
                            font.family: Theme.uiFont; font.pixelSize: 19; font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            Layout.fillWidth: true; Layout.topMargin: 2
                            horizontalAlignment: Text.AlignHCenter
                            text: (card.s.project || "no project") + (card.s.branch ? " · " + card.s.branch : "")
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.muted
                        }

                        // What it is doing right now
                        Rectangle {
                            Layout.fillWidth: true; Layout.topMargin: 18
                            implicitHeight: nowBox.implicitHeight + 32
                            radius: 18
                            color: Qt.rgba(card.tint.r, card.tint.g, card.tint.b, 0.14)
                            ColumnLayout {
                                id: nowBox
                                x: 16; y: 16; width: parent.width - 32
                                spacing: 10
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: Agents.nowOf(card.s).icon
                                    font.family: Theme.iconFont; font.pixelSize: 38
                                    color: card.tint
                                }
                                NowText { session: card.s; centered: true; Layout.fillWidth: true }
                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    visible: card.s.state === "needs" && card.s.window !== ""
                                    PillButton {
                                        text: "Answer in terminal"; primary: true; tint: Theme.needs
                                        onPressed: Agents.focusWindow(card.s.key)
                                    }
                                }
                            }
                        }

                        // Its helpers: mini robots
                        Row {
                            Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 12
                            visible: Agents.helpersOf(card.s).length > 0
                            spacing: 8
                            Repeater {
                                model: Agents.helpersOf(card.s).slice(-3)
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    height: 40; width: who.implicitWidth + 58; radius: 20
                                    color: Theme.alpha(Theme.text, 0.07)
                                    Item {
                                        x: 6; y: 2; width: 34; height: 36
                                        Robot { state_: modelData.state; tint: Agents.helperColor(card.s, index); scale: 0.18; transformOrigin: Item.TopLeft }
                                    }
                                    Text {
                                        id: who
                                        x: 44; anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.type
                                        font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
                                        color: Theme.text
                                    }
                                }
                            }
                        }

                        Track { session: card.s; Layout.fillWidth: true; Layout.topMargin: 18 }

                        Item { Layout.fillHeight: true }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            textFormat: Text.StyledText
                            text: "<b><font color='" + card.tint + "'>" + Agents.stateText(card.s.state) + "</font></b>  ·  "
                                + Agents.elapsed(card.s.since) + "  ·  " + card.s.tools + (card.s.tools === 1 ? " step" : " steps")
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.muted
                        }
                    }

                    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.picked(card.s.key) }
                }
            }
        }
    }
}
