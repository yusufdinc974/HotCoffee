import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import qs.services
import qs.retro

// The login screen: the same retro panel as the lock, with a row for who,
// a row for which desktop, the password screen and the power buttons.
// Keys: Up / Down pick a row, Left / Right change it, typing always goes
// into the password, Enter logs in (or presses the power button picked).
Item {
    id: g
    readonly property string dir: Quickshell.env("HOTCOFFEE_GREETER_DIR") || Quickshell.shellDir + "/.."
    // Test runs outside greetd: the password "test" opens it, nothing is launched
    readonly property bool dry: Quickshell.env("HOTCOFFEE_DRY_RUN") === "1" || !Greetd.available

    property var cfg: ({})
    property var users: []            // [{ name, full }]
    property var sessions: []         // [{ id, name, exec, desktops }]
    property int userIndex: 0
    property int sessionIndex: 0
    property int row: 2               // 0 user, 1 desktop, 2 password, 3 power
    property int powerIndex: 0
    property string note: ""
    property bool bad: false          // the note is a failure: the field turns red
    property bool busy: false
    property int failures: 0
    readonly property var user: users[userIndex] ?? ({ name: cfg.user ?? "", full: "" })
    readonly property var session: sessions[sessionIndex] ?? null
    readonly property var power: [{ id: "reboot", name: "Restart", glyph: "" },
                                  { id: "poweroff", name: "Shut down", glyph: "" }]

    // ---------- what to offer ----------
    FileView {
        path: g.dir + "/greeter.json"
        onLoaded: { try { g.cfg = JSON.parse(text()) } catch (e) { } g.pickDefaults() }
    }
    FileView {
        path: "/etc/passwd"
        onLoaded: {
            const out = []
            for (const line of text().split("\n")) {
                const f = line.split(":")
                const uid = Number(f[2])
                if (f.length < 7 || uid < 1000 || uid >= 60000 || /(nologin|false)$/.test(f[6])) continue
                out.push({ name: f[0], full: (f[4] || "").split(",")[0] })
            }
            g.users = out
            g.pickDefaults()
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "for f in /usr/share/wayland-sessions/*.desktop; do [ -f \"$f\" ] || continue; " +
                  "grep -qi '^NoDisplay=true' \"$f\" && continue; " +
                  "printf '%s\\t%s\\t%s\\t%s\\n' \"$(basename \"$f\" .desktop)\" \"$(grep -m1 '^Name=' \"$f\" | cut -d= -f2-)\" " +
                  "\"$(grep -m1 '^Exec=' \"$f\" | cut -d= -f2-)\" \"$(grep -m1 '^DesktopNames=' \"$f\" | cut -d= -f2-)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const hide = g.cfg.hide_sessions ?? ["hyprland-uwsm"]
                g.sessions = text.trim().split("\n").filter(l => l).map(l => {
                    const f = l.split("\t")
                    return { id: f[0], name: f[1] || f[0], exec: f[2], desktops: f[3] || f[1] }
                }).filter(s => s.exec && !hide.includes(s.id))
                g.pickDefaults()
            }
        }
    }
    function pickDefaults() {
        const u = users.findIndex(x => x.name === cfg.user)
        if (u >= 0) userIndex = u
        const s = sessions.findIndex(x => x.id === (cfg.session ?? "hyprland"))
        if (s >= 0) sessionIndex = s
    }
    function step(list, i, by) { return list.length ? (i + by + list.length) % list.length : 0 }

    // ---------- logging in ----------
    function login() {
        if (busy || !session) return
        note = ""
        busy = true
        if (dry) { dryCheck.restart(); return }
        Greetd.createSession(user.name)
    }
    function fail(text) {
        busy = false
        note = text
        bad = true
        input.text = ""
        failures++
    }
    Timer {
        id: dryCheck
        interval: 600
        onTriggered: input.text === "test" ? (g.busy = false, g.note = "Test run: this would start " + g.session.name)
                                           : g.fail("That password did not work")
    }
    Connections {
        target: Greetd
        enabled: !g.dry
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) Greetd.respond(input.text)
            else if (error) g.note = message
        }
        function onAuthFailure(message) { g.fail(message || "That password did not work") }
        function onError(error) { g.fail("Login failed: " + error) }
        function onReadyToLaunch() {
            const s = g.session
            Greetd.launch(["sh", "-c", "exec " + s.exec],
                          ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=" + s.desktops, "XDG_SESSION_DESKTOP=" + s.id], true)
        }
    }

    // The start script waits for this: no file in time means the greeter broke,
    // and a plain text login takes over.
    Component.onCompleted: Quickshell.execDetached(["sh", "-c", "touch \"${XDG_RUNTIME_DIR:-/tmp}/hotcoffee-greeter-ok\""])

    // ---------- the look ----------
    SystemClock { id: clock; precision: SystemClock.Minutes }
    Rectangle { anchors.fill: parent; color: Theme.desk }
    Image {
        id: picture
        anchors.fill: parent
        visible: status === Image.Ready && (g.cfg.backdrop ?? "wallpaper") === "wallpaper"
        source: g.cfg.wallpaper ? "file://" + g.dir + "/" + g.cfg.wallpaper : ""
        sourceSize.width: 1600
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
    Rectangle { anchors.fill: parent; visible: picture.visible; color: Theme.alpha(Theme.desk, 0.5) }
    Pattern { anchors.fill: parent; visible: !picture.visible; pattern: Theme.pattern }

    TapHandler { onTapped: input.forceActiveFocus() }
    TextInput {
        id: input
        width: 1; height: 1; opacity: 0
        focus: true
        echoMode: TextInput.Password
        readOnly: g.busy
        onTextEdited: { g.note = ""; g.bad = false }
        Keys.onPressed: event => {
            const k = event.key
            if (k === Qt.Key_Up) g.row = Math.max(0, g.row - 1)
            else if (k === Qt.Key_Down || k === Qt.Key_Tab) g.row = Math.min(3, g.row + 1)
            else if (k === Qt.Key_Backtab) g.row = Math.max(0, g.row - 1)
            else if (k === Qt.Key_Left || k === Qt.Key_Right) {
                const by = k === Qt.Key_Left ? -1 : 1
                if (g.row === 0) g.userIndex = g.step(g.users, g.userIndex, by)
                else if (g.row === 1) g.sessionIndex = g.step(g.sessions, g.sessionIndex, by)
                else if (g.row === 3) g.powerIndex = g.step(g.power, g.powerIndex, by)
                else return
            }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                if (g.row === 3) Quickshell.execDetached(["systemctl", g.power[g.powerIndex].id])
                else g.login()
            }
            else if (k === Qt.Key_Escape) text = ""
            else return
            event.accepted = true
        }
        Component.onCompleted: forceActiveFocus()
    }
    Translate { id: shove }
    SequentialAnimation {
        id: shake
        NumberAnimation { target: shove; property: "x"; to: -14; duration: 50 }
        NumberAnimation { target: shove; property: "x"; to: 12;  duration: 70 }
        NumberAnimation { target: shove; property: "x"; to: -8;  duration: 70 }
        NumberAnimation { target: shove; property: "x"; to: 0;   duration: 90; easing.type: Easing.OutBack }
    }
    onFailuresChanged: shake.restart()

    // A row you can pick with Up / Down: an outline when picked, arrows when it changes with Left / Right
    component Picker: Item {
        id: picker
        property int index
        property string label
        property string value
        property string glyph
        property bool arrows: true
        readonly property bool on: g.row === index
        width: parent.width; height: 40
        Rectangle {
            anchors.fill: parent
            color: picker.on ? Theme.alpha(Theme.ink, 0.07) : "transparent"
            border.width: picker.on ? 3 : 0
            border.color: Theme.accent
        }
        Text {
            x: 14; anchors.verticalCenter: parent.verticalCenter
            text: picker.label
            color: Theme.muted
            font.family: Theme.uiFont; font.pixelSize: 13
        }
        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 10
            Text { visible: picker.arrows; text: "‹"; color: picker.on ? Theme.ink : Theme.muted
                   font.family: Theme.uiFont; font.pixelSize: 18 }
            Text { visible: picker.glyph !== ""; anchors.verticalCenter: parent.verticalCenter; text: picker.glyph; color: Theme.text
                   font.family: Theme.iconFont; font.pixelSize: 14 }
            Text { anchors.verticalCenter: parent.verticalCenter; text: picker.value; color: Theme.text
                   font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold }
            Text { visible: picker.arrows; text: "›"; color: picker.on ? Theme.ink : Theme.muted
                   font.family: Theme.uiFont; font.pixelSize: 18 }
        }
        TapHandler { onTapped: { g.row = picker.index; input.forceActiveFocus() } }
    }

    LockPanel {
        id: panel
        anchors.centerIn: parent
        width: 540; height: column.implicitHeight + titleHeight + padding * 2 - 6
        title: "welcome"
        tag: Qt.formatDateTime(clock.date, "ddd d MMM")

        Column {
            id: column
            width: parent.width
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, (g.cfg.clock24h ?? true) ? "HH:mm" : "h:mm AP")
                color: Theme.text
                font.family: Theme.uiFont; font.pixelSize: 104; font.weight: Font.Light; font.letterSpacing: -4
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                color: Theme.muted
                font.family: Theme.uiFont; font.pixelSize: 17
            }
            Item { width: 1; height: 26 }
            Picker { index: 0; label: "who"; value: g.user.full || g.user.name; glyph: ""; arrows: g.users.length > 1 }
            Item { width: 1; height: 6 }
            Picker { index: 1; label: "desktop"; value: g.session?.name ?? "…"; glyph: ""; arrows: g.sessions.length > 1 }
            Item { width: 1; height: 14 }
            Rectangle {
                width: parent.width; height: 48
                color: Theme.screen
                border.width: g.bad ? 2 : g.row === 2 ? 3 : Theme.line
                border.color: g.bad ? Theme.needs : g.row === 2 ? Theme.accent : Theme.ink
                transform: shove
                TapHandler { onTapped: { g.row = 2; input.forceActiveFocus() } }
                Text {
                    anchors { left: parent.left; leftMargin: 16; verticalCenter: parent.verticalCenter }
                    text: ""; color: Theme.screenText
                    font.family: Theme.iconFont; font.pixelSize: 16
                }
                Text {
                    anchors.centerIn: parent
                    visible: input.text.length === 0
                    text: g.busy ? "checking…" : "type your password"
                    color: Theme.screenText; opacity: 0.6
                    font.family: Theme.monoFont; font.pixelSize: 14
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: g.busy ? 0.45 : 1
                    Repeater {
                        model: Math.min(input.text.length, 16)
                        Rectangle { width: 10; height: 10; color: Theme.screenText
                                    NumberAnimation on scale { from: 0; to: 1; duration: 140; easing.type: Easing.OutBack } }
                    }
                }
            }
            Item {
                width: parent.width; height: 32
                Text {
                    anchors.centerIn: parent
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: g.note
                    color: g.bad ? Theme.needs : Theme.text
                    font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                }
            }
            Rectangle { width: parent.width; height: Theme.line; color: Theme.ink; opacity: 0.4 }
            Item { width: 1; height: 12 }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                Repeater {
                    model: g.power
                    Box {
                        required property var modelData
                        required property int index
                        readonly property bool on: g.row === 3 && g.powerIndex === index
                        width: 150; height: 34
                        drop: 2
                        fill: on ? Theme.ink : Theme.paper
                        Row {
                            anchors.centerIn: parent
                            spacing: 8
                            Text { text: modelData.glyph; color: parent.parent.on ? Theme.paper : Theme.ink
                                   font.family: Theme.iconFont; font.pixelSize: 13 }
                            Text { text: modelData.name; color: parent.parent.on ? Theme.paper : Theme.ink
                                   font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium }
                        }
                        TapHandler { onTapped: Quickshell.execDetached(["systemctl", modelData.id]) }
                    }
                }
            }
        }
    }

    // Key hints along the bottom
    Row {
        anchors { horizontalCenter: parent.horizontalCenter; top: panel.bottom; topMargin: 22 }
        spacing: 22
        Repeater {
            model: [["Enter", "log in"], ["↑ ↓", "pick a row"], ["← →", "change it"], ["Esc", "clear"]]
            Row {
                required property var modelData
                spacing: 6
                Rectangle {
                    width: k.implicitWidth + 12; height: 20
                    color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                    Text { id: k; anchors.centerIn: parent; text: modelData[0]; color: Theme.ink
                           font.family: Theme.monoFont; font.pixelSize: 11; font.weight: Font.DemiBold }
                }
                Text { anchors.verticalCenter: parent.verticalCenter; text: modelData[1]; color: Theme.text
                       font.family: Theme.uiFont; font.pixelSize: 12 }
            }
        }
    }
    Text {
        anchors { right: parent.right; bottom: parent.bottom; margins: 14 }
        visible: g.dry
        text: "test run · password \"test\""
        color: Theme.muted
        font.family: Theme.uiFont; font.pixelSize: 11
    }
}
