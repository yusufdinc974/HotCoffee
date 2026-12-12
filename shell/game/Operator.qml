import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// The operator card: you. Level, the title it earned, XP towards the next
// one in a row of little cells, and the streak.
Box {
    id: card
    fill: Theme.fill(4)
    implicitHeight: inner.implicitHeight + 24

    RowLayout {
        id: inner
        x: 12; y: 12; width: card.width - 24
        spacing: 14
        // your GitHub picture, in a frame
        Rectangle {
            visible: GitHub.ready && GitHub.avatar !== ""
            Layout.alignment: Qt.AlignTop
            implicitWidth: 52; implicitHeight: 52
            color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
            Image { anchors.fill: parent; anchors.margins: Theme.line; source: GitHub.avatar; fillMode: Image.PreserveAspectCrop; smooth: false; sourceSize: Qt.size(48, 48) }
        }
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 52; implicitHeight: 52
            color: Theme.ink
            border.width: Theme.line; border.color: Theme.ink
            Column {
                anchors.centerIn: parent
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "LV"; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.paper }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: Game.level; font.family: Theme.monoFont; font.pixelSize: 20; font.weight: Font.DemiBold; color: Theme.paper }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 5
            Text {
                visible: GitHub.ready
                text: GitHub.name + "  @" + GitHub.login
                font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.75
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: Game.title
                font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.DemiBold; color: Theme.ink
            }
            // XP in 24 little cells
            Row {
                spacing: 2
                Repeater {
                    model: 24
                    Rectangle {
                        required property int index
                        width: 9; height: 10
                        color: index < Math.floor(Game.progress * 24) ? Theme.ink : Theme.paper
                        border.width: Theme.line; border.color: Theme.ink
                    }
                }
            }
            Text {
                Layout.fillWidth: true; elide: Text.ElideRight
                text: (Game.xp - Game.levelStart) + " / " + (Game.levelEnd - Game.levelStart) + " XP"
                      + (Game.nextTitle ? "  ·  next: " + Game.nextTitle : "")
                font.family: Theme.monoFont; font.pixelSize: 11; color: Theme.ink; opacity: 0.8
            }
        }
        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: 4
            Tag { text: Game.streak + (Game.streak === 1 ? " day streak" : " days streak") }
            Tag { text: Game.badgeCount === 1 ? "1 badge" : Game.badgeCount + " badges" }
            Tag { visible: GitHub.ready; text: "GitHub " + GitHub.streak + "d" }
        }
    }
    component Tag: Rectangle {
        property alias text: t.text
        implicitWidth: t.implicitWidth + 12; implicitHeight: 18
        color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
        Text { id: t; anchors.centerIn: parent; font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink }
    }
}
