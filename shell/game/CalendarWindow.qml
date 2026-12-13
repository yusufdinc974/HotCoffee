import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.retro

// The Calendar: a month on the left, the picked day on the right with a
// little form to add something. Plain .ics files through khal. Super + C.
FloatingWindow {
    id: cal
    title: "HotCoffee Calendar"
    implicitWidth: 760; implicitHeight: 520
    minimumSize: Qt.size(600, 420)
    color: Theme.paper
    visible: shown
    ShownSync { owner: cal }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property date month: new Date()
    property string picked: Calendar.todayIso
    function shift(n) { month = new Date(month.getFullYear(), month.getMonth() + n, 1) }

    IpcHandler {
        target: "calendar"
        function toggle(): void { cal.shown = !cal.shown }
        function open(): void   { cal.shown = true }
        function close(): void  { cal.shown = false }
    }
    onVisibleChanged: if (visible) { Calendar.refresh(); body.forceActiveFocus() }

    // the 42 days shown: Monday first
    readonly property var cells: {
        const first = new Date(month.getFullYear(), month.getMonth(), 1)
        const back = (first.getDay() + 6) % 7
        const out = []
        for (let i = 0; i < 42; i++) {
            const d = new Date(first.getFullYear(), first.getMonth(), 1 - back + i)
            out.push({ iso: Calendar.iso(d), day: d.getDate(), inMonth: d.getMonth() === first.getMonth() })
        }
        return out
    }

    Window {
        anchors.fill: parent
        framed: false
        title: "Calendar"
        fill: Theme.paper
        padding: 0
        onClosed: cal.shown = false
        onTitleDragged: cal.startSystemMove()

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: cal.shown = false
            // months: PgUp / PgDn anywhere, or Left / Right before a day is picked
            Keys.onLeftPressed: event => { if (body.activeFocus) cal.shift(-1); else event.accepted = false }
            Keys.onRightPressed: event => { if (body.activeFocus) cal.shift(1); else event.accepted = false }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_PageUp) cal.shift(-1)
                else if (event.key === Qt.Key_PageDown) cal.shift(1)
                else return
                event.accepted = true
            }

            RowLayout {
                anchors.fill: parent; anchors.margins: 14
                spacing: 14

                // ---------- the month ----------
                Box {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 380
                    fill: Theme.fill(4)
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 12
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Button { text: "<"; onClicked: cal.shift(-1) }
                            Text {
                                Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                                text: Qt.formatDate(cal.month, "MMMM yyyy")
                                font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold; color: Theme.ink
                            }
                            Button { text: ">"; onClicked: cal.shift(1) }
                        }
                        GridLayout {
                            Layout.fillWidth: true; Layout.fillHeight: true
                            columns: 7; columnSpacing: 3; rowSpacing: 3
                            Repeater {
                                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                                Text {
                                    required property string modelData
                                    Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter
                                    text: modelData; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.7
                                }
                            }
                            Repeater {
                                model: cal.cells
                                Rectangle {
                                    id: cell
                                    required property var modelData
                                    readonly property bool isToday: modelData.iso === Calendar.todayIso
                                    readonly property bool isPicked: modelData.iso === cal.picked
                                    readonly property int count: Calendar.on(modelData.iso).length
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    color: isPicked ? Theme.ink : isToday ? Theme.paper : "transparent"
                                    border.width: isToday || isPicked ? Theme.line : 0
                                    border.color: Theme.ink
                                    opacity: modelData.inMonth ? 1 : 0.4
                                    Text {
                                        x: 5; y: 3
                                        text: cell.modelData.day
                                        font.family: Theme.monoFont; font.pixelSize: 11
                                        color: cell.isPicked ? Theme.paper : Theme.ink
                                    }
                                    Row {
                                        anchors.bottom: parent.bottom; anchors.bottomMargin: 4; x: 5
                                        spacing: 2
                                        Repeater {
                                            model: Math.min(cell.count, 4)
                                            Rectangle { width: 5; height: 5; color: cell.isPicked ? Theme.paper : Theme.needs; border.width: Theme.line; border.color: Theme.ink }
                                        }
                                    }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    activeFocusOnTab: true
                                    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { cal.picked = cell.modelData.iso; event.accepted = true } }
                                    FocusRing {}
                                    TapHandler { onTapped: cal.picked = cell.modelData.iso }
                                }
                            }
                        }
                    }
                }

                // ---------- the picked day ----------
                ColumnLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    spacing: 10
                    Text {
                        text: cal.picked === Calendar.todayIso ? "Today" : Qt.formatDate(Date.fromLocaleString(Qt.locale(), cal.picked, "yyyy-MM-dd"), "dddd d MMMM")
                        font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: Theme.ink
                    }
                    Text {
                        visible: Calendar.error !== ""
                        Layout.fillWidth: true; wrapMode: Text.Wrap
                        text: Calendar.error
                        font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.needs
                    }
                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true
                        clip: true; spacing: 8
                        model: Calendar.on(cal.picked)
                        delegate: Box {
                            id: ev
                            required property var modelData
                            required property int index
                            width: ListView.view.width - 4
                            implicitHeight: 46
                            fill: Theme.fill(index % 5)
                            drop: 3
                            opacity: Calendar.over(modelData) ? 0.6 : 1
                            Column {
                                x: 10; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 40
                                Text { text: Calendar.when(ev.modelData) + (ev.modelData.calendar !== "local" ? "  ·  " + ev.modelData.calendar : ""); font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.75 }
                                Text { width: parent.width; elide: Text.ElideRight; text: ev.modelData.title; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.ink }
                            }
                            Text {
                                visible: ev.modelData.calendar === "local"
                                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                                text: "×"; font.family: Theme.monoFont; font.pixelSize: 14
                                color: delHover.hovered ? Theme.needs : Theme.ink
                                HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
                                activeFocusOnTab: true
                                Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Calendar.remove(ev.modelData.uid); event.accepted = true } }
                                FocusRing {}
                                TapHandler { onTapped: Calendar.remove(ev.modelData.uid) }
                            }
                        }
                        Text {
                            visible: parent.count === 0
                            text: "Nothing planned."
                            font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted
                        }
                    }
                    // add to the picked day
                    Box {
                        Layout.fillWidth: true
                        implicitHeight: form.implicitHeight + 20
                        fill: Theme.paper
                        drop: 0
                        ColumnLayout {
                            id: form
                            x: 10; y: 10; width: parent.width - 20
                            spacing: 8
                            Field { id: what; Layout.fillWidth: true; hint: "Add to this day: what is it?"; onAccepted: addIt() }
                            RowLayout {
                                spacing: 8
                                Field { id: from; implicitWidth: 64; hint: "09:00"; onAccepted: addIt() }
                                Text { text: "to"; font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.ink }
                                Field { id: till; implicitWidth: 64; hint: "10:00"; onAccepted: addIt() }
                                Item { Layout.fillWidth: true }
                                Button { text: "Add"; fill: Theme.fill(2); onClicked: addIt() }
                            }
                            Text {
                                text: cal.badTime ? "Times look like 09:30 (00:00 to 23:59)." : "No time: all day."
                                font.family: Theme.uiFont; font.pixelSize: 10
                                color: cal.badTime ? Theme.needs : Theme.muted
                            }
                        }
                    }
                }
            }
        }
    }
    property bool badTime: false   // a typed time that is not one
    function addIt() {
        if (what.text.trim() === "") return
        const ok = t => { const m = /^(\d{1,2}):(\d{2})$/.exec(t.trim()); return !!m && +m[1] < 24 && +m[2] < 60 }
        // a time that is typed but wrong keeps the form, instead of quietly making it all day
        badTime = (from.text.trim() !== "" && !ok(from.text)) || (till.text.trim() !== "" && !ok(till.text))
        if (badTime) return
        Calendar.add(cal.picked, ok(from.text) ? from.text.trim() : "", ok(from.text) && ok(till.text) ? till.text.trim() : "", what.text)
        what.text = ""; from.text = ""; till.text = ""
    }

    component Field: Rectangle {
        property alias text: input.text
        property string hint
        signal accepted()
        implicitHeight: 26
        color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
        FocusRing { target: input; x: -3; y: -3; width: parent.width + 6; height: parent.height + 6 }
        TextInput {
            id: input
            activeFocusOnTab: true
            anchors.fill: parent; anchors.leftMargin: 7; anchors.rightMargin: 7
            verticalAlignment: TextInput.AlignVCenter
            font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.ink
            clip: true
            onAccepted: parent.accepted()
            Text { visible: input.text === ""; anchors.verticalCenter: parent.verticalCenter; text: parent.parent.hint; font: input.font; color: Theme.muted }
        }
    }
}
