import QtQuick
import qs.services
import qs.retro
import qs.agents

// One notification. As a pop-up it shows the app and counts down; in the
// centre it is slimmer, because the group above already names the app.
Rectangle {
    id: card
    property var entry
    property bool popup: false
    property date now: new Date()
    property string groupSource: ""     // in the centre: the picture already shown above the group
    readonly property bool critical: entry?.critical ?? false
    readonly property bool hovered: hover.hovered

    implicitHeight: content.implicitHeight + 24
    color: critical ? Theme.fill(1) : popup ? Theme.paper : Theme.fill(4)
    border.width: Theme.line
    border.color: Theme.ink
    // a hard shadow, behind
    Rectangle { z: -1; x: 3; y: 3; width: parent.width; height: parent.height; color: Theme.shadow; visible: parent.popup }

    function ago(t) {
        const min = Math.floor((now - t) / 60000)
        if (min < 1) return "now"
        if (min < 60) return min + " min"
        if (min < 60 * 12) return Math.floor(min / 60) + " h"
        return Qt.formatDateTime(t, "d MMM")
    }

    HoverHandler { id: hover }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Notifs.activate(card.entry); event.accepted = true } }
    FocusRing {}
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Notifs.activate(card.entry)
    }

    Row {
        id: content
        x: 14; y: 12
        width: parent.width - 28
        spacing: 12

        AppIcon {
            id: icon
            entry: card.entry
            size: card.popup ? 40 : 30
            visible: card.popup || (source !== "" && source !== card.groupSource)
        }

        Column {
            width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
            spacing: 3

            // App name (the summary, in the centre), when it came, and a way to throw it away
            Item {
                width: parent.width
                height: 18
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - when.width - 36
                    text: card.popup ? (card.entry?.appName ?? "") : (card.entry?.summary ?? "")
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.family: Theme.uiFont
                    font.pixelSize: card.popup ? 12 : 14
                    font.weight: card.popup ? Font.DemiBold : Font.Bold
                    color: !card.popup ? Theme.text : card.critical ? Theme.needs : Theme.muted
                }
                Text {
                    id: when
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: close.left; anchors.rightMargin: 8
                    text: card.entry ? card.ago(card.entry.time) : ""
                    font.family: Theme.uiFont; font.pixelSize: 11
                    color: Theme.muted
                }
                Rectangle {
                    id: close
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    width: 16; height: 16
                    color: closeArea.containsMouse ? Theme.fill(1) : Theme.paper
                    border.width: Theme.line; border.color: Theme.ink
                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.family: Theme.iconFont; font.pixelSize: 11
                        color: Theme.muted
                    }
                    activeFocusOnTab: true
                    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Notifs.dismiss(card.entry); event.accepted = true } }
                    FocusRing {}
                    MouseArea {
                        id: closeArea
                        anchors.fill: parent; anchors.margins: -4
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Notifs.dismiss(card.entry)
                    }
                }
            }

            Text {
                visible: card.popup && text !== ""
                width: parent.width
                text: card.entry?.summary ?? ""
                textFormat: Text.PlainText
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Bold
                color: Theme.text
            }
            Text {
                visible: text !== ""
                width: parent.width
                text: card.entry?.body ?? ""
                textFormat: Text.StyledText      // apps may send <b>, <i> and links
                wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                lineHeight: 1.15
                font.family: Theme.uiFont; font.pixelSize: 13
                color: Theme.mix(Theme.text, Theme.muted, 0.35)
                linkColor: Theme.accent
            }

            // What the app lets you answer with
            Item {
                visible: buttons.count > 0
                width: parent.width
                height: 36
                // Swallows clicks between the buttons, so they do not also count as a click on the card.
                MouseArea { anchors.fill: parent }
                Row {
                    y: 8
                    spacing: 8
                    Repeater {
                        id: buttons
                        model: (card.entry?.actions ?? []).filter(a => a.identifier !== "default").slice(0, 3)
                        PillButton {
                            required property var modelData
                            required property int index
                            text: modelData.text
                            primary: index === 0
                            tint: card.critical ? Theme.needs : Theme.accent
                            onPressed: Notifs.invoke(card.entry, modelData)
                        }
                    }
                }
            }

            Item { width: 1; height: bar.visible ? 6 : 0 }
        }
    }

    // Time left before the pop-up tucks itself away. Stops while you point at it.
    Rectangle {
        id: bar
        visible: card.popup && (card.entry?.timeout ?? 0) > 0
        x: 16; y: parent.height - 9
        height: 3
        width: (parent.width - 32) * Math.max(0, 1 - (card.entry?.elapsed ?? 0) / Math.max(1, card.entry?.timeout ?? 1))
        color: card.hovered ? Theme.muted : Theme.accent
    }
    Timer {
        interval: 40; repeat: true
        running: bar.visible && !card.hovered
        onTriggered: {
            card.entry.elapsed += interval
            if (card.entry.elapsed >= card.entry.timeout) Notifs.seen(card.entry)
        }
    }
}
