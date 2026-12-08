import QtQuick
import qs.services

// Three little z's drifting up: asleep.
Item {
    id: root
    property bool running: true
    width: 50; height: 50
    Repeater {
        model: 3
        Text {
            id: z
            required property int index
            text: "z"
            font.family: Theme.uiFont; font.weight: Font.Bold
            font.pixelSize: 13 + index * 5
            color: Theme.muted
            x: index * 13; y: 30 - index * 14
            SequentialAnimation on opacity {
                running: root.running && root.visible; loops: Animation.Infinite
                PauseAnimation { duration: z.index * 350 }
                NumberAnimation { from: 0.15; to: 0.9; duration: 900 }
                NumberAnimation { from: 0.9; to: 0.15; duration: 900 }
                PauseAnimation { duration: (2 - z.index) * 350 }
            }
        }
    }
}
