import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// One repository as a "world": its name and words, language, stars, what is
// open in it and when you were last there. A click opens it on GitHub.
Box {
    id: w
    property var repo
    implicitHeight: inner.implicitHeight + 20
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { GitHub.open(w.repo.url); event.accepted = true } }
    FocusRing {}
    TapHandler { onTapped: GitHub.open(w.repo.url) }

    ColumnLayout {
        id: inner
        x: 12; y: 10; width: w.width - 24
        spacing: 4
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text { text: w.repo.name; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold; color: Theme.ink }
            Rectangle {
                visible: w.repo.private
                implicitWidth: priv.implicitWidth + 8; implicitHeight: 15
                color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
                Text { id: priv; anchors.centerIn: parent; text: "private"; font.family: Theme.monoFont; font.pixelSize: 9; color: Theme.ink }
            }
            Item { Layout.fillWidth: true }
            Text { text: "visited " + GitHub.ago(w.repo.pushed) + " ago"; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.7 }
        }
        Text {
            visible: w.repo.description !== ""
            Layout.fillWidth: true; elide: Text.ElideRight
            text: w.repo.description
            font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.ink; opacity: 0.8
        }
        Row {
            spacing: 14
            Row {
                visible: w.repo.language !== ""
                spacing: 5
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 8; height: 8; color: w.repo.color || Theme.muted; border.width: Theme.line; border.color: Theme.ink }
                Text { text: w.repo.language; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
            }
            Text { text: "★ " + w.repo.stars; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
            Text { text: w.repo.issues + " issues open"; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
            Text { text: w.repo.prs + " PRs open"; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
        }
    }
}
