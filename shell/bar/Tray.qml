import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray as ST
import qs.services

// The system tray: icons that apps such as Steam, Discord or Teams put there.
// Left click opens the app, right click its menu, middle click its second action.
// A cup in front of them says Keep awake is on; a click switches it off.
Grid {
    id: root
    property bool vertical: BarLayout.vertical
    readonly property var items: ST.SystemTray.items.values.filter(i => i.status !== ST.Status.Passive)
    readonly property bool shown: Power.awake || Power.recording || (Settings.trayShown && items.length > 0)

    columns: vertical ? 1 : 64   // one row or one column; never rows and columns at once (Qt warns while they switch)
    spacing: vertical ? 8 : 10
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    // Recording: a red square and the time; a click stops it
    Row {
        visible: Power.recording
        spacing: 5
        property int seconds: 0
        Timer {
            running: Power.recording; repeat: true; interval: 1000; triggeredOnStart: true
            onTriggered: parent.seconds = Math.max(0, Math.floor(Date.now() / 1000) - Power.recordStarted)
        }
        Rectangle { width: 9; height: 9; anchors.verticalCenter: parent.verticalCenter; color: Theme.needs
                    SequentialAnimation on opacity { running: Power.recording; loops: Animation.Infinite
                        NumberAnimation { to: 0.25; duration: 700 } NumberAnimation { to: 1; duration: 700 } } }
        Text {
            visible: !root.vertical
            text: "REC " + Math.floor(parent.seconds / 60) + ":" + String(parent.seconds % 60).padStart(2, "0")
            font.family: Theme.monoFont; font.pixelSize: 11; font.weight: Font.DemiBold
            color: Theme.needs
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Power.stopRecording() }
    }

    Text {
        visible: Power.awake
        text: ""      // a coffee cup: the screen stays on
        font.family: Theme.iconFont
        font.pixelSize: 14
        color: Theme.accent
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Power.toggleAwake() }
    }

    Repeater {
        model: Settings.trayShown ? root.items : []
        IconImage {
            id: icon
            required property var modelData
            implicitSize: 16
            source: {
                const s = modelData.icon
                if (!s.includes("?path=")) return s
                // Some apps give an icon name and a folder: look in that folder
                const [name, path] = s.split("?path=")
                return "file://" + path + "/" + name.slice(name.lastIndexOf("/") + 1)
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: event => {
                    const item = icon.modelData
                    if (event.button === Qt.MiddleButton) item.secondaryActivate()
                    else if (event.button === Qt.RightButton || item.onlyMenu) {
                        if (item.hasMenu) {
                            const at = icon.mapToItem(null, 0, icon.height + 6)
                            item.display(QsWindow.window, at.x, at.y)
                        }
                    } else item.activate()
                }
                onWheel: event => icon.modelData.scroll(event.angleDelta.y / 120, false)
            }
        }
    }
}
