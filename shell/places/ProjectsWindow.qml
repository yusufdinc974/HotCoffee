import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro
import qs.toolkit

// Projects: a card per git repository, newest first. A card opens the project
// as a layout (Code, Web, or Godot for a Godot game), starts an agent in it, or
// opens its Toolkit. Godot projects get their own card: version, main scene,
// Run and Edit. Super + Shift + P.
FloatingWindow {
    id: win
    title: "HotCoffee Projects"
    implicitWidth: 980; implicitHeight: 640
    minimumSize: Qt.size(620, 420)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    signal startAgent(string path)
    signal openToolkit()

    IpcHandler {
        target: "projects"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }
    property bool looking: false
    onVisibleChanged: {
        if (visible !== looking) { looking = visible; Projects.viewers += visible ? 1 : -1 }
        if (visible) body.forceActiveFocus()
    }
    Component.onDestruction: if (looking) Projects.viewers -= 1

    function run(words) { Quickshell.execDetached([Theme.riceId].concat(words)); }

    Window {
        anchors.fill: parent
        framed: false
        title: "Projects"
        fill: Theme.paper
        padding: 0
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: win.shown = false

            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: Projects.list.length === 0 ? "" : Projects.list.length === 1 ? "1 repository" : Projects.list.length + " repositories, the last one you touched first"
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                    Button { text: "Look again"; onClicked: Projects.refresh() }
                }

                GridView {
                    id: grid
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    readonly property int columns: Math.max(1, Math.floor(width / 300))
                    cellWidth: Math.floor(width / columns)
                    cellHeight: 214
                    model: Projects.list

                    delegate: Item {
                        id: cell
                        required property var modelData
                        readonly property var p: modelData
                        readonly property var gd: modelData.godot ?? null
                        width: grid.cellWidth; height: grid.cellHeight

                        Box {
                            anchors { fill: parent; rightMargin: 12; bottomMargin: 12 }
                            fill: Theme.paper

                            Rectangle {   // the project's colour along the top, striped like a title bar
                                id: band
                                x: Theme.line; y: Theme.line
                                width: parent.width - 2 * Theme.line; height: 26
                                color: cell.gd ? Theme.fill(3) : Projects.tint(cell.p.name)
                                Text {
                                    x: 8; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 80
                                    text: cell.gd ? cell.gd.name : cell.p.name
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.ink
                                }
                                Rectangle {
                                    visible: cell.gd !== null
                                    anchors { right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                    implicitWidth: gtag.implicitWidth + 12; implicitHeight: 16
                                    color: Theme.ink
                                    Text {
                                        id: gtag
                                        anchors.centerIn: parent
                                        text: "GODOT" + (cell.gd && cell.gd.version ? " " + cell.gd.version : "") + (cell.gd && cell.gd.csharp ? " C#" : "")
                                        font.family: Theme.uiFont; font.pixelSize: 10
                                        color: Theme.paper
                                    }
                                }
                                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.ink }
                            }

                            Row {
                                id: facts
                                anchors { left: parent.left; right: parent.right; top: band.bottom; margins: 10 }
                                spacing: 10
                                Rectangle {   // the game's icon
                                    visible: cell.gd !== null && cell.gd.icon !== ""
                                    width: 52; height: 52
                                    color: Theme.screen
                                    border.width: 1; border.color: Theme.ink
                                    Image {
                                        anchors { fill: parent; margins: 2 }
                                        source: cell.gd && cell.gd.icon ? "file://" + cell.gd.icon : ""
                                        fillMode: Image.PreserveAspectFit
                                        sourceSize: Qt.size(96, 96)
                                        smooth: false
                                    }
                                }
                                Column {
                                    width: parent.width - (cell.gd && cell.gd.icon ? 62 : 0)
                                    spacing: 3
                                    Text {
                                        width: parent.width
                                        text: cell.p.short + (cell.p.branch ? "  ·  " + cell.p.branch : "")
                                        elide: Text.ElideMiddle
                                        font.family: Theme.uiFont; font.pixelSize: 11
                                        color: Theme.muted
                                    }
                                    Text {
                                        width: parent.width
                                        visible: cell.gd !== null
                                        text: "main scene: " + (cell.gd && cell.gd.main_scene ? cell.gd.main_scene : "not set")
                                        elide: Text.ElideRight
                                        font.family: Theme.uiFont; font.pixelSize: 11
                                        color: Theme.ink
                                    }
                                    Text {
                                        width: parent.width
                                        text: cell.p.subject ? "“" + cell.p.subject + "”" : "no commits yet"
                                        elide: Text.ElideRight
                                        font.family: Theme.uiFont; font.pixelSize: 12
                                        color: Theme.ink
                                    }
                                    Text {
                                        width: parent.width
                                        text: Projects.ago(cell.p.commit_time) + "  ·  " + Projects.changes(cell.p)
                                        elide: Text.ElideRight
                                        font.family: Theme.uiFont; font.pixelSize: 11
                                        color: cell.p.dirty > 0 ? Theme.accent : Theme.muted
                                    }
                                }
                            }

                            Flow {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                                spacing: 6
                                Button { visible: cell.gd !== null; text: "> Run"; fill: Theme.fill(3); onClicked: win.run(["godot", "run", cell.p.path]) }
                                Button { visible: cell.gd !== null; text: "Godot"; onClicked: { win.run(["layout", "godot", cell.p.path]); win.shown = false } }
                                Button { text: "Code"; onClicked: { win.run(["layout", "code", cell.p.path]); win.shown = false } }
                                Button { visible: cell.gd === null; text: "Web"; onClicked: { win.run(["layout", "web", cell.p.path]); win.shown = false } }
                                Button { text: "+ Agent"; onClicked: win.startAgent(cell.p.path) }
                                Button {
                                    text: "Toolkit"
                                    onClicked: { Kit.pick(cell.p.path); win.openToolkit() }
                                }
                            }
                        }
                    }

                    Column {   // nothing found
                        anchors.centerIn: parent
                        visible: Projects.loaded && Projects.list.length === 0
                        spacing: 8
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "No git repositories found"
                            font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                            color: Theme.ink
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Looked in ~, ~/projects, ~/code, ~/dev and ~/src. Change it with: " + Theme.riceId + " set projects.roots '[\"~/games\"]'"
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.muted
                        }
                    }
                }
            }
        }
    }
}
