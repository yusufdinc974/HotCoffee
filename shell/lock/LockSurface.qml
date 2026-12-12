import QtQuick
import Quickshell
import qs.services
import qs.retro
import qs.agents

// What one screen shows while locked. Two views, switched with Left / Right:
//   plain  the clock, who is logged in and the password field, in one retro panel
//   watch  the agents board (kind, state, time, kind of step; nothing private)
//          with the clock and the password field along the bottom
// Every key goes to one hidden password field, whatever the view.
Item {
    id: surface
    required property var lockRoot
    readonly property bool bad: lockRoot.note !== ""
    readonly property bool watch: lockRoot.view === "watch"
    readonly property string userName: Quickshell.env("USER") || "you"
    readonly property int typed: input.text.length

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string timeText: Qt.formatDateTime(clock.date, Settings.clock24h ? "HH:mm" : "h:mm AP")
    readonly property string dateText: Qt.formatDateTime(clock.date, "dddd, d MMMM")

    // ---------- behind everything: the desk ----------
    Rectangle { anchors.fill: parent; color: Theme.desk }
    Image {
        id: picture
        anchors.fill: parent
        visible: Settings.lockBackdrop === "wallpaper" && status === Image.Ready
        source: surface.lockRoot.wallpaper ? "file://" + surface.lockRoot.wallpaper : ""
        sourceSize.width: 1280
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle {    // a flat veil in the desk's colour keeps the panels readable
        anchors.fill: parent
        visible: picture.visible
        color: Theme.alpha(Theme.desk, surface.watch ? 0.72 : 0.5)
    }
    Pattern {
        anchors.fill: parent
        visible: !picture.visible
        pattern: Theme.pattern
    }

    // A click anywhere brings the typing back to the password field.
    TapHandler { onTapped: input.forceActiveFocus() }

    // ---------- the one real field ----------
    TextInput {
        id: input
        width: 1; height: 1; opacity: 0
        focus: true
        echoMode: TextInput.Password
        readOnly: surface.lockRoot.checking
        onTextEdited: surface.lockRoot.note = ""
        onAccepted: surface.lockRoot.submit(text)
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Escape) text = ""
            else if ((k === Qt.Key_Left || k === Qt.Key_Right) && Agents.count > 0)
                surface.lockRoot.view = surface.watch ? "plain" : "watch"
            else if (k === Qt.Key_Up || k === Qt.Key_PageUp) board.scroll(-1)
            else if (k === Qt.Key_Down || k === Qt.Key_PageDown) board.scroll(1)
            else return
            event.accepted = true
        }
        Component.onCompleted: forceActiveFocus()
    }
    Connections {
        target: surface.lockRoot
        function onFailuresChanged() { input.text = ""; shake.restart(); input.forceActiveFocus() }
        function onTyped(text) { input.text = text }
    }
    Translate { id: shove }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: shove; property: "x"; to: -14; duration: 50 }
        NumberAnimation { target: shove; property: "x"; to: 12;  duration: 70 }
        NumberAnimation { target: shove; property: "x"; to: -8;  duration: 70 }
        NumberAnimation { target: shove; property: "x"; to: 0;   duration: 90; easing.type: Easing.OutBack }
    }

    // The field as you see it: a dark screen with a square for each letter.
    component PasswordScreen: Rectangle {
        implicitHeight: 46
        color: Theme.screen
        border.width: surface.bad ? 2 : Theme.line
        border.color: surface.bad ? Theme.needs : Theme.ink
        transform: shove
        Text {
            anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
            text: ""
            color: surface.bad ? Theme.needs : Theme.screenText
            font.family: Theme.iconFont; font.pixelSize: 16
        }
        Text {
            anchors.centerIn: parent
            visible: surface.typed === 0
            text: surface.lockRoot.checking ? "checking…" : "type your password"
            color: Theme.screenText; opacity: 0.6
            font.family: Theme.monoFont; font.pixelSize: 14
        }
        Row {
            anchors.centerIn: parent
            spacing: 8
            opacity: surface.lockRoot.checking ? 0.45 : 1
            Repeater {
                model: Math.min(surface.typed, 16)
                Rectangle {
                    width: 10; height: 10
                    color: Theme.screenText
                    NumberAnimation on scale { from: 0; to: 1; duration: 140; easing.type: Easing.OutBack }
                }
            }
        }
        Rectangle {   // a blinking block cursor after the squares
            anchors.verticalCenter: parent.verticalCenter
            x: parent.width / 2 + (Math.min(surface.typed, 16) * 18 - 8) / 2 + 6
            visible: surface.typed > 0 && !surface.lockRoot.checking
            width: 3; height: 18
            color: Theme.screenText
            SequentialAnimation on opacity {
                loops: Animation.Infinite
                NumberAnimation { to: 0; duration: 500 }
                NumberAnimation { to: 1; duration: 500 }
            }
        }
    }
    component Hint: Row {
        property string keys
        property string word
        spacing: 6
        Rectangle {
            width: keyText.implicitWidth + 12; height: 20
            color: Theme.paper
            border.width: Theme.line; border.color: Theme.ink
            Text { id: keyText; anchors.centerIn: parent; text: parent.parent.keys; color: Theme.ink
                   font.family: Theme.monoFont; font.pixelSize: 11; font.weight: Font.DemiBold }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; text: parent.word; color: Theme.text
               font.family: Theme.uiFont; font.pixelSize: 12 }
    }

    // ---------- plain: one panel in the middle ----------
    LockPanel {
        id: plain
        visible: !surface.watch
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -20
        width: 520; height: plainColumn.implicitHeight + titleHeight + padding * 2 - 6
        title: "locked"
        tag: Agents.count > 0 ? surface.agentsLine : ""

        Column {
            id: plainColumn
            width: parent.width
            spacing: 0
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: surface.timeText
                color: Theme.text
                font.family: Theme.uiFont; font.pixelSize: 112; font.weight: Font.Light; font.letterSpacing: -4
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: surface.dateText
                color: Theme.muted
                font.family: Theme.uiFont; font.pixelSize: 18
            }
            Item { width: 1; height: 30 }
            Rectangle { width: parent.width; height: Theme.line; color: Theme.ink; opacity: 0.4 }
            Item { width: 1; height: 26 }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                Box {
                    width: 40; height: 40
                    fill: Theme.fill(3); drop: 2
                    Text { anchors.centerIn: parent; text: surface.userName.charAt(0).toUpperCase(); color: Theme.ink
                           font.family: Theme.monoFont; font.pixelSize: 20; font.weight: Font.DemiBold }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: surface.userName
                    color: Theme.text
                    font.family: Theme.uiFont; font.pixelSize: 18; font.weight: Font.DemiBold
                }
            }
            Item { width: 1; height: 18 }
            PasswordScreen { width: parent.width }
            Item {
                width: parent.width; height: 34
                Text {
                    anchors.centerIn: parent
                    text: surface.lockRoot.note
                    color: Theme.needs
                    font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                }
            }
        }
    }
    Row {
        visible: !surface.watch
        anchors { horizontalCenter: parent.horizontalCenter; top: plain.bottom; topMargin: 22 }
        spacing: 22
        Hint { keys: "Enter"; word: "unlock" }
        Hint { keys: "Esc"; word: "clear" }
        Hint { visible: Agents.count > 0; keys: "← →"; word: "agents board" }
    }

    // ---------- watch: the agents board ----------
    // Main agents first, by what they need: you, then working, then the rest.
    readonly property var order: ({ needs: 0, working: 1, error: 2, lost: 2, done: 3, idle: 4 })
    readonly property var shown: Agents.sessions.slice().sort((a, b) =>
        (order[a.state] ?? 5) - (order[b.state] ?? 5) || (a.started ?? 0) - (b.started ?? 0))
    // "Claude 1", "Codex 2", or the project's name when you allow it
    function nameOf(s, i) {
        const base = Agents.plainName(s)
        if (Settings.lockShowProjects && s.project) return base + " · " + s.project
        const same = shown.filter(x => Agents.plainName(x) === base)
        return same.length > 1 ? base + " " + (same.findIndex(x => x.key === s.key) + 1) : base
    }
    readonly property string agentsLine: {
        const parts = []
        if (Agents.working.length)  parts.push(Agents.working.length + " working")
        if (Agents.needing.length)  parts.push(Agents.needing.length + (Agents.needing.length === 1 ? " needs you" : " need you"))
        if (Agents.finished.length) parts.push(Agents.finished.length + " done")
        const idle = Agents.count - Agents.working.length - Agents.needing.length - Agents.finished.length
        if (idle > 0) parts.push(idle + " idle")
        return parts.join(" · ")
    }

    LockPanel {
        id: board
        visible: surface.watch
        anchors.horizontalCenter: parent.horizontalCenter
        y: 64 + Math.max(0, (parent.height - 64 - 210 - height) / 2)   // in the middle of the space above the clock row
        width: Math.min(parent.width - 120, 1440)
        // as tall as the cards need, up to the clock row
        height: Math.min(parent.height - 64 - 210, Math.max(grid.implicitHeight + Theme.drop, 120) + titleHeight + padding * 2 + 34)
        title: "agents at work"
        tag: surface.agentsLine
        titleFill: Agents.needing.length > 0 ? Theme.needs : Theme.titleFill

        readonly property int cols: width > 1300 ? 3 : width > 820 ? 2 : 1
        readonly property int gap: 18
        function scroll(by) { flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + by * 186)) }

        Text {
            visible: Agents.count === 0
            anchors.centerIn: parent
            text: "No agents are running."
            color: Theme.muted
            font.family: Theme.uiFont; font.pixelSize: 18
        }
        Flickable {
            id: flick
            anchors.fill: parent
            anchors.bottomMargin: 34
            clip: true
            contentHeight: grid.implicitHeight + Theme.drop
            Behavior on contentY { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Flow {
                id: grid
                width: flick.width - Theme.drop
                spacing: board.gap
                Repeater {
                    model: surface.shown
                    AgentCard {
                        required property var modelData
                        required property int index
                        s: modelData
                        name: surface.nameOf(modelData, index)
                        tone: (modelData.hue ?? index) + 1
                        width: (grid.width - board.gap * (board.cols - 1)) / board.cols
                        height: implicitHeight
                    }
                }
            }
        }
        Row {
            anchors { left: parent.left; bottom: parent.bottom }
            spacing: 8
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ""
                color: Theme.muted
                font.family: Theme.iconFont; font.pixelSize: 13
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Nothing is stopped while the screen is locked."
                      + (surface.lockRoot.holdWanted === "" ? ""
                         : surface.lockRoot.holdWanted === "sleep" ? " The laptop will not sleep while agents work."
                         : " The laptop stays awake and this board stays on while agents work.")
                color: Theme.muted
                font.family: Theme.uiFont; font.pixelSize: 12
            }
        }
        Row {   // what the little squares on each card mean
            anchors { right: more.visible ? more.left : parent.right; rightMargin: more.visible ? 18 : 0; bottom: parent.bottom }
            spacing: 14
            Repeater {
                model: [["edit", "writing"], ["run", "command"], ["test", "tests"], ["look", "reading"], ["helper", "helpers"]]
                Row {
                    required property var modelData
                    spacing: 5
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 12
                                color: AgentKinds.color(parent.modelData[0]); border.width: Theme.line; border.color: Theme.ink }
                    Text { text: parent.modelData[1]; color: Theme.muted; font.family: Theme.uiFont; font.pixelSize: 12 }
                }
            }
        }
        Text {
            id: more
            anchors { right: parent.right; bottom: parent.bottom }
            visible: flick.contentHeight > flick.height + 6
            text: "↑ ↓ more"
            color: Theme.muted
            font.family: Theme.uiFont; font.pixelSize: 12
        }
    }

    // Along the bottom: the time on the left, the password on the right
    Box {
        id: clockBox
        visible: surface.watch
        anchors { left: board.left; bottom: parent.bottom; bottomMargin: 48 }
        width: clockText.implicitWidth + 56; height: 112
        Text {
            id: clockText
            x: 28; y: 6
            text: surface.timeText
            color: Theme.text
            font.family: Theme.uiFont; font.pixelSize: 64; font.weight: Font.Light; font.letterSpacing: -2
        }
        Text {
            x: 30; anchors.bottom: parent.bottom; anchors.bottomMargin: 12
            text: surface.dateText
            color: Theme.muted
            font.family: Theme.uiFont; font.pixelSize: 14
        }
    }
    LockPanel {
        visible: surface.watch
        anchors { right: board.right; bottom: parent.bottom; bottomMargin: 48 }
        width: 460; height: 112 + 0
        padding: 14
        title: "locked · " + surface.userName
        tag: ""
        PasswordScreen { width: parent.width }
        Text {
            anchors { left: parent.left; bottom: parent.bottom; bottomMargin: -4 }
            text: surface.lockRoot.note
            color: Theme.needs
            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
        }
    }
    Row {
        visible: surface.watch
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 18 }
        spacing: 22
        Hint { keys: "Enter"; word: "unlock" }
        Hint { keys: "Esc"; word: "clear" }
        Hint { keys: "← →"; word: "clock" }
    }
}
