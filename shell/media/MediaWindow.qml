import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.services
import qs.retro

// Media: what is playing, big, with the players to switch between, what comes
// next and apps to start; and Games, one shelf for every launcher. A real
// window: Super + P opens Playing, Super + Shift + G opens Games.
FloatingWindow {
    id: win
    title: "HotCoffee Media"
    implicitWidth: 1040; implicitHeight: 680
    minimumSize: Qt.size(720, 480)
    color: Theme.paper
    visible: shown
    ShownSync { owner: win }    // closed by the compositor: the next open still shows it

    property bool shown: false
    property int tab: 0                     // 0 playing, 1 games
    readonly property var player: Media.player
    readonly property color tint: Media.tint
    readonly property string art: Media.hasTrack ? (player?.trackArtUrl ?? "") : ""

    IpcHandler {
        target: "media"
        function toggle(): void { win.shown = !win.shown }
        function open(): void   { win.shown = true }
        function close(): void  { win.shown = false }
        function page(name: string): void { win.tab = name === "games" ? 1 : 0; win.shown = true }
        function games(): void  { if (win.shown && win.tab === 1) win.shown = false; else page("games") }
        function playing(): void { if (win.shown && win.tab === 0) win.shown = false; else page("playing") }
    }

    // The services only work (position, queue, cava, scans) while someone looks
    property bool lookingMedia: false
    property bool lookingGames: false
    function look() {
        const m = visible && tab === 0, g = visible && tab === 1
        if (m !== lookingMedia) { lookingMedia = m; Media.viewers += m ? 1 : -1 }
        if (g !== lookingGames) { lookingGames = g; Games.viewers += g ? 1 : -1 }
        if (m) sampler.read()
    }
    onVisibleChanged: { look(); if (visible) frame.focusTabs() }
    onTabChanged: look()
    Component.onDestruction: { if (lookingMedia) Media.viewers -= 1; if (lookingGames) Games.viewers -= 1 }

    // A 12 x 12 copy of the cover is enough to find its colour
    Canvas {
        id: sampler
        width: 12; height: 12
        opacity: 0
        property string source: win.art
        function read() {
            if (source === "") { Media.artTinted = false; return }
            if (isImageLoaded(source)) requestPaint()
            else loadImage(source)
        }
        onSourceChanged: read()
        onImageLoaded: requestPaint()
        onPaint: {
            if (source === "" || !isImageLoaded(source)) return
            const ctx = getContext("2d")
            ctx.drawImage(source, 0, 0, width, height)
            Media.readArt(ctx.getImageData(0, 0, width, height).data)
        }
    }

    Window {
        id: frame
        anchors.fill: parent
        framed: false
        title: win.tab === 0 ? "Media" : "Games"
        tabs: ["Playing", "Games"]
        tab: win.tab
        onTabPicked: i => win.tab = i
        fill: Theme.paper
        padding: 0
        onClosed: win.shown = false
        onTitleDragged: win.startSystemMove()

        Item {
            id: body
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: win.shown = false
            Keys.onSpacePressed: if (win.tab === 0) win.player?.togglePlaying()

            // ================= Playing =================
            RowLayout {
                anchors.fill: parent; anchors.margins: 14
                spacing: 14
                visible: win.tab === 0

                Box {
                    id: stage
                    Layout.fillWidth: true; Layout.fillHeight: true
                    fill: Theme.mix(Theme.paper, win.tint, Media.hasTrack ? 0.08 : 0)

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 22
                        spacing: 18
                        visible: Media.hasTrack

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 24

                            Item {   // the cover, or a cassette when the player has none
                                id: cover
                                readonly property int size: Math.max(160, Math.min(300, stage.height - 200))
                                Layout.preferredWidth: size; Layout.preferredHeight: size
                                Rectangle { x: Theme.drop; y: Theme.drop; width: parent.width; height: parent.height; color: Theme.shadow }
                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.screen
                                    border.width: Theme.line; border.color: Theme.ink
                                    Image {
                                        id: picture
                                        anchors.fill: parent; anchors.margins: Theme.line
                                        source: win.art
                                        sourceSize: Qt.size(600, 600)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                    Cassette {
                                        anchors.centerIn: parent
                                        visible: picture.status !== Image.Ready
                                        width: parent.width * 0.78; height: width * 0.62
                                        tint: win.tint
                                        spinning: win.visible && Media.playing
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 4

                                Rectangle {   // which player this is
                                    implicitHeight: 22; implicitWidth: from.implicitWidth + 18
                                    color: Theme.paper
                                    border.width: 1; border.color: Theme.ink
                                    Row {
                                        id: from
                                        anchors.centerIn: parent
                                        spacing: 7
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 7; height: 7
                                            color: Media.playing ? win.tint : Theme.muted
                                        }
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: (Media.playing ? "playing in " : "paused in ") + Media.name(win.player)
                                            font.family: Theme.uiFont; font.pixelSize: 12
                                            color: Theme.ink
                                        }
                                    }
                                }
                                Item { implicitHeight: 6 }
                                Text {
                                    Layout.fillWidth: true
                                    text: win.player?.trackTitle ?? ""
                                    wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 28; font.weight: Font.DemiBold
                                    color: Theme.ink
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: win.player?.trackArtist || "Unknown artist"
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 17
                                    color: win.tint
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: win.player?.trackAlbum ?? ""
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 13
                                    color: Theme.muted
                                }
                                Item { implicitHeight: 12 }

                                // progress: click anywhere on the line to jump there
                                Item {
                                    id: progress
                                    readonly property real total: win.player?.length ?? 0
                                    readonly property bool known: (win.player?.lengthSupported ?? false) && total > 0
                                    readonly property real at: Math.max(0, Math.min(1, known ? (win.player?.position ?? 0) / total : 0))
                                    Layout.fillWidth: true
                                    implicitHeight: 16
                                    visible: win.player?.positionSupported ?? false
                                    Rectangle {
                                        anchors.fill: parent
                                        color: Theme.paper
                                        border.width: 1; border.color: Theme.ink
                                        Rectangle {
                                            x: 3; y: 3
                                            width: Math.max(0, (parent.width - 6) * progress.at); height: parent.height - 6
                                            color: win.tint
                                        }
                                    }
                                    HoverHandler { enabled: progress.known && (win.player?.canSeek ?? false); cursorShape: Qt.PointingHandCursor }
                                    TapHandler {
                                        enabled: progress.known && (win.player?.canSeek ?? false)
                                        onTapped: point => win.player.position = progress.total * point.position.x / progress.width
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: progress.visible
                                    Text { text: Media.clock(win.player?.position ?? 0); font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.ink }
                                    Item { Layout.fillWidth: true }
                                    Text { visible: progress.known; text: Media.clock(progress.total); font.family: Theme.uiFont; font.pixelSize: 12; color: Theme.muted }
                                }
                                Item { implicitHeight: 6 }
                                Row {
                                    spacing: 10
                                    Button {
                                        text: "|<  prev"
                                        opacity: (win.player?.canGoPrevious ?? false) ? 1 : 0.4
                                        onClicked: win.player?.previous()
                                    }
                                    Button {
                                        text: Media.playing ? "||  pause" : ">  play"
                                        key: "space"
                                        fill: win.tint
                                        onClicked: win.player?.togglePlaying()
                                    }
                                    Button {
                                        text: "next  >|"
                                        opacity: (win.player?.canGoNext ?? false) ? 1 : 0.4
                                        onClicked: win.player?.next()
                                    }
                                }
                            }
                        }

                        // the levels: square blocks that stack, like an old hi-fi
                        Item {
                            id: vis
                            Layout.fillWidth: true; Layout.fillHeight: true
                            Layout.maximumHeight: 200
                            // hidden, it must not even look at the levels: they change 30 times a second
                            readonly property bool real: win.visible && Media.levels.length > 0
                            property real phase: 0
                            NumberAnimation on phase {
                                from: 0; to: 2 * Math.PI; duration: 9000; loops: Animation.Infinite
                                running: win.visible && Media.playing && !vis.real
                            }
                            property real energy: Media.playing ? 1 : 0
                            Behavior on energy { NumberAnimation { duration: 600 } }
                            function level(i) {
                                if (real) return Media.levels[Math.floor(i * Media.levels.length / Media.bars)] ?? 0
                                const arch = 0.45 + 0.55 * Math.sin(Math.PI * (i + 0.5) / Media.bars)
                                return arch * (0.5 + 0.28 * Math.sin(phase * 2 + i * 0.55) + 0.22 * Math.sin(phase * 5 - i * 0.9))
                            }
                            readonly property int rows: Math.max(4, Math.floor(height / 9))
                            Row {
                                anchors.fill: parent
                                readonly property real barWidth: Math.max(4, (width - 4 * (Media.bars - 1)) / Media.bars)
                                spacing: 4
                                Repeater {
                                    model: Media.bars
                                    Column {
                                        id: bar
                                        required property int index
                                        readonly property int lit: win.visible ? Math.round(Math.max(0, Math.min(1, vis.level(index))) * vis.energy * vis.rows) : 0
                                        anchors.bottom: parent.bottom
                                        spacing: 3
                                        Repeater {
                                            model: vis.rows
                                            Rectangle {
                                                required property int index
                                                width: bar.parent.barWidth; height: 6
                                                color: (vis.rows - index) <= bar.lit ? win.tint : Theme.alpha(Theme.ink, 0.07)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Nothing playing: a cassette at rest
                    Column {
                        anchors.centerIn: parent
                        visible: !Media.hasTrack
                        spacing: 12
                        Cassette {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 260; height: 162
                            tint: Theme.accent
                        }
                        Item { width: 1; height: 6 }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Nothing is playing"
                            font.family: Theme.uiFont; font.pixelSize: 20; font.weight: Font.DemiBold
                            color: Theme.ink
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Start some music or a video and it shows up here, with its cover and controls."
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.muted
                        }
                        Item { width: 1; height: 4; visible: Media.apps.length > 0 }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 10
                            Repeater {
                                model: Media.apps.slice(0, 5)
                                Button { required property var modelData; text: modelData.name; onClicked: Media.launch(modelData) }
                            }
                        }
                    }
                }

                // ---------- right: players, up next, apps ----------
                ColumnLayout {
                    Layout.preferredWidth: 300; Layout.maximumWidth: 300; Layout.fillWidth: false; Layout.fillHeight: true
                    spacing: 14

                    Panel {
                        title: "Players"
                        Layout.preferredHeight: 44 + Math.max(1, Media.players.length) * 46
                        Text {
                            visible: Media.players.length === 0
                            text: "No player is open."
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.muted
                        }
                        Column {
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: Media.players
                                Rectangle {
                                    id: row
                                    required property var modelData
                                    readonly property bool current: modelData === win.player
                                    width: parent.width; height: 42
                                    color: current ? Theme.alpha(win.tint, 0.18) : rowHover.hovered ? Theme.alpha(Theme.ink, 0.06) : "transparent"
                                    border.width: current ? 1 : 0; border.color: Theme.ink
                                    Rectangle {
                                        id: badge
                                        x: 6; anchors.verticalCenter: parent.verticalCenter
                                        width: 26; height: 26
                                        color: row.modelData.isPlaying ? win.tint : Theme.paper
                                        border.width: 1; border.color: Theme.ink
                                        Text {
                                            anchors.centerIn: parent
                                            text: row.modelData.isPlaying ? ">" : "||"
                                            font.family: Theme.uiFont; font.pixelSize: 11
                                            color: Theme.ink
                                        }
                                    }
                                    Column {
                                        anchors { left: badge.right; leftMargin: 10; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                                        Text {
                                            width: parent.width
                                            text: Media.name(row.modelData)
                                            elide: Text.ElideRight
                                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                                            color: Theme.ink
                                        }
                                        Text {
                                            width: parent.width
                                            text: (row.modelData.trackTitle ?? "") === "" ? "nothing loaded"
                                                : row.modelData.trackTitle + (row.modelData.trackArtist ? "  ·  " + row.modelData.trackArtist : "")
                                            elide: Text.ElideRight
                                            font.family: Theme.uiFont; font.pixelSize: 11
                                            color: Theme.muted
                                        }
                                    }
                                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                                    activeFocusOnTab: true
                                    Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Media.chosen = row.modelData.dbusName; event.accepted = true } }
                                    FocusRing {}
                                    TapHandler { onTapped: Media.chosen = row.modelData.dbusName }
                                }
                            }
                        }
                    }

                    Panel {   // only players that tell what comes next get this
                        title: "Up next"
                        visible: Media.queue.length > 0
                        Layout.preferredHeight: 44 + Math.min(5, Media.queue.length) * 36
                        Column {
                            width: parent.width
                            spacing: 4
                            Repeater {
                                model: Media.queue.slice(0, 5)
                                Row {
                                    id: next
                                    required property var modelData
                                    required property int index
                                    width: parent.width; height: 32
                                    spacing: 10
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 18; horizontalAlignment: Text.AlignRight
                                        text: next.index + 1
                                        font.family: Theme.uiFont; font.pixelSize: 13
                                        color: win.tint
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width - 28
                                        Text { width: parent.width; text: next.modelData.title; elide: Text.ElideRight; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                                        Text { width: parent.width; visible: text !== ""; text: next.modelData.artist; elide: Text.ElideRight; font.family: Theme.uiFont; font.pixelSize: 11; color: Theme.muted }
                                    }
                                }
                            }
                        }
                    }

                    Panel {   // music and video apps found on this machine
                        title: "Open"
                        visible: Media.apps.length > 0
                        Layout.preferredHeight: 44 + apps.implicitHeight
                        Flow {
                            id: apps
                            width: parent.width
                            spacing: 8
                            Repeater {
                                model: Media.apps
                                Button { required property var modelData; text: modelData.name; onClicked: Media.launch(modelData) }
                            }
                        }
                    }
                    Item { Layout.fillHeight: true }
                }
            }

            // ================= Games =================
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 14
                spacing: 12
                visible: win.tab === 1

                RowLayout {
                    Layout.fillWidth: true
                    visible: Games.list.length > 0
                    spacing: 6
                    Chip { key: "all"; label: "All"; count: Games.list.length }
                    Repeater {
                        model: Games.sources
                        Chip { required property var modelData; key: modelData.id; label: modelData.name; count: modelData.count }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {   // search
                        implicitWidth: 220; implicitHeight: 26
                        color: Theme.screen
                        border.width: 1; border.color: Theme.ink
                        Text {
                            visible: field.text === ""
                            anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                            text: "> search games"
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.alpha(Theme.screenText, 0.55)
                        }
                        FocusRing { target: field; x: -3; y: -3; width: parent.width + 6; height: parent.height + 6 }
                        TextInput {
                            id: field
                            activeFocusOnTab: true
                            anchors { left: parent.left; leftMargin: 8; right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                            clip: true
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: Theme.screenText
                            selectionColor: Theme.accent
                            text: Games.query
                            onTextEdited: Games.query = text
                            Keys.onEscapePressed: { Games.query = ""; body.forceActiveFocus() }
                            onAccepted: if (Games.shown.length > 0) Games.launch(Games.shown[0])
                        }
                        HoverHandler { cursorShape: Qt.IBeamCursor }
                    }
                    Button { text: "Look again"; onClicked: Games.refresh() }
                }

                GridView {
                    id: grid
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: Games.list.length > 0
                    clip: true
                    readonly property int columns: Math.max(3, Math.floor(width / 176))
                    readonly property int coverWidth: cellWidth - 18
                    readonly property int coverHeight: Math.round(coverWidth * 1.5)   // the 2:3 of a game box
                    cellWidth: Math.floor(width / columns)
                    cellHeight: coverHeight + 56
                    boundsBehavior: Flickable.StopAtBounds
                    model: Games.shown

                    delegate: Item {
                        id: tile
                        required property var modelData
                        readonly property var game: modelData
                        width: grid.cellWidth; height: grid.cellHeight

                        Item {
                            id: box
                            x: 6; y: tileTap.pressed ? 3 : 0
                            width: grid.coverWidth; height: grid.coverHeight
                            Rectangle { x: tileTap.pressed ? 1 : Theme.drop; y: x; width: parent.width; height: parent.height; color: Theme.shadow }
                            Rectangle {
                                anchors.fill: parent
                                color: Games.tint(tile.game.name)
                                clip: true
                                Text {   // a drawn cover for a game that has none: its initials
                                    anchors.centerIn: parent
                                    visible: picture2.status !== Image.Ready
                                    text: {
                                        const w = tile.game.name.split(/[\s:._\-]+/).filter(x => x !== "")
                                        return (w.length > 1 ? w[0].charAt(0) + w[1].charAt(0) : tile.game.name.slice(0, 2)).toUpperCase()
                                    }
                                    font.family: Theme.uiFont; font.pixelSize: grid.coverWidth * 0.3; font.weight: Font.DemiBold
                                    color: Theme.ink
                                }
                                Stripes { y: parent.height - 14; width: parent.width; visible: picture2.status !== Image.Ready }
                                Image {
                                    id: picture2
                                    anchors.fill: parent
                                    source: Games.coverUrl(tile.game)
                                    sourceSize: Qt.size(grid.coverWidth * 2, grid.coverHeight * 2)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                                Rectangle {   // "Starting" over the cover, right after a click
                                    anchors.fill: parent
                                    color: Theme.alpha(Theme.screen, 0.85)
                                    visible: Games.starting === tile.game.id
                                    Text {
                                        anchors.centerIn: parent
                                        text: "LOADING_"
                                        font.family: Theme.uiFont; font.pixelSize: 14
                                        color: Theme.screenText
                                    }
                                }
                            }
                            Rectangle {   // ink frame; thicker under the pointer
                                anchors.fill: parent
                                color: "transparent"
                                border.width: tileHover.hovered ? 3 : 1; border.color: Theme.ink
                            }
                            Rectangle {   // which launcher it comes from
                                x: 6; y: 6
                                implicitHeight: 18; implicitWidth: launcher.implicitWidth + 12
                                color: Theme.paper
                                border.width: 1; border.color: Theme.ink
                                Text {
                                    id: launcher
                                    anchors.centerIn: parent
                                    text: tile.game.launcher
                                    font.family: Theme.uiFont; font.pixelSize: 10
                                    color: Theme.ink
                                }
                            }
                            HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
                            activeFocusOnTab: true
                            Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Games.launch(tile.game); event.accepted = true } }
                            FocusRing {}
                            TapHandler { id: tileTap; onTapped: Games.launch(tile.game) }
                        }
                        Text {
                            x: 7; y: box.height + 10; width: box.width - 2
                            text: tile.game.name
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                            color: Theme.ink
                        }
                        Text {
                            x: 7; y: box.height + 28; width: box.width - 2
                            text: Games.played(tile.game)
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 11
                            color: Theme.muted
                        }
                    }

                    Text {   // the search found nothing
                        anchors.centerIn: parent
                        visible: Games.shown.length === 0
                        text: "No game matches “" + Games.query.trim() + "”"
                        font.family: Theme.uiFont; font.pixelSize: 15
                        color: Theme.ink
                    }
                }

                // nothing found: a cartridge
                Column {
                    Layout.alignment: Qt.AlignCenter
                    Layout.fillHeight: true
                    visible: Games.list.length === 0
                    spacing: 12
                    Item { width: 1; height: 60 }
                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 150; height: 170
                        Box {
                            anchors.fill: parent
                            fill: Theme.fill(2)
                            Box {
                                x: 18; y: 18; width: parent.width - 36; height: 86
                                fill: Theme.screen; drop: 0
                                Text {
                                    anchors.centerIn: parent
                                    text: Games.loaded ? "NO GAME" : "LOADING"
                                    font.family: Theme.uiFont; font.pixelSize: 14
                                    color: Theme.screenText
                                }
                            }
                            Row {
                                x: 26; y: 126; spacing: 8
                                Repeater { model: 8; Rectangle { width: 6; height: 28; color: Theme.ink } }
                            }
                        }
                    }
                    Item { width: 1; height: 6 }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "No games found yet"
                        font.family: Theme.uiFont; font.pixelSize: 20; font.weight: Font.DemiBold
                        color: Theme.ink
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Games from Steam, Heroic, Lutris and Prism Launcher show up here, and apps in the Game category."
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                    Button { anchors.horizontalCenter: parent.horizontalCenter; text: "Look again"; onClicked: Games.refresh() }
                }
            }
        }
    }

    component Panel: Box {
        property string title
        default property alias inner: holder.data
        Layout.fillWidth: true
        Text {
            x: 12; y: 10
            text: parent.parent.title
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
            color: Theme.ink
        }
        Item {
            id: holder
            anchors { fill: parent; leftMargin: 10; rightMargin: 10; topMargin: 36; bottomMargin: 8 }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string key
        property string label
        property int count
        readonly property bool on: Games.filter === key
        implicitHeight: 26; implicitWidth: chipText.implicitWidth + 20
        color: on ? Theme.ink : chipHover.hovered ? Theme.alpha(Theme.ink, 0.08) : Theme.paper
        border.width: 1; border.color: Theme.ink
        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.label + "  " + chip.count
            font.family: Theme.uiFont; font.pixelSize: 12
            color: chip.on ? Theme.paper : Theme.ink
        }
        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
        activeFocusOnTab: true
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { Games.filter = chip.key; event.accepted = true } }
        FocusRing {}
        TapHandler { onTapped: Games.filter = chip.key }
    }

    // A cassette: two reels that turn while it plays
    component Cassette: Item {
        id: tape
        property color tint: Theme.accent
        property bool spinning: false
        Rectangle { x: Theme.drop; y: Theme.drop; width: parent.width; height: parent.height; color: Theme.shadow }
        Rectangle {
            anchors.fill: parent
            color: tape.tint
            border.width: Theme.line; border.color: Theme.ink
            Rectangle {   // the label
                x: parent.width * 0.08; y: parent.height * 0.1
                width: parent.width * 0.84; height: parent.height * 0.52
                color: Theme.paper
                border.width: 1; border.color: Theme.ink
                Stripes { x: 1; y: 3; width: parent.width - 2 }
                Rectangle {   // the window with the reels
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.36
                    width: parent.width * 0.62; height: parent.height * 0.5
                    color: Theme.screen
                    border.width: 1; border.color: Theme.ink
                    Repeater {
                        model: 2
                        Item {
                            required property int index
                            width: parent.height * 0.8; height: width
                            anchors.verticalCenter: parent.verticalCenter
                            x: index === 0 ? parent.width * 0.12 : parent.width * 0.88 - width
                            RotationAnimation on rotation { running: tape.spinning; loops: Animation.Infinite; from: 0; to: 360; duration: 2400 }
                            Rectangle { anchors.centerIn: parent; width: parent.width; height: parent.height; color: Theme.paper; border.width: 1; border.color: Theme.ink }
                            Rectangle { anchors.centerIn: parent; width: parent.width * 0.7; height: 2; color: Theme.ink }
                            Rectangle { anchors.centerIn: parent; width: 2; height: parent.height * 0.7; color: Theme.ink }
                        }
                    }
                }
            }
            Rectangle {   // the bottom with its holes
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: parent.width * 0.6; height: parent.height * 0.2
                color: Theme.mix(tape.tint, Theme.ink, 0.15)
                border.width: 1; border.color: Theme.ink
                Row {
                    anchors.centerIn: parent
                    spacing: parent.width * 0.18
                    Repeater { model: 3; Rectangle { width: 6; height: 6; color: Theme.ink } }
                }
            }
        }
    }
}
