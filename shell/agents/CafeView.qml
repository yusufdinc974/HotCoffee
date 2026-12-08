import QtQuick
import QtQuick.Layouts
import qs.services

// The Coffee Bar: every main agent is a cup on a wooden counter under its
// own lamp, with a speech bubble and its progress line on the counter front.
// Its threads and helpers are tiny cups stuck to it, or, unfolded, smaller
// cups of their own on the same tray. A wider gap separates projects.
Item {
    id: root
    signal picked(string key)
    readonly property var seats: Agents.seats
    readonly property int gap: 44                        // extra room between projects
    readonly property real small: 0.7                    // a little one's place, compared to a main's
    readonly property real units: seats.reduce((n, p) => n + (p.main ? 1 : small), 0)
    readonly property int gaps: seats.filter(p => p.gap).length * gap
    readonly property int seat: Math.max(210, Math.min(380, (width - 40 - gaps) / Math.max(1, units)))
    readonly property int counterHeight: 232
    readonly property int ledge: 30                      // the counter's top surface
    readonly property color wood: Theme.mix(Theme.surface, Theme.accent, Theme.dark ? 0.16 : 0.22)
    readonly property real spare: (width - row.width) / 2
    function widthOf(p) { return (p.main ? seat : Math.round(seat * small)) + (p.gap ? gap : 0) }

    // Lamps hang behind everything else, one per main agent
    Row {
        x: row.x - flick.contentX
        Repeater {
            model: root.seats
            Item {
                required property var modelData
                width: root.widthOf(modelData); height: 10
                Pendant {
                    visible: parent.modelData.main
                    x: (parent.modelData.gap ? root.gap : 0) + (root.seat - width) / 2
                    tint: Agents.colorOf(parent.modelData.s.state)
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
        id: flick
        anchors.fill: parent
        contentWidth: row.width
        clip: true
        Row {
            id: row
            x: Math.max(0, (root.width - width) / 2)
            height: root.height
            Repeater {
                model: root.seats
                Item {
                    id: place
                    required property var modelData
                    readonly property var s: modelData.s
                    readonly property bool main: modelData.main
                    readonly property var node: modelData.node
                    readonly property string link: modelData.link
                    readonly property bool openLeft: link === "middle" || link === "last"
                    readonly property bool openRight: link === "middle" || link === "first"
                    readonly property var kids: main ? node.kids : []
                    readonly property bool folded: kids.length > 0 && !modelData.open
                    readonly property color tint: Agents.colorOf(s.state)
                    readonly property int pad: modelData.gap ? root.gap : 0
                    readonly property int w: width - pad
                    width: root.widthOf(modelData); height: row.height

                    Item {
                        x: place.pad; width: place.w; height: parent.height

                        // A main and its unfolded little ones share a tray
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

                        // Speech bubble
                        Rectangle {
                            id: bubble
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: cupBox.y + 200 - cupBox.tall - height - (place.main ? 54 : 44)
                            width: parent.width - (place.main ? 36 : 20)
                            height: said.implicitHeight + (place.main ? 30 : 22)
                            radius: place.main ? 22 : 18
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
                                x: place.main ? 16 : 12; y: place.main ? 15 : 11; width: parent.width - 2 * x
                                spacing: 12
                                Rectangle {
                                    visible: place.main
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
                                    NowText { session: place.s; Layout.fillWidth: true; small: !place.main }
                                    RowLayout {
                                        visible: place.s.state === "needs" && !place.s.virtual
                                        spacing: 8
                                        AnswerButtons { session: place.s; compact: !place.main }
                                        PillButton { text: "Details"; visible: place.main; onPressed: root.picked(place.s.key) }
                                    }
                                }
                            }
                        }

                        // The cup, on the counter. Little ones are smaller cups.
                        Item {
                            id: cupBox
                            readonly property real size: place.main ? 1.14 : 0.74
                            readonly property real tall: 200 * size
                            x: (parent.width - width) / 2 - (place.folded ? 46 : 0)
                            y: parent.height - root.counterHeight - 200 + 20
                            width: 200; height: 200
                            Cup { state_: place.s.state; tint: Agents.identity(place.s)
                                  scale: cupBox.size * (hover.hovered ? 1.05 : 1); transformOrigin: Item.Bottom
                                  Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } } }
                        }
                        // Folded: its little ones are tiny cups standing right next to it
                        Row {
                            visible: place.folded
                            x: cupBox.x + 200 + 2
                            y: parent.height - root.counterHeight - 62 + 20
                            spacing: -8
                            Repeater {
                                model: place.folded ? place.kids.slice(0, 3) : []
                                Item {
                                    required property var modelData
                                    width: 62; height: 62
                                    Cup { state_: modelData.state; tint: Agents.identity(modelData); scale: 0.31; transformOrigin: Item.TopLeft }
                                }
                            }
                        }
                        FoldTag {
                            visible: place.kids.length > 0
                            node: place.node
                            x: place.folded ? Math.min(cupBox.x + 200 - 4, parent.width - width - 2) : parent.width - width - 8
                            y: parent.height - root.counterHeight - (place.folded ? 76 : 12)
                        }

                        // Name plate and progress, on the counter front
                        ColumnLayout {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - root.counterHeight + root.ledge + 22
                            width: parent.width - (place.main ? 48 : 28)
                            spacing: 4
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: Math.min(parent.width, plate.implicitWidth + 30)
                                implicitHeight: place.main ? 58 : 50; radius: 16
                                color: Theme.alpha(Theme.bg, Theme.dark ? 0.35 : 0.5)
                                border.width: 1; border.color: Theme.alpha(Theme.text, 0.08)
                                ColumnLayout {
                                    id: plate
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, place.w - 62)
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        textFormat: Text.StyledText
                                        text: "<font color='" + Agents.identity(place.s) + "'>●</font>  " + Agents.titleOf(place.s)
                                        elide: Text.ElideRight
                                        font.family: Theme.uiFont; font.pixelSize: place.main ? 15 : 13; font.weight: Font.DemiBold
                                        color: Theme.text
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        text: place.s.virtual ? "runs in the cloud" : Agents.statusLine(place.s)
                                        font.family: Theme.uiFont; font.pixelSize: place.main ? 12 : 11; font.weight: Font.DemiBold
                                        color: place.s.virtual ? Theme.muted : place.tint
                                    }
                                }
                            }
                            Track {
                                visible: !place.s.virtual && !place.s.helper
                                session: place.s; Layout.fillWidth: true; Layout.topMargin: 14
                                bubble: place.main ? 26 : 20; maxShown: place.main ? 5 : 4; showLabel: place.main
                            }
                        }

                        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: place.s.virtual ? Agents.toggle(place.s.key) : root.picked(place.s.helper ? place.s.parentKey : place.s.key)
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
