import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro
import qs.settings.controls
import qs.toolkit

// Toolkit: what your coding agents can use in one project (MCP servers,
// skills, plugins, hooks, subagents, instruction files), with a switch per
// agent. A panel over the Agents deck; the work is done by `hotcoffee toolkit`.
Rectangle {
    id: root
    signal closed()
    color: "transparent"
    TapHandler {}

    Component.onCompleted: Kit.load()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 30
        spacing: 16

        // Which project, and the two views
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Item {
                implicitWidth: 60; implicitHeight: 52
                KindTile { visible: Kit.project !== ""; glyph: Kit.projectName.charAt(0).toUpperCase(); tint: Projects.tint(Kit.projectName); size: 52 }
                KindTile { visible: Kit.project === ""; glyph: ""; tint: Theme.accent; size: 52 }
            }
            ColumnLayout {
                spacing: 2
                Text {
                    text: Kit.project === "" ? "Toolkit · everywhere" : "Toolkit · " + Kit.projectName
                    font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Text {
                    text: Kit.project === "" ? "What your agents can use in every project"
                        : "What your agents can use in " + (Kit.projectInfo ? Kit.projectInfo.short : Kit.project)
                    font.family: Theme.uiFont; font.pixelSize: 13
                    color: Theme.muted
                }
            }
            Item { Layout.fillWidth: true }
            Segmented {
                model: [{ value: "items", label: "What they can use" }, { value: "presets", label: "Presets" }]
                value: Kit.tab
                onPicked: value => Kit.tab = value
            }
            KitButton {
                text: "Undo"; icon: ""
                enabled: !!Kit.listing.undo
                onPressed: Kit.undo()
            }
            PillButton { text: "Back"; onPressed: root.closed() }
        }

        // The project picker
        Flickable {
            Layout.fillWidth: true
            implicitHeight: 40
            contentWidth: chips.implicitWidth
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: chips
                spacing: 8
                Repeater {
                    model: [{ name: "Everywhere", path: "", agent: false }].concat(Kit.projects)
                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool on: Kit.project === modelData.path
                        width: chipRow.implicitWidth + 28; height: 40; radius: 0
                        color: on ? Theme.alpha(Theme.accent, 0.18) : (chipHover.hovered ? Theme.faint : "transparent")
                        border.width: on ? 2 : 1
                        border.color: on ? Theme.accent : Theme.ink
                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 9
                            Rectangle {
                                visible: chip.modelData.path !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10; height: 10
                                color: Projects.tint(chip.modelData.name)
                                border.width: 1; border.color: Theme.ink
                            }
                            Text {
                                visible: chip.modelData.path === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: ""
                                font.family: Theme.iconFont; font.pixelSize: 15
                                color: Theme.accent
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: chip.modelData.name
                                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Rectangle {   // an agent is at work there right now
                                visible: chip.modelData.agent
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8; height: 8; radius: 0
                                color: Theme.working
                            }
                        }
                        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                        activeFocusOnTab: true
                        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Kit.pick(chip.modelData.path); event.accepted = true } }
                        FocusRing {}
                        TapHandler { onTapped: Kit.pick(chip.modelData.path) }
                    }
                }
            }
        }

        // News and problems, in one line
        Rectangle {
            Layout.fillWidth: true
            visible: Kit.message !== ""
            implicitHeight: news.implicitHeight + 20
            radius: 0
            color: Theme.alpha(Kit.trouble ? Theme.needs : Theme.done, 0.18)
            Text {
                id: news
                x: 16; y: 10; width: parent.width - 32
                wrapMode: Text.Wrap
                text: (Kit.trouble ? "  " : "  ") + Kit.message
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                color: Theme.text
            }
        }

        // What they can use: the list, and a closer look beside it
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: Kit.tab === "items"
            spacing: 18

            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 12

                Flow {   // kinds, with how many there are
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [{ id: "all", many: "All", icon: "" }].concat(Kit.kinds)
                        Rectangle {
                            id: pill
                            required property var modelData
                            readonly property bool on: Kit.filter === modelData.id
                            readonly property int n: modelData.id === "all" ? Kit.items.length : (Kit.listing.counts[modelData.id] ?? 0)
                            readonly property color tint: modelData.id === "all" ? Theme.accent : Kit.tint(modelData.id)
                            width: pillRow.implicitWidth + 26; height: 32; radius: 0
                            opacity: n === 0 ? 0.45 : 1
                            color: on ? Theme.alpha(tint, 0.22) : (pillHover.hovered ? Theme.faint : "transparent")
                            border.width: on ? 2 : 1
                            border.color: on ? tint : Theme.ink
                            Row {
                                id: pillRow
                                anchors.centerIn: parent
                                spacing: 7
                                Text {
                                    visible: pill.modelData.icon !== ""
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: pill.modelData.icon
                                    font.family: Theme.iconFont; font.pixelSize: 12
                                    color: Theme.dark ? pill.tint : Qt.darker(pill.tint, 1.3)
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: pill.modelData.many + "  " + pill.n
                                    font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                            }
                            HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
                            activeFocusOnTab: true
                            Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Kit.filter = pill.modelData.id; event.accepted = true } }
                            FocusRing {}
                            TapHandler { onTapped: Kit.filter = pill.modelData.id }
                        }
                    }
                }

                ListView {
                    id: list
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    model: Kit.shown
                    boundsBehavior: Flickable.StopAtBounds
                    delegate: ItemRow {
                        required property var modelData
                        width: list.width
                        item: modelData
                    }
                    // keep the picked row in sight (also when it was picked from a terminal)
                    Connections {
                        target: Kit
                        function onSelectedChanged() {
                            const at = Kit.shown.findIndex(i => i.id === Kit.selected)
                            if (at >= 0) list.positionViewAtIndex(at, ListView.Contain)
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: Kit.loaded && Kit.shown.length === 0
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.Wrap
                    text: Kit.items.length === 0
                        ? "Nothing set up here yet.\nA preset is the quickest way to give a project its tools."
                        : "None of this kind here."
                    font.family: Theme.uiFont; font.pixelSize: 15
                    color: Theme.muted
                }
            }
            DetailPane {
                Layout.preferredWidth: Math.max(340, Math.min(440, root.width * 0.31))
                Layout.fillHeight: true
                item: Kit.selectedItem
            }
        }

        // Presets: named bundles, and "save what this project has"
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: Kit.tab === "presets"
            spacing: 18

            ColumnLayout {
                Layout.fillWidth: true; Layout.fillHeight: true
                spacing: 14
                Flickable {
                    id: shelf
                    Layout.fillWidth: true; Layout.fillHeight: true
                    contentHeight: grid.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Grid {
                        id: grid
                        readonly property int across: shelf.width > 900 ? 3 : 2
                        columns: across
                        spacing: 14
                        Repeater {
                            model: Kit.presets
                            PresetCard {
                                required property var modelData
                                width: (shelf.width - grid.spacing * (grid.across - 1)) / grid.across
                                height: 300
                                preset: modelData
                            }
                        }
                    }
                }
                Rectangle {   // save current as preset
                    Layout.fillWidth: true
                    implicitHeight: 64; radius: 0
                    color: Theme.paper
                    border.width: 1; border.color: Theme.ink
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14; anchors.rightMargin: 14
                        spacing: 12
                        KindTile { glyph: ""; tint: Theme.working; size: 40 }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: Kit.project === "" ? "Pick a project to save what it has as your own preset"
                                : "Save " + Kit.projectName + "'s servers, skills and snippets as your own preset"
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                            color: Theme.text
                        }
                        Rectangle {
                            implicitWidth: 200; implicitHeight: 34; radius: 0
                            color: Theme.paper
                            border.width: presetName.activeFocus ? 2 : 1
                            border.color: presetName.activeFocus ? Theme.accent : Theme.ink
                            TextInput {
                                id: presetName
                                activeFocusOnTab: true
                                anchors.fill: parent
                                anchors.leftMargin: 16; anchors.rightMargin: 16
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                color: Theme.text
                                selectionColor: Theme.accent; selectedTextColor: Theme.bg
                                selectByMouse: true
                                onAccepted: Kit.savePreset(text)
                            }
                            Text {
                                anchors.fill: presetName
                                verticalAlignment: Text.AlignVCenter
                                visible: presetName.text === ""
                                text: "Name it…"
                                font.family: Theme.uiFont; font.pixelSize: 13
                                color: Theme.muted
                            }
                            HoverHandler { cursorShape: Qt.IBeamCursor }
                        }
                        KitButton {
                            text: "Save current as preset"; icon: ""
                            enabled: Kit.project !== ""
                            onPressed: Kit.savePreset(presetName.text)
                        }
                    }
                }
            }
            PresetPane {
                Layout.preferredWidth: Math.max(340, Math.min(440, root.width * 0.31))
                Layout.fillHeight: true
                preset: Kit.openPreset
            }
        }
    }

    // Every change waits here until you say Apply
    DiffSheet {
        anchors.fill: parent
        plan: Kit.plan
    }
}
