import QtQuick
import QtQuick.Layouts
import qs.services

// "This will change .mcp.json: ...". Every change waits here, file by file,
// until you press Apply. Cancel writes nothing.
Item {
    id: sheet
    property var plan: null
    readonly property var verbs: ({ create: "This will create ", change: "This will change ", remove: "This will remove ", link: "This will add " })

    visible: opacity > 0
    opacity: plan ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 180 } }

    Rectangle {   // the panel behind dims
        anchors.fill: parent
        radius: 0
        color: Theme.alpha(Theme.bg, 0.78)
        TapHandler { onTapped: Kit.cancel() }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - 80, 920)
        height: Math.min(parent.height - 60, body.implicitHeight + 190)
        radius: 0
        color: Theme.surface
        border.width: 2; border.color: Theme.accent
        scale: sheet.plan ? 1 : 0.96
        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
        TapHandler {}

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 26
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                KindTile { glyph: sheet.plan && sheet.plan.kind === "undo" ? "" : ""; tint: Theme.accent; size: 46 }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: sheet.plan ? sheet.plan.label : ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 19; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        text: sheet.plan ? "Nothing is written yet. " + sheet.plan.changes.length
                              + (sheet.plan.changes.length === 1 ? " file" : " files") + " would change:" : ""
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                }
            }

            Flickable {
                Layout.fillWidth: true; Layout.fillHeight: true
                contentHeight: body.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: body
                    width: parent.width
                    spacing: 12
                    Repeater {
                        model: sheet.plan ? sheet.plan.changes : []
                        ColumnLayout {
                            id: file
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 6
                            RowLayout {
                                spacing: 10
                                Text {
                                    text: sheet.verbs[file.modelData.action]
                                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                                Text {
                                    text: file.modelData.display
                                    font.family: Theme.monoFont; font.pixelSize: 13; font.weight: Font.Bold
                                    color: Theme.dark ? Theme.accent : Qt.darker(Theme.accent, 1.3)
                                }
                                Text {
                                    text: "+" + file.modelData.added + (file.modelData.removed > 0 ? "  −" + file.modelData.removed : "")
                                    font.family: Theme.monoFont; font.pixelSize: 12
                                    color: Theme.muted
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: lines.implicitHeight + 16
                                radius: 0
                                color: Theme.alpha(Theme.text, 0.05)
                                border.width: 1; border.color: Theme.ink
                                clip: true
                                Column {
                                    id: lines
                                    y: 8
                                    width: parent.width
                                    Repeater {
                                        // the first "@" only says where the change starts; later ones mark a gap
                                        model: file.modelData.lines.slice(1, 61)
                                        Rectangle {
                                            id: line
                                            required property var modelData
                                            readonly property color mark: modelData.k === "+" ? Theme.done : Theme.needs
                                            width: lines.width
                                            height: modelData.k === "@" ? 14 : 19
                                            color: modelData.k === "+" || modelData.k === "-" ? Theme.alpha(mark, 0.18) : "transparent"
                                            Text {
                                                x: 12
                                                anchors.verticalCenter: parent.verticalCenter
                                                visible: line.modelData.k === "+" || line.modelData.k === "-"
                                                text: line.modelData.k === "+" ? "+" : "−"
                                                font.family: Theme.monoFont; font.pixelSize: 12; font.weight: Font.Bold
                                                color: Theme.dark ? line.mark : Qt.darker(line.mark, 1.5)
                                            }
                                            Text {
                                                x: 32
                                                width: parent.width - 44
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: line.modelData.k === "@" ? "⋯" : line.modelData.s
                                                elide: Text.ElideRight
                                                textFormat: Text.PlainText
                                                font.family: Theme.monoFont; font.pixelSize: 12
                                                color: line.modelData.k === " " || line.modelData.k === "@" ? Theme.muted : Theme.text
                                            }
                                        }
                                    }
                                    Text {
                                        x: 32
                                        visible: file.modelData.lines.length > 61
                                        text: "… and " + (file.modelData.lines.length - 61) + " more lines"
                                        font.family: Theme.uiFont; font.pixelSize: 12
                                        color: Theme.muted
                                    }
                                }
                            }
                        }
                    }
                    Repeater {
                        model: sheet.plan ? sheet.plan.notes : []
                        Text {
                            required property string modelData
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: "  " + modelData
                            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                            color: Theme.text
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: "A copy of every file is kept first, so Undo can put it back."
                    font.family: Theme.uiFont; font.pixelSize: 12
                    color: Theme.muted
                }
                KitButton { text: "Cancel"; onPressed: Kit.cancel() }
                KitButton { text: "Apply"; icon: ""; primary: true; onPressed: Kit.apply() }
            }
        }
    }
}
