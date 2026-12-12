import QtQuick
import qs.services
import qs.retro

// A theme you can pick: a tiny retro desktop drawn in the theme's own colours
// (its desk and pattern, two windows, its fills). These colours come from the
// theme's file, not from the theme in use.
Item {
    id: card
    property var theme: ({})
    property bool current: false
    signal picked()
    readonly property color ink: theme.ink ?? theme.text ?? "#000000"
    readonly property color paper: theme.paper ?? theme.surface ?? "#ffffff"
    readonly property color shade: theme.shadow ?? ink
    readonly property var fills: theme.fills ?? [paper, paper, paper, paper, paper]
    readonly property var pat: theme.pattern ?? ({ kind: "grid", color: "#ffffff", alpha: 0.3, size: 12 })

    height: 168

    // the card's own shadow, in the theme in use
    Rectangle { x: card.current ? 5 : 3; y: x; width: parent.width; height: parent.height; color: Theme.shadow }
    Rectangle {
        id: face
        anchors.fill: parent
        color: Theme.paper
        border.width: card.current ? 2 : Theme.line; border.color: Theme.ink

        Rectangle {
            id: scene
            x: 8; y: 8
            width: parent.width - 16; height: 110
            color: card.theme.desk ?? card.theme.bg ?? "#888888"
            border.width: 1; border.color: Theme.ink
            clip: true

            Canvas {   // the theme's pattern, at half size
                anchors.fill: parent
                readonly property string key: JSON.stringify(card.pat) + width
                onKeyChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    const p = card.pat, s = Math.max(2, (p.size ?? 24) / 2)
                    c.fillStyle = p.color ?? "#fff"; c.strokeStyle = p.color ?? "#fff"; c.globalAlpha = p.alpha ?? 0.4
                    const k = p.kind ?? "grid"
                    if (k === "grid" || k === "lines") {
                        for (let y = 0; y < height; y += s) c.fillRect(0, y, width, 1)
                        if (k === "grid") for (let x = 0; x < width; x += s) c.fillRect(x, 0, 1, height)
                    } else if (k === "dots") {
                        for (let y = s / 2; y < height; y += s) for (let x = s / 2; x < width; x += s) c.fillRect(x, y, 2, 2)
                    } else if (k === "check") {
                        for (let y = 0, r = 0; y < height; y += s, r++) for (let x = (r % 2) * s; x < width; x += s * 2) c.fillRect(x, y, s, s)
                    } else {
                        c.beginPath()
                        for (let d = -height; d < width; d += s) {
                            c.moveTo(d, height); c.lineTo(d + height, 0)
                            if (k === "weave") { c.moveTo(d, 0); c.lineTo(d + height, height) }
                        }
                        c.stroke()
                    }
                }
            }
            // the menu bar
            Rectangle {
                width: parent.width; height: 9; color: card.paper
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: card.ink }
                Rectangle { x: 4; y: 2; width: 18; height: 4; color: card.ink }
                Rectangle { x: parent.width - 22; y: 2; width: 18; height: 4; color: card.ink }
            }
            component Mini: Item {
                property color fill
                property color bar
                Rectangle { x: 2; y: 2; width: parent.width; height: parent.height; color: card.shade }
                Rectangle {
                    anchors.fill: parent; color: parent.fill
                    border.width: 1; border.color: card.ink
                    Rectangle {
                        x: 1; y: 1; width: parent.width - 2; height: 7; color: parent.parent.bar
                        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: card.ink }
                    }
                    Column {
                        x: 6; y: 13; spacing: 4
                        Rectangle { width: 30; height: 3; color: card.ink }
                        Rectangle { width: 42; height: 3; color: card.theme.muted ?? card.ink }
                        Rectangle { width: 22; height: 3; color: card.theme.needs ?? card.ink }
                    }
                }
            }
            Mini { x: 10; y: 20; width: parent.width * 0.5; height: 56; fill: card.fills[0]; bar: card.theme.title ?? card.paper }
            Mini { x: parent.width * 0.42; y: 44; width: parent.width * 0.5; height: 52; fill: card.fills[1]; bar: card.fills[3] }
        }

        Text {
            x: 10; y: 126
            width: parent.width - 20 - tag.width - 8
            elide: Text.ElideRight
            text: card.theme.name ?? ""
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
            color: Theme.ink
        }
        Rectangle {
            id: tag
            anchors.right: parent.right; anchors.rightMargin: 10
            y: 125; height: 18; width: tagText.implicitWidth + 12
            color: card.current ? Theme.ink : "transparent"
            border.width: Theme.line; border.color: Theme.ink
            Text {
                id: tagText
                anchors.centerIn: parent
                text: card.current ? "in use" : (card.theme.mode ?? "dark")
                font.family: Theme.uiFont; font.pixelSize: 11
                color: card.current ? Theme.paper : Theme.ink
            }
        }
        Row {   // its fills
            x: 10; y: 148; spacing: 3
            Repeater {
                model: card.fills
                Rectangle { required property var modelData; width: 14; height: 10; color: modelData; border.width: 1; border.color: card.ink }
            }
        }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    activeFocusOnTab: true
    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { card.picked(); event.accepted = true } }
    FocusRing {}
    TapHandler { onTapped: card.picked() }
}
