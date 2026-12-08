import QtQuick
import QtQuick.Layouts
import qs.services
import qs.agents

// The Projects workspace: an atlas with one large card for every git
// repository you work in, the most recently used first.
Page {
    id: page
    pageName: "projects"
    heading: "Projects"
    workspace: Settings.projectsWorkspace
    enabled: Settings.projectsEnabled
    taken: Settings.homeEnabled && Settings.homeWorkspace === workspace
    showsProjects: true

    headerItems: [
        Text {
            visible: Projects.list.length > 0
            text: Projects.list.length + (Projects.list.length === 1 ? " repository" : " repositories") + ", newest first"
            font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Medium
            color: Theme.text
        },
        Item { Layout.fillWidth: true },
        PillButton { text: "Look again"; onPressed: Projects.refresh() }
    ]

    // Nothing found
    Column {
        anchors.centerIn: parent
        visible: Projects.loaded && Projects.list.length === 0
        spacing: 12
        FolderTile { name: "?"; size: 120; anchors.horizontalCenter: parent.horizontalCenter }
        Item { width: 1; height: 6 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "No projects found yet"
            font.family: Theme.uiFont; font.pixelSize: 20; font.weight: Font.DemiBold
            color: Theme.text
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Git repositories in your home folder, ~/projects, ~/code, ~/dev and ~/src show up here."
            font.family: Theme.uiFont; font.pixelSize: 14
            color: Theme.muted
        }
    }

    Grid {
        id: grid
        readonly property int gap: 18
        columns: Projects.list.length <= 6 ? 3 : 4
        readonly property real cell: Math.floor((parent.width - gap * (columns - 1)) / columns)
        width: parent.width
        spacing: gap

        Repeater {
            model: Projects.list

            Card {
                id: card
                required property var modelData
                readonly property var p: modelData
                readonly property var agents: Projects.agentsIn(p)
                readonly property bool unknown: p.dirty === null || p.dirty === undefined
                width: grid.cell
                height: 252
                clickable: true
                tint: icon.tint
                // A click anywhere but on the buttons opens a terminal in the project
                onPressed: at => { if (!buttons.contains(buttons.mapFromItem(card, at))) Projects.openTerminal(p) }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        FolderTile { id: icon; name: card.p.name; size: 56 }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Text {
                                Layout.fillWidth: true
                                text: card.p.name
                                elide: Text.ElideRight
                                font.family: Theme.uiFont; font.pixelSize: 21; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Text {
                                Layout.fillWidth: true
                                text: card.p.short
                                elide: Text.ElideLeft
                                font.family: Theme.monoFont; font.pixelSize: 12
                                color: Theme.muted
                            }
                        }
                        // Agents at work here right now
                        Rectangle {
                            visible: card.agents.length > 0
                            Layout.alignment: Qt.AlignTop
                            implicitHeight: 28; implicitWidth: lamps.implicitWidth + 22; radius: 14
                            color: Theme.faint
                            Row {
                                id: lamps
                                anchors.centerIn: parent
                                spacing: 6
                                Repeater {
                                    model: card.agents.slice(0, 5)
                                    Lamp { required property var modelData; state_: modelData.state; size: 9; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: card.agents.length === 1 ? Agents.label(card.agents[0].agent) + " " + Agents.stateText(card.agents[0].state)
                                                                   : card.agents.length + " agents"
                                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14
                        Rectangle {   // the branch
                            implicitHeight: 28; radius: 14
                            implicitWidth: Math.min(branch.implicitWidth + 24, card.width * 0.5)
                            color: Theme.alpha(card.tint, Theme.dark ? 0.2 : 0.16)
                            Row {
                                id: branch
                                anchors.centerIn: parent
                                spacing: 7
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: ""
                                    font.family: Theme.iconFont; font.pixelSize: 13
                                    color: Theme.text
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, card.width * 0.5 - 50)
                                    text: card.p.branch || "no branch"
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                            }
                        }
                        Row {
                            spacing: 8
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10; height: 10; radius: 5
                                color: card.unknown ? Theme.muted : card.p.dirty > 0 ? Theme.needs : Theme.done
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Projects.changes(card.p)
                                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                                color: Theme.text
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }

                    ColumnLayout {   // the last commit
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            Layout.fillWidth: true
                            text: card.p.subject || "No commits yet"
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 15
                            color: card.p.subject ? Theme.text : Theme.muted
                        }
                        Text {
                            visible: card.p.commit_time > 0
                            text: "last commit " + Projects.ago(card.p.commit_time)
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.muted
                        }
                    }

                    Item { Layout.fillHeight: true }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Row {
                            id: buttons
                            spacing: 8
                            PillButton { text: "Terminal"; primary: true; tint: card.tint; height: 32; radius: 16; onPressed: Projects.openTerminal(card.p) }
                            PillButton { text: "Files"; height: 32; radius: 16; onPressed: Projects.openFiles(card.p) }
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "edited " + Projects.ago(card.p.activity)
                            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                            color: Theme.muted
                        }
                    }
                }
            }
        }
    }
}
