import QtQuick
import QtQuick.Effects
import Quickshell
import qs.services
import qs.agents

// What one screen shows while locked: the wallpaper out of focus, the time,
// who is logged in, the password field and a quiet row of agent lamps.
Item {
    id: surface
    required property var lockRoot
    readonly property bool bad: lockRoot.note !== ""
    readonly property string userName: Quickshell.env("USER") || "you"

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Loaded small: blurring a small picture is cheap and looks the same.
    Image {
        id: picture
        anchors.fill: parent
        anchors.margins: -48          // the blur fades at its edges, keep them off screen
        source: surface.lockRoot.wallpaper ? "file://" + surface.lockRoot.wallpaper : ""
        sourceSize.width: 640
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }
    MultiEffect {
        anchors.fill: picture
        source: picture
        visible: picture.status === Image.Ready
        blurEnabled: true
        blur: 1
        blurMax: 40
    }
    Rectangle { anchors.fill: parent; color: Theme.alpha(Theme.bg, Theme.dark ? 0.4 : 0.5) }

    // A click anywhere brings the typing back to the password field.
    TapHandler { onTapped: input.forceActiveFocus() }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -30

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
            color: Theme.text
            font.family: Theme.uiFont; font.pixelSize: 132; font.weight: Font.Bold; font.letterSpacing: -3
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            color: Theme.accent
            font.family: Theme.uiFont; font.pixelSize: 24; font.weight: Font.DemiBold
        }

        Item { width: 1; height: 54 }

        // The owner: a round badge with their initial, then the name.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 68; height: 68; radius: 34
            color: Theme.accent
            border.width: 3; border.color: Theme.bg
            Text {
                anchors.centerIn: parent
                text: surface.userName.charAt(0).toUpperCase()
                color: Theme.bg
                font.family: Theme.uiFont; font.pixelSize: 30; font.weight: Font.Bold
            }
        }
        Item { width: 1; height: 12 }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: surface.userName
            color: Theme.text
            font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
        }
        Item { width: 1; height: 18 }

        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340; height: 56; radius: 28
            color: Theme.surface
            border.width: 2
            border.color: surface.bad ? Theme.needs : input.text.length > 0 ? Theme.accent : Theme.outline
            Behavior on border.color { ColorAnimation { duration: 160 } }
            transform: Translate { id: shove }

            Text {
                anchors { left: parent.left; leftMargin: 22; verticalCenter: parent.verticalCenter }
                text: ""
                color: surface.bad ? Theme.needs : Theme.muted
                font.family: Theme.iconFont; font.pixelSize: 17
            }
            Text {
                anchors.centerIn: parent
                visible: input.text.length === 0
                text: surface.lockRoot.checking ? "Checking…" : "Password"
                color: Theme.muted
                font.family: Theme.uiFont; font.pixelSize: 15
            }
            Row {
                anchors.centerIn: parent
                spacing: 8
                opacity: surface.lockRoot.checking ? 0.45 : 1
                Repeater {
                    model: Math.min(input.text.length, 14)   // more would spill out of the pill
                    Rectangle {
                        width: 10; height: 10; radius: 5
                        color: Theme.text
                        NumberAnimation on scale { from: 0; to: 1; duration: 160; easing.type: Easing.OutBack }
                    }
                }
            }
            // The real field is invisible; the dots above stand in for it.
            TextInput {
                id: input
                width: 1; height: 1; opacity: 0
                focus: true
                echoMode: TextInput.Password
                readOnly: surface.lockRoot.checking
                onTextEdited: surface.lockRoot.note = ""
                onAccepted: surface.lockRoot.submit(text)
                Keys.onEscapePressed: text = ""
                Component.onCompleted: forceActiveFocus()
            }
        }

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 1; height: 40
            Text {
                anchors.centerIn: parent
                text: surface.lockRoot.note
                color: Theme.needs
                font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold
            }
        }
    }

    Connections {
        target: surface.lockRoot
        function onFailuresChanged() { input.text = ""; shake.restart(); input.forceActiveFocus() }
        function onTyped(text) { input.text = text }
    }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: shove; property: "x"; to: -14; duration: 50 }
        NumberAnimation { target: shove; property: "x"; to: 12;  duration: 70 }
        NumberAnimation { target: shove; property: "x"; to: -8;  duration: 70 }
        NumberAnimation { target: shove; property: "x"; to: 0;   duration: 90; easing.type: Easing.OutBack }
    }

    // Agents at a glance: lamps and a count only. No prompts, no file names.
    readonly property string agentsLine: {
        const parts = []
        if (Agents.working.length)  parts.push(Agents.working.length + " working")
        if (Agents.needing.length)  parts.push(Agents.needing.length + (Agents.needing.length === 1 ? " needs you" : " need you"))
        if (Agents.finished.length) parts.push(Agents.finished.length + " done")
        const idle = Agents.count - Agents.working.length - Agents.needing.length - Agents.finished.length
        if (idle > 0) parts.push(idle + " idle")
        return parts.join("  ·  ")
    }
    Rectangle {
        visible: Agents.count > 0
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 56 }
        width: glance.implicitWidth + 36; height: 40; radius: 20
        color: Theme.panel
        border.width: 1; border.color: Theme.outline
        Row {
            id: glance
            anchors.centerIn: parent
            spacing: 12
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                Repeater {
                    model: Agents.sessions.slice(0, 12)
                    Lamp { required property var modelData; state_: modelData.state; size: 10 }
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: surface.agentsLine
                color: Theme.text
                font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
            }
        }
    }
}
