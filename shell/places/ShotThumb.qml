import QtQuick
import qs.services
import qs.retro

// A recent screenshot or recording in the Capture window's film strip.
// Enter opens it, E draws on a screenshot, Delete moves it to the bin.
Item {
    id: thumb
    required property var modelData
    signal opened()
    signal drawn()
    signal binned()

    implicitWidth: 132; implicitHeight: 100
    activeFocusOnTab: true
    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) thumb.opened()
        else if (k === Qt.Key_E && modelData.kind === "shot") thumb.drawn()
        else if (k === Qt.Key_Delete) thumb.binned()
        else return
        event.accepted = true
    }

    Rectangle { x: 2; y: 2; width: thumb.width; height: 80; color: Theme.shadow }
    Rectangle {
        id: frame
        width: thumb.width; height: 80
        color: Theme.screen
        border.width: Theme.line; border.color: Theme.ink
        clip: true
        Image {
            anchors.fill: parent; anchors.margins: Theme.line
            source: thumb.modelData.thumb ? "file://" + thumb.modelData.thumb : ""
            sourceSize.width: 264
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
        Rectangle {   // a recording: a play mark
            visible: thumb.modelData.kind === "video"
            anchors.centerIn: parent
            width: 26; height: 20
            color: Theme.paper; border.width: Theme.line; border.color: Theme.ink
            Text { anchors.centerIn: parent; text: "▶"; font.pixelSize: 10; color: Theme.ink }
        }
    }
    Text {
        y: 84; width: thumb.width
        text: thumb.modelData.name.replace(/^\d{4}-(\d\d)-(\d\d)_(\d\d)-(\d\d)-\d\d/, "$2.$1  $3:$4")
        elide: Text.ElideRight
        horizontalAlignment: Text.AlignHCenter
        font.family: Theme.monoFont; font.pixelSize: 10
        color: thumb.activeFocus ? Theme.ink : Theme.muted
    }
    FocusRing { gap: 3 }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: { thumb.forceActiveFocus(); thumb.opened() } }
}
