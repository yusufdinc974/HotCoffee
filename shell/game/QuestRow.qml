import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// One quest: a box to tick, the words, what it is worth, and a way to drop it.
// Agent quests have a coloured lamp instead of a box: they finish themselves.
RowLayout {
    id: row
    property string text
    property bool done: false
    property bool agent: false
    property color tint: Theme.accent
    property string status: ""
    property string reward: ""
    property string link: ""              // opens in the browser on a click
    property bool opens: false            // the words open something (signal opened) instead of a link
    property int tomatoes: 0              // focus rounds spent on it
    property bool focusable: false        // a tomato button starts the focus timer on it
    property bool focusing: false         // the focus timer runs for this one now
    signal ticked()
    signal focused()
    signal opened()
    signal dropped()
    spacing: 10
    implicitHeight: 24

    Rectangle {
        implicitWidth: 14; implicitHeight: 14
        color: row.agent ? row.tint : row.done ? Theme.ink : (tickHover.hovered ? Theme.fill(2) : Theme.paper)
        border.width: Theme.line; border.color: Theme.ink
        Text { visible: row.done; anchors.centerIn: parent; text: "x"; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.paper }
        HoverHandler { id: tickHover; enabled: !row.agent && !row.done; cursorShape: Qt.PointingHandCursor }
        activeFocusOnTab: true
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { if (!row.agent && !row.done) row.ticked(); event.accepted = true } }
        FocusRing {}
        TapHandler { enabled: !row.agent && !row.done; onTapped: row.ticked() }
    }
    Text {
        Layout.fillWidth: true
        text: row.text
        font.underline: linkHover.hovered
        HoverHandler { id: linkHover; enabled: row.link !== "" || row.opens; cursorShape: Qt.PointingHandCursor }
        activeFocusOnTab: true
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { if (row.opens) row.opened(); else if (row.link !== "") Qt.openUrlExternally(row.link); event.accepted = true } }
        FocusRing {}
        TapHandler { enabled: row.link !== "" || row.opens; onTapped: row.opens ? row.opened() : Qt.openUrlExternally(row.link) }
        elide: Text.ElideRight
        font.family: Theme.uiFont; font.pixelSize: 12; font.strikeout: row.done
        color: Theme.ink; opacity: row.done ? 0.5 : 1
    }
    Text {   // focus rounds: a tomato and the count; a press starts a round on this quest
        visible: row.focusable || row.tomatoes > 0
        text: row.focusing ? "\uf017 now" : "\uf111" + (row.tomatoes > 0 ? " " + row.tomatoes : " focus")
        font.family: Theme.monoFont; font.pixelSize: 10
        color: row.focusing || row.tomatoes > 0 ? Theme.needs : (focusHover.hovered ? Theme.ink : Theme.muted)
        HoverHandler { id: focusHover; enabled: row.focusable; cursorShape: Qt.PointingHandCursor }
        activeFocusOnTab: row.focusable
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { row.focused(); event.accepted = true } }
        FocusRing {}
        TapHandler { enabled: row.focusable; onTapped: row.focused() }
    }
    Text { visible: row.status !== ""; text: row.status; font.family: Theme.monoFont; font.pixelSize: 10; color: row.status === "needs you" ? Theme.needs : Theme.muted }
    Text { visible: row.reward !== ""; text: row.reward; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.7 }
    Text {
        visible: !row.agent
        text: "×"
        font.family: Theme.monoFont; font.pixelSize: 13
        color: dropHover.hovered ? Theme.needs : Theme.muted
        HoverHandler { id: dropHover; cursorShape: Qt.PointingHandCursor }
        activeFocusOnTab: true
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { row.dropped(); event.accepted = true } }
        FocusRing {}
        TapHandler { onTapped: row.dropped() }
    }
}
