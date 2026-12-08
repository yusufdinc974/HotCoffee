import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import qs.services

// The island: a pill at the top centre that grows when there is something
// to show. For now: the date, and what is playing. Agents arrive next.
PanelWindow {
    id: win
    anchors.top: true
    implicitWidth: 520
    implicitHeight: 220
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: Theme.riceId + "-island"
    WlrLayershell.layer: WlrLayer.Top

    mask: Region { item: pill }

    readonly property var player: {
        const all = Mpris.players.values
        return all.find(p => p.isPlaying) ?? all[0] ?? null
    }
    readonly property bool hasMedia: player !== null && (player.trackTitle ?? "") !== ""
    property bool pinned: false          // held open from a keybind
    property bool open: hover.hovered || pinned

    IpcHandler {
        target: "island"
        function toggle(): void { win.pinned = !win.pinned }
        function open(): void   { win.pinned = true }
        function close(): void  { win.pinned = false }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        y: Settings.barMargin
        width: win.open ? 400 : Math.max(120, collapsed.implicitWidth + 32)
        height: win.open ? expanded.implicitHeight + 28 : Settings.barHeight
        radius: win.open ? 24 : Math.min(Settings.barRadius, Settings.barHeight / 2)
        color: Theme.panel
        border.width: 1
        border.color: Theme.outline
        clip: true

        Behavior on width  { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
        Behavior on radius { NumberAnimation { duration: 300 } }

        HoverHandler { id: hover }

        // Collapsed: one quiet line
        Row {
            id: collapsed
            anchors.horizontalCenter: parent.horizontalCenter
            y: (Settings.barHeight - height) / 2
            spacing: 8
            opacity: win.open ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 160 } }

            Rectangle {
                width: 8; height: 8; radius: 4
                anchors.verticalCenter: parent.verticalCenter
                color: win.hasMedia && win.player.isPlaying ? Theme.accent : Theme.muted
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: win.hasMedia ? win.player.trackTitle : Qt.formatDateTime(clock.date, "ddd d MMM")
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 260)
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
                color: Theme.text
            }
        }

        // Expanded: clock, then now playing
        ColumnLayout {
            id: expanded
            x: 20; y: 14
            width: 360
            spacing: 12
            opacity: win.open ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
                    font.family: Theme.uiFont; font.pixelSize: 30; font.weight: Font.DemiBold
                    color: Theme.text
                }
                Item { Layout.fillWidth: true }
                Column {
                    Layout.alignment: Qt.AlignVCenter
                    Text {
                        anchors.right: parent.right
                        text: Qt.formatDateTime(clock.date, "dddd")
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                        color: Theme.accent
                    }
                    Text {
                        anchors.right: parent.right
                        text: Qt.formatDateTime(clock.date, "d MMMM yyyy")
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.outline }

            // Now playing
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: win.hasMedia

                Rectangle {
                    width: 44; height: 44; radius: 10
                    color: Theme.faint
                    clip: true
                    Image {
                        anchors.fill: parent
                        source: win.player?.trackArtUrl ?? ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        width: parent.width
                        text: win.player?.trackTitle ?? ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        width: parent.width
                        text: win.player?.trackArtist ?? ""
                        elide: Text.ElideRight
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
                Row {
                    spacing: 4
                    component MediaButton: Rectangle {
                        property string glyph
                        property bool primary: false
                        signal pressed()
                        width: 30; height: 30; radius: 15
                        color: primary ? Theme.accent : (mb.hovered ? Theme.faint : "transparent")
                        Text {
                            anchors.centerIn: parent
                            text: parent.glyph
                            font.family: Theme.iconFont; font.pixelSize: 13
                            color: parent.primary ? Theme.bg : Theme.text
                        }
                        HoverHandler { id: mb; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: parent.pressed() }
                    }
                    MediaButton { glyph: ""; onPressed: win.player?.previous() }
                    MediaButton { glyph: win.player?.isPlaying ? "" : ""; primary: true; onPressed: win.player?.togglePlaying() }
                    MediaButton { glyph: ""; onPressed: win.player?.next() }
                }
            }

            Text {
                visible: !win.hasMedia
                text: "Nothing playing"
                font.family: Theme.uiFont; font.pixelSize: 13
                color: Theme.muted
            }
        }
    }
}
