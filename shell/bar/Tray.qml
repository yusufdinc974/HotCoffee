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
    readonly property bool shown: Power.awake || (Settings.trayShown && items.length > 0)

    rows: vertical ? -1 : 1
    columns: vertical ? 1 : -1
    spacing: vertical ? 8 : 10
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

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
