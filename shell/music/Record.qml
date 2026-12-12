import QtQuick
import Quickshell.Widgets
import qs.services

// A vinyl record with the album cover as its label. It turns while `spinning`,
// in steps at the effects' frame rate (not every screen refresh), and simply
// stops, costing nothing, when the music does.
Item {
    id: rec
    property string art: ""
    property bool spinning: false
    property real rpm: 33.3
    implicitWidth: 220; implicitHeight: 220

    readonly property real d: Math.min(width, height)
    readonly property color vinyl: Theme.screen
    readonly property color groove: Theme.alpha(Theme.screenText, 0.13)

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

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: rec.vinyl
            border.width: Theme.line; border.color: Theme.ink
        }
        // grooves
        Repeater {
            model: 6
            Rectangle {
                required property int index
                readonly property real size: rec.d * (0.9 - index * 0.075)
                width: size; height: size
                anchors.centerIn: parent
                radius: size / 2
                color: "transparent"
                border.width: 1; border.color: rec.groove
            }
        }
        // the label: the cover, or a plain sticker in the theme's colour
        ClippingRectangle {
            width: rec.d * 0.42; height: width
            anchors.centerIn: parent
            radius: width / 2
            color: Theme.titleFill
            border.width: Theme.line; border.color: Theme.ink
            Image {
                anchors.fill: parent
                source: rec.art
                visible: rec.art !== ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.width: 256; sourceSize.height: 256
            }
            Text {
                visible: rec.art === ""
                anchors.centerIn: parent
                text: String.fromCodePoint(0xf001)
                font.family: Theme.iconFont; font.pixelSize: rec.d * 0.12
                color: Theme.ink
            }
        }
        // the spindle hole
        Rectangle {
            width: Math.max(6, rec.d * 0.035); height: width
            anchors.centerIn: parent
            radius: width / 2
            color: Theme.paper
            border.width: Theme.line; border.color: Theme.ink
        }
    }
    // a still glint, so the turning shows against it
    Rectangle {
        width: rec.d * 0.06; height: rec.d * 0.22
        x: rec.width / 2 + rec.d * 0.26; y: rec.height / 2 - rec.d * 0.36
        rotation: 35
        radius: width / 2
        color: Theme.alpha(Theme.screenText, 0.10)
    }
}
