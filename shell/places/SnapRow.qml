import QtQuick
import qs.services
import qs.retro

// One saved snapshot: its key, name, what is in it and when it was saved.
Rectangle {
    id: row
    required property var modelData
    property bool asked: false               // Delete pressed once: press again to delete
    signal restore()
    signal update()
    signal slot(int n)
    signal login()
    signal rename()
    signal remove()

    height: 50
    color: activeFocus ? Theme.fill(4) : hover.hovered ? Theme.fill(0) : "transparent"
    activeFocusOnTab: true
    onActiveFocusChanged: if (!activeFocus) asked = false
    Keys.onPressed: event => {
        const k = event.key
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) row.restore()
        else if (k === Qt.Key_U) row.update()
        else if (k >= Qt.Key_0 && k <= Qt.Key_4) row.slot(k - Qt.Key_0)
        else if (k === Qt.Key_L) row.login()
        else if (k === Qt.Key_R) row.rename()
        else if (k === Qt.Key_Delete) { if (row.asked) row.remove(); else row.asked = true }
        else return
        event.accepted = true
    }

    Rectangle {   // the key cap
        x: 10; anchors.verticalCenter: parent.verticalCenter
        width: 22; height: 22
        color: row.modelData.slot ? Theme.paper : "transparent"
        border.width: row.modelData.slot ? Theme.line : 0; border.color: Theme.ink
        Text { anchors.centerIn: parent; text: row.modelData.slot ?? ""; font.family: Theme.monoFont; font.pixelSize: 12; font.weight: Font.Bold; color: Theme.ink }
    }
    Column {
        x: 44; width: parent.width - 44 - 150
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Text {
            width: parent.width; elide: Text.ElideRight
            text: row.modelData.name + (row.modelData.login ? "    at login" : "")
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.ink
        }
        Text {
            width: parent.width; elide: Text.ElideRight
            text: row.asked ? "Press Delete again to forget it" : row.modelData.summary
            font.family: Theme.uiFont; font.pixelSize: 11; color: row.asked ? Theme.needs : Theme.muted
        }
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDateTime(new Date(row.modelData.saved * 1000), "d MMM, HH:mm")
        font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.muted
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.alpha(Theme.ink, 0.15) }
    FocusRing { gap: 0 }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: row.forceActiveFocus(); onDoubleTapped: row.restore() }
}
