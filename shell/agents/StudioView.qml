import QtQuick
import QtQuick.Layouts
import qs.services

// The Studio: every main agent is a robot on a big card. Its threads and
// helpers are mini robots on that card, or, unfolded, smaller cards of
// their own right after it. A wider gap separates projects.
Item {
    id: root
    signal picked(string key)
    readonly property var seats: Agents.seats
    readonly property int gap: 22                        // between cards
    readonly property int projectGap: 40                 // extra room between projects
    readonly property real small: 0.72
    readonly property real units: seats.reduce((n, p) => n + (p.main ? 1 : small), 0)
    readonly property int extra: seats.filter(p => p.gap).length * projectGap + Math.max(0, seats.length - 1) * gap
    readonly property int cardWidth: Math.max(190, Math.min(380, (width - extra) / Math.max(1, units)))
    readonly property int cardHeight: Math.min(640, height)

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: row.width
        clip: true
        Row {
            id: row
            x: Math.max(0, (root.width - width) / 2)
            y: Math.max(0, (root.height - root.cardHeight) / 2 - 30)
            height: root.cardHeight
            spacing: root.gap
            Repeater {
                model: root.seats
                Item {
                    id: slot
                    required property var modelData
                    readonly property var s: modelData.s
                    readonly property bool main: modelData.main
                    readonly property var node: modelData.node
                    readonly property var kids: main ? node.kids : []
                    readonly property bool folded: kids.length > 0 && !modelData.open
                    readonly property int pad: modelData.gap ? root.projectGap : 0
                    width: (main ? root.cardWidth : Math.round(root.cardWidth * root.small)) + pad
                    height: row.height

                    // The link from a main to its unfolded little ones
                    Rectangle {
                        visible: !slot.main
                        x: -root.gap - 1; y: card.y + 150; width: root.gap + 2; height: 8
                        color: Theme.alpha(Agents.identity(slot.node.s), 0.7)
                    }

                    Rectangle {
                        id: card
                        readonly property color tint: Agents.colorOf(slot.s.state)
                        x: slot.pad
                        width: parent.width - slot.pad
                        height: slot.main ? parent.height : Math.round(parent.height * 0.8)
                        y: (parent.height - height) / 2
                        radius: slot.main ? 26 : 22
                        color: Theme.alpha(Theme.surface, hover.hovered ? 0.98 : 0.92)
                        border.width: slot.s.state === "needs" ? 2 : 1
                        border.color: slot.s.state === "needs" ? Theme.needs : Theme.outline

                        // A stage light behind the robot, in its state colour
                        Rectangle {
                            x: 1; y: 1; width: parent.width - 2; height: slot.main ? 250 : 180
                            topLeftRadius: card.radius - 1; topRightRadius: card.radius - 1
                            gradient: Gradient {
                                GradientStop { position: 0; color: Theme.alpha(card.tint, Theme.dark ? 0.30 : 0.26) }
                                GradientStop { position: 1; color: Theme.alpha(card.tint, 0) }
                            }
                        }
                        Rectangle {   // the floor it stands on
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: slot.main ? 212 : 150; width: slot.main ? 200 : 140; height: slot.main ? 24 : 18; radius: height / 2
                            color: Theme.alpha(card.tint, 0.16)
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: slot.main ? 20 : 14
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: slot.main ? 212 : 150
                                Robot {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom; anchors.bottomMargin: 6
                                    state_: slot.s.state; tint: Agents.identity(slot.s)
                                    scale: (slot.main ? 1 : 0.68) * (hover.hovered ? 1.06 : 1)
                                    transformOrigin: Item.Bottom
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                                }
                            }
                            Text {
                                Layout.fillWidth: true; Layout.topMargin: 12
                                horizontalAlignment: Text.AlignHCenter
                                text: Agents.nameOf(slot.s)
                                elide: Text.ElideRight
                                font.family: Theme.uiFont; font.pixelSize: slot.main ? 19 : 15; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Text {
                                Layout.fillWidth: true; Layout.topMargin: 2
                                horizontalAlignment: Text.AlignHCenter
                                visible: slot.main
                                text: slot.s.virtual ? (slot.s.project || "project") + " · runs in the cloud"
                                                     : (slot.s.project || "no project") + (slot.s.branch ? " · " + slot.s.branch : "")
                                elide: Text.ElideRight
                                font.family: Theme.uiFont; font.pixelSize: 13
                                color: Theme.muted
                            }

                            // What it is doing right now
                            Rectangle {
                                Layout.fillWidth: true; Layout.topMargin: slot.main ? 18 : 12
                                implicitHeight: nowBox.implicitHeight + (slot.main ? 32 : 22)
                                radius: 18
                                color: Theme.alpha(card.tint, 0.14)
                                ColumnLayout {
                                    id: nowBox
                                    x: slot.main ? 16 : 10; y: slot.main ? 16 : 11; width: parent.width - 2 * x
                                    spacing: slot.main ? 10 : 6
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: Agents.nowOf(slot.s).icon
                                        font.family: Theme.iconFont; font.pixelSize: slot.main ? 38 : 24
                                        color: card.tint
                                    }
                                    NowText { session: slot.s; centered: true; small: !slot.main; Layout.fillWidth: true }
                                    AnswerButtons {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: slot.s.state === "needs" && !slot.s.virtual
                                        session: slot.s; compact: true
                                    }
                                }
                            }

                            // Folded: its little ones are mini robots on the card
                            Row {
                                Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 14
                                visible: slot.folded
                                spacing: 2
                                Repeater {
                                    model: slot.folded ? slot.kids.slice(0, 5) : []
                                    Item {
                                        required property var modelData
                                        width: 40; height: 42
                                        Robot { state_: modelData.state; tint: Agents.identity(modelData); scale: 0.21; transformOrigin: Item.TopLeft }
                                    }
                                }
                            }
                            FoldTag {
                                Layout.alignment: Qt.AlignHCenter; Layout.topMargin: slot.folded ? 4 : 14
                                visible: slot.kids.length > 0
                                node: slot.node
                            }

                            Track {
                                visible: !slot.s.virtual && !slot.s.helper
                                session: slot.s; Layout.fillWidth: true; Layout.topMargin: 18
                                bubble: slot.main ? 30 : 22; maxShown: slot.main ? 5 : 4; showLabel: slot.main
                            }

                            Item { Layout.fillHeight: true }

                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                textFormat: Text.StyledText
                                visible: !slot.s.virtual
                                text: "<b><font color='" + card.tint + "'>" + (Agents.quiet(slot.s) ? "quiet" : Agents.stateText(slot.s.state)) + "</font></b>  ·  "
                                    + Agents.elapsed(Agents.quiet(slot.s) ? slot.s.updated : slot.s.since)
                                    + (slot.main ? "  ·  " + slot.s.tools + (slot.s.tools === 1 ? " step" : " steps") : "")
                                font.family: Theme.uiFont; font.pixelSize: slot.main ? 13 : 12
                                color: Theme.muted
                            }
                        }

                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: slot.s.virtual ? Agents.toggle(slot.s.key) : root.picked(slot.s.helper ? slot.s.parentKey : slot.s.key)
                        }
                    }
                }
            }
        }
    }

    // More agents than fit: scroll sideways with the wheel, and say so
    WheelHandler {
        enabled: flick.contentWidth > flick.width
        onWheel: event => flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX - (event.angleDelta.y || event.angleDelta.x)))
    }
    Repeater {
        model: [-1, 1]
        Rectangle {
            required property int modelData
            readonly property bool more: modelData < 0 ? flick.contentX > 4 : flick.contentX < flick.contentWidth - flick.width - 4
            visible: more
            x: modelData < 0 ? 6 : root.width - width - 6
            y: 6
            width: tip.implicitWidth + 22; height: 28; radius: 14
            color: Theme.alpha(Theme.surface, 0.95)
            border.width: 1; border.color: Theme.outline
            Text {
                id: tip
                anchors.centerIn: parent
                text: modelData < 0 ? "‹  more" : "more  ›"
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                color: Theme.text
            }
            TapHandler { onTapped: flick.contentX = Math.max(0, Math.min(flick.contentWidth - flick.width, flick.contentX + modelData * flick.width * 0.8)) }
        }
    }
}
