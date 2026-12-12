import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// "Your call": an agent asks before it does something. A small dialog box
// with the question, whose it is, and three answers.
Box {
    id: call
    property var session: null
    signal decided(string behavior)
    readonly property var now: session ? Agents.nowOf(session) : null
    readonly property bool direct: !!session && Agents.canAnswer(session)
    fill: Theme.paper
    implicitHeight: inner.implicitHeight + 24

    RowLayout {
        id: inner
        x: 12; y: 12
        width: call.width - 24
        spacing: 12
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 34; implicitHeight: 34
            color: Theme.needs; border.width: Theme.line; border.color: Theme.ink
            Text { anchors.centerIn: parent; text: "?"; font.family: Theme.monoFont; font.pixelSize: 20; font.weight: Font.Bold; color: Theme.paper }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            Text {
                text: "Your call  ·  " + (call.session ? Agents.nameOf(call.session) + (call.session.project ? " in " + call.session.project : "") : "")
                font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted
            }
            Text {
                Layout.fillWidth: true
                text: call.now ? (call.now.sub || call.now.title) : ""
                wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
                font.family: Theme.monoFont; font.pixelSize: 12; color: Theme.ink
            }
            RowLayout {
                Layout.topMargin: 6
                spacing: 10
                Button { visible: call.direct; key: "A"; text: "Allow"; fill: Theme.fill(2); onClicked: call.decided("allow") }
                Button { visible: call.direct; key: "D"; text: "Deny";  fill: Theme.fill(1); onClicked: call.decided("deny") }
                Button { visible: (call.session?.window ?? "") !== ""; key: "O"; text: call.direct ? "Terminal" : "Answer in terminal"; onClicked: call.decided("terminal") }
            }
        }
    }
}
