import QtQuick
import QtQuick.Layouts
import qs.services
import qs.retro

// The last twelve weeks on GitHub: one little cell a day, darker for busier.
Box {
    id: c
    fill: Theme.paper
    implicitHeight: inner.implicitHeight + 20
    readonly property int most: Math.max(1, ...GitHub.days.map(d => d.n))

    ColumnLayout {
        id: inner
        x: 12; y: 10; width: c.width - 24
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Text { text: "GitHub, last 12 weeks"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
            Item { Layout.fillWidth: true }
            Text {
                text: GitHub.contributions + " this year  ·  " + GitHub.streak + (GitHub.streak === 1 ? " day" : " days") + " in a row"
                font.family: Theme.monoFont; font.pixelSize: 10; color: Theme.ink; opacity: 0.8
            }
        }
        Grid {
            rows: 7; flow: Grid.TopToBottom
            spacing: 3
            Repeater {
                model: GitHub.days
                Rectangle {
                    required property var modelData
                    width: 11; height: 11
                    color: modelData.n === 0 ? Theme.paper : Qt.rgba(Theme.ink.r, Theme.ink.g, Theme.ink.b, 0.25 + 0.75 * Math.min(1, modelData.n / c.most))
                    border.width: Theme.line; border.color: Theme.ink
                }
            }
        }
    }
}
