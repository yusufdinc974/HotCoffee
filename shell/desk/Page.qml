import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services

// A desktop page: on one workspace it is part of the desktop itself, drawn
// above the wallpaper and below your windows (the same trick as the Agents deck).
PanelWindow {
    id: win
    property string pageName: "page"
    property string heading
    property int workspace: 1
    property bool enabled: true
    property bool taken: false                       // another page already owns this workspace
    default property alias content: holder.data
    property alias headerItems: extras.data          // shown in the header, after the title

    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: Theme.riceId + "-" + pageName
    WlrLayershell.layer: WlrLayer.Bottom

    // The Agents deck wins when two pages are set to the same workspace
    readonly property bool here: enabled && !taken && workspace !== Settings.agentsWorkspace
                                 && Hyprland.focusedWorkspace?.id === workspace
    visible: here || body.opacity > 0

    // Pages that show projects tell the Projects service while they are on screen
    property bool showsProjects: false
    property bool counted: false
    function count(on) {
        if (!showsProjects || on === counted) return
        counted = on
        Projects.viewers += on ? 1 : -1
    }
    onHereChanged: count(here)
    Component.onCompleted: count(here)
    Component.onDestruction: count(false)

    Item {
        id: body
        anchors.fill: parent
        opacity: win.here ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }

        Rectangle {   // a soft veil so the page reads well on any wallpaper
            anchors.fill: parent
            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.dark ? 0.55 : 0.5)
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 48
            anchors.topMargin: 28
            spacing: 18
            RowLayout {
                id: extras
                Layout.fillWidth: true
                spacing: 18
                Text {
                    text: win.heading
                    font.family: Theme.uiFont; font.pixelSize: 28; font.weight: Font.DemiBold
                    color: Theme.text
                }
            }
            Item { id: holder; Layout.fillWidth: true; Layout.fillHeight: true }
        }
    }
}
