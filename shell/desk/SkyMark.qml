import QtQuick
import qs.services

// A small drawn sun by day and moon with stars by night, beside the greeting.
Item {
    id: sky
    property bool night: false
    property bool live: true        // turn the rays only while the page is on screen
    width: 72; height: 72

    Item {   // the sun: its rays turn slowly
        anchors.fill: parent
        visible: !sky.night
        Item {
            anchors.fill: parent
            RotationAnimation on rotation { from: 0; to: 360; duration: 60000; loops: Animation.Infinite; running: sky.live && !sky.night }
            Repeater {
                model: 8
                Item {
                    required property int index
                    anchors.fill: parent
                    rotation: index * 45
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6; height: 13; radius: 3
                        color: Theme.needs
                    }
                }
            }
        }
        Rectangle { anchors.centerIn: parent; width: 38; height: 38; radius: 19; color: Theme.needs }
    }
    Item {   // the moon
        anchors.fill: parent
        visible: sky.night
        Rectangle {
            x: 8; y: 14; width: 48; height: 48; radius: 24
            color: Theme.accent
            Rectangle { x: 10; y: 12; width: 11; height: 11; radius: 6; color: Qt.darker(Theme.accent, 1.22) }
            Rectangle { x: 26; y: 26; width: 14; height: 14; radius: 7; color: Qt.darker(Theme.accent, 1.22) }
            Rectangle { x: 12; y: 31; width: 6; height: 6; radius: 3; color: Qt.darker(Theme.accent, 1.22) }
        }
        Repeater {
            model: [{ x: 58, y: 8, s: 8 }, { x: 64, y: 34, s: 5 }, { x: 2, y: 4, s: 5 }]
            Rectangle {
                required property var modelData
                x: modelData.x; y: modelData.y; width: modelData.s; height: modelData.s
                radius: 1.5; rotation: 45
                color: Theme.text
            }
        }
    }
}
