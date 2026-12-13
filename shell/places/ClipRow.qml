import QtQuick
import qs.services

// One line of the Clipboard window: a pin or a history item, text or a picture.
Rectangle {
    id: row
    required property var modelData
    required property int index
    property bool current: false
    signal picked()

    height: 40
    color: current ? Theme.ink : (hover.hovered ? Theme.fill(4) : "transparent")
    readonly property color fg: current ? Theme.paper : Theme.ink

    Text {   // pin, picture or text mark
        x: 8; width: 18
        anchors.verticalCenter: parent.verticalCenter
        text: row.modelData.pinned ? "" : row.modelData.kind === "image" ? "" : ""
        font.family: Theme.monoFont; font.pixelSize: 13
        color: row.modelData.pinned && !row.current ? Theme.needs : row.fg
    }
    Rectangle {
        visible: row.modelData.kind === "image"
        x: 32; y: 4; width: 56; height: 32
        color: Theme.screen; border.width: Theme.line; border.color: Theme.ink
        clip: true
        Image {
            anchors.fill: parent; anchors.margins: 1
            source: row.modelData.file ? "file://" + row.modelData.file : ""
            sourceSize.width: 112
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Text {
        x: row.modelData.kind === "image" ? 98 : 32
        width: row.width - x - 10
        anchors.verticalCenter: parent.verticalCenter
        text: row.modelData.kind === "image"
              ? "Picture" + (row.modelData.w ? "  " + row.modelData.w + " × " + row.modelData.h : "") + (row.modelData.size ? "  ·  " + row.modelData.size : "")
              : String(row.modelData.text).replace(/\s+/g, " ").trim()
        elide: Text.ElideRight
        font.family: row.modelData.kind === "image" ? Theme.uiFont : Theme.monoFont
        font.pixelSize: 12
        color: row.fg
    }
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.alpha(Theme.ink, 0.15) }
    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: row.picked() }
}
