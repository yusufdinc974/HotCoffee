import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// School: today's timetable and what is coming up this week (from the
// calendar), with Teams, your notes and Meeting mode one click away.
// Super + Shift + C.
FloatingWindow {
    id: win
    title: "HotCoffee School"
    implicitWidth: 760; implicitHeight: 520
    minimumSize: Qt.size(560, 400)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property string notes: ""

    IpcHandler {
        target: "school"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
    }
    onVisibleChanged: if (visible) { Calendar.refresh(); folder.running = true; body.forceActiveFocus() }

    Process {
        id: folder
        command: [Theme.riceId, "note", "list"]
        stdout: StdioCollector { onStreamFinished: { try { win.notes = JSON.parse(text).folder } catch (e) {} } }
    }

    // the next seven days after today, each with its events
    readonly property var week: {
        const out = []
        const now = new Date()
        for (let i = 1; i <= 7; i++) {
            const d = new Date(now.getFullYear(), now.getMonth(), now.getDate() + i)
            const evs = Calendar.on(Calendar.iso(d))
            if (evs.length > 0) out.push({ day: i === 1 ? "Tomorrow" : Qt.formatDate(d, "dddd d"), events: evs })
        }
        return out
    }
    function sh(line, arg) { Quickshell.execDetached(["sh", "-c", line, "sh", arg ?? ""]) }

    Window {
        anchors.fill: parent
        framed: false
        title: "School"
        titleFill: Theme.fill(4)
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
                spacing: 12

                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Button { text: "Teams"; fill: Theme.fill(4); onClicked: win.sh("command -v teams-for-linux >/dev/null && exec teams-for-linux || exec xdg-open https://teams.microsoft.com") }
                    Button { text: "Notes"; onClicked: win.sh("mkdir -p \"$1\"; command -v obsidian >/dev/null && exec obsidian || exec xdg-open \"$1\"", win.notes) }
                    Button { text: "Quick note"; onClicked: Quickshell.execDetached([Theme.riceId, "note", "open"]) }
                    Button { text: Modes.mode === "meeting" ? "End meeting" : "Meeting mode"; onClicked: Quickshell.execDetached([Theme.riceId, "mode", Modes.mode === "meeting" ? "normal" : "meeting"]) }
                    Button { text: "Calendar"; onClicked: Quickshell.execDetached([Theme.riceId, "cal", "open"]) }
                }

                RowLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 12

                    // ---------- today, as a timetable ----------
                    Box {
                        Layout.fillHeight: true; Layout.preferredWidth: 340
                        fill: Theme.mix(Theme.paper, Theme.fill(4), 0.3)
                        Text {
                            id: todayTitle
                            x: 12; y: 10
                            text: "Today  ·  " + Qt.formatDate(new Date(), "dddd d MMMM")
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.ink
                        }
                        ListView {
                            anchors { left: parent.left; right: parent.right; top: todayTitle.bottom; bottom: parent.bottom; margins: 12 }
                            clip: true
                            spacing: 6
                            model: Calendar.today
                            delegate: Rectangle {
                                id: lesson
                                required property var modelData
                                readonly property bool done: Calendar.over(modelData)
                                width: ListView.view.width; height: 44
                                color: done ? Theme.alpha(Theme.ink, 0.04) : Theme.paper
                                border.width: 1; border.color: Theme.ink
                                opacity: done ? 0.6 : 1
                                Rectangle { width: 52; height: parent.height; color: Theme.ink
                                    Text {
                                        anchors.centerIn: parent
                                        text: lesson.modelData.all_day ? "all\nday" : lesson.modelData.start
                                        horizontalAlignment: Text.AlignHCenter
                                        font.family: Theme.monoFont; font.pixelSize: 12
                                        color: Theme.paper
                                    }
                                }
                                Column {
                                    anchors { left: parent.left; leftMargin: 62; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                    Text { width: parent.width; text: lesson.modelData.title; elide: Text.ElideRight; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.ink }
                                    Text { width: parent.width; text: Calendar.when(lesson.modelData) + (lesson.done ? "  ·  over" : ""); elide: Text.ElideRight; font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted }
                                }
                            }
                            Column {
                                visible: Calendar.today.length === 0
                                anchors.centerIn: parent
                                spacing: 6
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Nothing on the timetable"; font.family: Theme.uiFont; font.pixelSize: 14; color: Theme.ink }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Add your classes in the Calendar (Super + C)."; font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted }
                            }
                        }
                    }

                    // ---------- the week ahead ----------
                    Box {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        Text {
                            id: weekTitle
                            x: 12; y: 10
                            text: "Coming up"
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.ink
                        }
                        ListView {
                            anchors { left: parent.left; right: parent.right; top: weekTitle.bottom; bottom: parent.bottom; margins: 12 }
                            clip: true
                            spacing: 10
                            model: win.week
                            delegate: Column {
                                id: day
                                required property var modelData
                                width: ListView.view.width
                                spacing: 3
                                Text { text: day.modelData.day; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.accent }
                                Repeater {
                                    model: day.modelData.events
                                    Text {
                                        required property var modelData
                                        width: day.width
                                        text: (modelData.all_day ? "      " : modelData.start + " ") + modelData.title
                                        elide: Text.ElideRight
                                        font.family: Theme.monoFont; font.pixelSize: 12
                                        color: Theme.ink
                                    }
                                }
                            }
                            Text {
                                visible: win.week.length === 0
                                anchors.centerIn: parent
                                text: "A free week ahead."
                                font.family: Theme.uiFont; font.pixelSize: 13
                                color: Theme.muted
                            }
                        }
                    }
                }
            }
        }
    }
}
