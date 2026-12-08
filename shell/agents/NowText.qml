import QtQuick
import QtQuick.Layouts
import qs.services

// "What is it doing right now", in one or two plain lines.
ColumnLayout {
    id: root
    required property var session
    property bool centered: false
    property bool small: false
    readonly property var now: Agents.nowOf(session)
    spacing: 3

    Text {
        Layout.fillWidth: true
        horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
        text: root.now.title
        elide: Text.ElideRight
        font.family: Theme.uiFont; font.pixelSize: root.small ? 13 : 15; font.weight: Font.DemiBold
        color: Theme.text
    }
    Text {
        Layout.fillWidth: true
        visible: text !== ""
        horizontalAlignment: root.centered ? Text.AlignHCenter : Text.AlignLeft
        text: root.now.sub
        wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
        readonly property bool code: root.session.state === "needs" || (root.session.state === "working" && root.session.tool !== "")
        font.family: code ? Theme.monoFont : Theme.uiFont
        font.pixelSize: (code ? 12 : 13) - (root.small ? 1 : 0)
        color: Theme.muted
    }
}
