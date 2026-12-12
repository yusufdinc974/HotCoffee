import QtQuick
import Quickshell.Widgets
import qs.services

// A record that turns while `spinning`, in steps at the effects' frame rate
// (not every screen refresh), and simply stops, costing nothing, when the
// music does. Two kinds: a picture disc (the cover printed on the whole
// record) or black vinyl with the cover as its round label.
Item {
    id: rec
    property string art: ""
    property bool spinning: false
    property bool picture: true
    property real rpm: 33.3
    property bool shadow: true
    implicitWidth: 220; implicitHeight: 220

    readonly property real d: Math.min(width, height)
    readonly property color groove: picture ? Qt.rgba(1, 1, 1, 0.16) : Theme.alpha(Theme.screenText, 0.13)

    // the hard shadow, round like the record
    Rectangle {
        visible: rec.shadow
        width: rec.d; height: rec.d
        x: (rec.width - rec.d) / 2 + Theme.drop; y: (rec.height - rec.d) / 2 + Theme.drop
        radius: width / 2
        color: Theme.shadow
    }

    Item {
        id: disc
        width: rec.d; height: rec.d
        anchors.centerIn: parent

        Timer {
            interval: Math.round(1000 / Settings.musicFps)
            repeat: true
            running: rec.spinning && rec.visible
            onTriggered: disc.rotation = (disc.rotation + rec.rpm * 6 * interval / 1000) % 360
        }

        ClippingRectangle {
            anchors.fill: parent
            radius: width / 2
            color: rec.picture ? Theme.titleFill : Theme.screen
            Image {
                anchors.fill: parent
                visible: rec.picture && rec.art !== ""
                source: rec.picture ? rec.art : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 512; sourceSize.height: 512
            }
        }
        // grooves
        Repeater {
            model: rec.picture ? 3 : 6
            Rectangle {
                required property int index
                readonly property real size: rec.d * (rec.picture ? 0.92 - index * 0.13 : 0.9 - index * 0.075)
                width: size; height: size
                anchors.centerIn: parent
                radius: size / 2
                color: "transparent"
                border.width: 1; border.color: rec.groove
            }
        }
        // black vinyl: the cover as the round label
        ClippingRectangle {
            visible: !rec.picture
            width: rec.d * 0.42; height: width
            anchors.centerIn: parent
            radius: width / 2
            color: Theme.titleFill
            border.width: Theme.line; border.color: Theme.ink
            Image {
                anchors.fill: parent
                source: rec.picture ? "" : rec.art
                visible: rec.art !== ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 256; sourceSize.height: 256
            }
        }
        // a picture disc with no cover yet: a plain sticker
        Text {
            visible: rec.art === ""
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -rec.d * 0.16
            text: String.fromCodePoint(0xf001)
            font.family: Theme.iconFont; font.pixelSize: rec.d * 0.1
            color: Theme.ink
        }
        // the centre: a small paper ring and the spindle hole
        Rectangle {
            width: rec.d * (rec.picture ? 0.12 : 0.035); height: width
            anchors.centerIn: parent
            radius: width / 2
            color: Theme.paper
            border.width: Theme.line; border.color: Theme.ink
            Rectangle {
                visible: rec.picture
                width: Math.max(5, rec.d * 0.03); height: width
                anchors.centerIn: parent
                radius: width / 2
                color: Theme.ink
            }
        }
    }
    // the outline stays still on top
    Rectangle {
        width: rec.d; height: rec.d
        anchors.centerIn: parent
        radius: width / 2
        color: "transparent"
        border.width: Theme.line; border.color: Theme.ink
    }
    // a still glint, so the turning shows against it
    Rectangle {
        width: rec.d * 0.05; height: rec.d * 0.2
        x: rec.width / 2 + rec.d * 0.27; y: rec.height / 2 - rec.d * 0.37
        rotation: 35
        radius: width / 2
        color: Qt.rgba(1, 1, 1, 0.22)
    }
}
