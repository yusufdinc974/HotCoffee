import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// What can be updated (Super + U, or the box in the bar): packages with their
// old and new versions, Flatpak apps, new HotCoffee changes, and whether the
// laptop wants a restart. "Update" opens a terminal; nothing installs by itself.
FloatingWindow {
    id: win
    title: "HotCoffee Updates"
    implicitWidth: 560; implicitHeight: 540
    minimumSize: Qt.size(420, 360)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    IpcHandler {
        target: "updates"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function check(): void  { Updates.check() }
    }
    onVisibleChanged: if (visible) Qt.callLater(() => updateBtn.forceActiveFocus())

    function ago(t) {
        if (!t) return "never"
        const m = Math.floor((Date.now() / 1000 - t) / 60)
        return m < 1 ? "just now" : m < 60 ? m + " min ago" : m < 1440 ? Math.floor(m / 60) + " h ago" : Math.floor(m / 1440) + " days ago"
    }

    Window {
        anchors.fill: parent
        framed: false
        title: "Updates"
        titleFill: Theme.fill(4)
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: Updates.checking ? "Checking…"
                    : Updates.data.error ? Updates.data.error
                    : Updates.count === 0 && Updates.behind === 0 ? "Everything is up to date."
                    : [Updates.packages.length ? Updates.packages.length + (Updates.packages.length === 1 ? " package" : " packages") : "",
                       Updates.flatpak.length ? Updates.flatpak.length + " Flatpak" : "",
                       Updates.apps.length ? Updates.apps.map(a => a.name).join(", ") : "",
                       Updates.behind ? Updates.behind + " new HotCoffee " + (Updates.behind === 1 ? "change" : "changes") : ""]
                      .filter(x => x).join(", ") + " to update."
                font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
                color: Theme.ink
            }
            Text {
                Layout.fillWidth: true
                text: "Checked " + win.ago(Updates.data.checked) + (Updates.hours > 0 ? " · again every " + Updates.hours + " h" : " · only when you ask")
                font.family: Theme.uiFont; font.pixelSize: 11
                color: Theme.muted
            }
            Box {   // the restart notice
                visible: Updates.reboot
                Layout.fillWidth: true; Layout.preferredHeight: visible ? 44 : 0
                fill: Theme.fill(1); drop: 2
                Text {
                    anchors { fill: parent; margins: 10 }
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.WordWrap
                    text: "  A new kernel is installed. Restart when it suits you: until then some drivers (WireGuard, new USB devices) cannot load."
                    font.family: Theme.uiFont; font.pixelSize: 12
                    color: Theme.ink
                }
            }
            Box {
                Layout.fillWidth: true; Layout.fillHeight: true
                drop: 0
                Flickable {
                    id: flick
                    anchors.fill: parent; anchors.margins: 4
                    contentHeight: list.implicitHeight
                    clip: true
                    // the list scrolls with the arrows while a button has the keys
                    function scroll(by) { contentY = Math.max(0, Math.min(contentHeight - height, contentY + by)) }
                    Column {
                        id: list
                        width: parent.width
                        Repeater {
                            model: Updates.apps.concat(Updates.packages, Updates.flatpak.map(f => Object.assign({ flatpak: true }, f)))
                            Item {
                                required property var modelData
                                width: list.width; height: 24
                                Text {
                                    x: 8; width: parent.width * 0.45; anchors.verticalCenter: parent.verticalCenter
                                    text: (modelData.flatpak ? " " : "") + modelData.name
                                    elide: Text.ElideRight
                                    font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.ink
                                }
                                Text {
                                    x: parent.width * 0.47; width: parent.width * 0.53 - 8; anchors.verticalCenter: parent.verticalCenter
                                    text: (modelData.old ? modelData.old + "  →  " : "") + modelData.new
                                    elide: Text.ElideMiddle
                                    font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.muted
                                }
                            }
                        }
                        Repeater {
                            model: Updates.data.hotcoffee?.changes ?? []
                            Text {
                                required property var modelData
                                x: 8; width: list.width - 16; height: 24
                                verticalAlignment: Text.AlignVCenter
                                text: "  " + modelData
                                elide: Text.ElideRight
                                font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.ink
                            }
                        }
                    }
                }
            }
            Text {
                visible: Updates.behind > 0 && !(Updates.data.hotcoffee?.branch === "main" && Updates.data.hotcoffee?.clean)
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "HotCoffee's own changes come in only on a clean main branch; this folder is on " + (Updates.data.hotcoffee?.branch ?? "?") + "."
                font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
            }
            RowLayout {
                spacing: 10
                Button {
                    id: updateBtn
                    text: "Update in a terminal"
                    key: "U"
                    fill: Theme.fill(2)
                    onClicked: { Updates.update(); win.shown = false }
                    Keys.onUpPressed: flick.scroll(-48)
                    Keys.onDownPressed: flick.scroll(48)
                }
                Button { text: Updates.checking ? "Checking…" : "Check now"; key: "C"; onClicked: Updates.check() }
                Item { Layout.fillWidth: true }
            }
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_U) { Updates.update(); win.shown = false }
            else if (event.key === Qt.Key_C) Updates.check()
            else return
            event.accepted = true
        }
    }
}
