import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services
import qs.retro
import qs.agents

// The notification centre (Super + N): everything that is still waiting,
// grouped by app, in a panel that slides in from the right.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || panel.x < width
    WlrLayershell.namespace: Theme.riceId + "-notification-centre"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    readonly property bool shown: Notifs.centreOpen

    // Apps in the order of their newest notification.
    readonly property var groups: {
        const out = []
        for (const e of Notifs.list) {
            let g = out.find(x => x.app === e.appName)
            if (!g) { g = { app: e.appName, items: [] }; out.push(g) }
            g.items.push(e)
        }
        return out
    }

    // Keeps "5 min" honest while the panel is open.
    property date now: new Date()
    Timer { interval: 20000; repeat: true; running: win.shown; triggeredOnStart: true; onTriggered: win.now = new Date() }

    // A click anywhere else closes it.
    MouseArea { anchors.fill: parent; onClicked: Notifs.openCentre(false) }

    Rectangle {
        id: panel
        readonly property int gap: Settings.barMargin + 4
        width: 400
        // keeps clear of the bar, whichever edge it is on
        function clear(edge) { return Settings.barPosition === edge ? Settings.barZone + Settings.barMargin : gap }
        y: clear("top")
        height: parent.height - y - clear("bottom")
        x: win.shown ? parent.width - width - clear("right") : parent.width
        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        color: Theme.paper
        border.width: Theme.line
        border.color: Theme.ink
        focus: true
        Keys.onEscapePressed: Notifs.openCentre(false)

        MouseArea { anchors.fill: parent }    // clicks on the panel itself do not close it

        Column {
            id: head
            x: 20; y: 18
            width: parent.width - 40
            spacing: 14

            Item {
                width: parent.width; height: 40
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        text: "Notifications"
                        font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.Bold
                        color: Theme.text
                    }
                    Text {
                        text: Notifs.count === 0 ? "Nothing waiting" : Notifs.count + " waiting"
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
                PillButton {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    visible: Notifs.count > 0
                    text: "Clear all"
                    onPressed: Notifs.clear()
                }
            }

            // Do not disturb
            Rectangle {
                width: parent.width; height: 48
                color: Notifs.dnd ? Theme.fill(3) : Theme.fill(4)
                border.width: Theme.line; border.color: Theme.ink
                Behavior on color { ColorAnimation { duration: 180 } }
                Text {
                    x: 16; anchors.verticalCenter: parent.verticalCenter
                    text: Notifs.dnd ? "" : ""
                    font.family: Theme.iconFont; font.pixelSize: 17
                    color: Notifs.dnd ? Theme.accent : Theme.muted
                }
                Column {
                    x: 48; anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Text {
                        text: "Do not disturb"
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        text: Notifs.dnd ? "Quiet: only urgent things pop up" : "Pop-ups are on"
                        font.family: Theme.uiFont; font.pixelSize: 11
                        color: Theme.muted
                    }
                }
                // The switch
                Rectangle {
                    anchors.right: parent.right; anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 24
                    color: Notifs.dnd ? Theme.accent : Theme.alpha(Theme.text, 0.2)
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Rectangle {
                        y: 3; x: Notifs.dnd ? parent.width - width - 3 : 3
                        width: 18; height: 18
                        color: Theme.dark && Notifs.dnd ? Theme.bg : Theme.surface
                        Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                    }
                }
                activeFocusOnTab: true
                Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Notifs.setDnd(!Notifs.dnd); event.accepted = true } }
                FocusRing {}
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifs.setDnd(!Notifs.dnd)
                }
            }
        }

        Flickable {
            id: scroll
            x: 20
            anchors.top: head.bottom; anchors.topMargin: 16
            anchors.bottom: parent.bottom; anchors.bottomMargin: 18
            width: parent.width - 40
            contentHeight: groupsCol.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: groupsCol
                width: scroll.width
                spacing: 18
                Repeater {
                    model: win.groups
                    Column {
                        id: group
                        required property var modelData
                        width: groupsCol.width
                        spacing: 8

                        Item {
                            width: parent.width; height: 24
                            AppIcon {
                                id: groupIcon
                                anchors.verticalCenter: parent.verticalCenter
                                size: 22
                                entry: group.modelData.items[0]
                            }
                            Text {
                                x: 30; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 30 - clearOne.width - 10
                                elide: Text.ElideRight
                                text: group.modelData.app + (group.modelData.items.length > 1 ? "  ·  " + group.modelData.items.length : "")
                                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Text {
                                id: clearOne
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                text: "Clear"
                                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: clearArea.containsMouse ? Theme.accent : Theme.muted
                                activeFocusOnTab: true
                                Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Notifs.clear(group.modelData.app); event.accepted = true } }
                                FocusRing {}
                                MouseArea {
                                    id: clearArea
                                    anchors.fill: parent; anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifs.clear(group.modelData.app)
                                }
                            }
                        }
                        Repeater {
                            model: group.modelData.items
                            Card {
                                required property var modelData
                                entry: modelData
                                now: win.now
                                groupSource: groupIcon.source     // no need to repeat the app's icon on every card
                                width: group.width
                            }
                        }
                    }
                }
            }
        }

        // Nothing waiting: the cup takes a nap.
        Column {
            anchors.centerIn: scroll
            visible: Notifs.count === 0
            spacing: 4
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 130; height: 130
                Monitor { state_: "idle"; tint: Theme.accent; anchors.centerIn: parent }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "All quiet"
                font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.Bold
                color: Theme.text
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "New notifications will wait here."
                font.family: Theme.uiFont; font.pixelSize: 12
                color: Theme.muted
            }
        }
    }
}
