import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import qs.services
import qs.agents

// Meeting mode: a clear "In a meeting" chip with the state of the microphone
// and the camera. Nothing is recorded; it only says what is on.
PanelWindow {
    id: win
    // Away from the bar: at the bottom, or at the top when the bar is down there
    readonly property bool atTop: (Settings.bar.position ?? "top") === "bottom"
    anchors.top: atTop
    anchors.bottom: !atTop
    implicitWidth: 520
    implicitHeight: 68
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Modes.mode === "meeting"
    WlrLayershell.namespace: Theme.riceId + "-meeting"
    WlrLayershell.layer: WlrLayer.Top
    mask: Region { item: chip }

    readonly property var mic: Pipewire.defaultAudioSource
    PwObjectTracker { objects: win.mic ? [win.mic] : [] }
    readonly property bool micLive: !!win.mic?.audio && !win.mic.audio.muted

    // The camera driver counts who has the camera open; nothing else is read.
    property bool camLive: false
    Process {
        id: camCheck
        command: ["sh", "-c", "awk '$1 == \"uvcvideo\" { print $3 }' /proc/modules"]
        stdout: StdioCollector { onStreamFinished: win.camLive = parseInt(text) > 0 }
    }
    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true
        running: win.visible
        onTriggered: camCheck.running = true
    }

    readonly property int minutes: Math.floor(Math.max(0, Modes.now - Modes.since) / 60)

    component Light: Rectangle {
        property string glyph
        property bool live: false
        property color tint: Theme.done
        anchors.verticalCenter: parent.verticalCenter
        width: 28; height: 28; border.width: Theme.line; border.color: Theme.ink
        color: live ? tint : Theme.fill(4)
        Behavior on color { ColorAnimation { duration: 180 } }
        Text {
            anchors.centerIn: parent
            text: parent.glyph
            font.family: Theme.iconFont; font.pixelSize: 13
            color: parent.live ? Theme.ink : Theme.muted
        }
    }

    Rectangle {
        id: chip
        anchors.horizontalCenter: parent.horizontalCenter
        y: (parent.height - height) / 2
        width: row.implicitWidth + 24; height: 44
        color: Theme.paper
        border.width: 2; border.color: Theme.ink

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 10
            Rectangle {     // the "on air" light
                anchors.verticalCenter: parent.verticalCenter
                width: 10; height: 10; border.width: Theme.line; border.color: Theme.ink
                color: Theme.needs
                SequentialAnimation on opacity {
                    running: win.visible; loops: Animation.Infinite
                    NumberAnimation { to: 0.3; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1;   duration: 900; easing.type: Easing.InOutSine }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "In a meeting"
                font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: win.minutes > 0 || Modes.until > 0
                text: Modes.until > 0 ? Modes.remainingText + " left" : win.minutes + " min"
                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                color: Theme.muted
            }
            Light { glyph: win.micLive ? "" : ""; live: win.micLive; tint: Theme.done }
            Light { glyph: ""; live: win.camLive; tint: Theme.needs }
            PillButton {
                anchors.verticalCenter: parent.verticalCenter
                text: "End"
                onPressed: Modes.set("normal")
            }
        }
    }
}
