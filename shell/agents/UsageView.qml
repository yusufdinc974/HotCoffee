import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.services
import qs.retro

// Usage: what the agents used. Tokens and time for today and the last two
// weeks, who and which project they went to, and how full each running
// session's context is. The hub counts when a request ends.
Rectangle {
    id: root
    signal closed()
    color: "transparent"
    TapHandler {}
    Component.onCompleted: { Agents.usageViewers++; Agents.loadUsage() }
    Component.onDestruction: Agents.usageViewers--

    readonly property var days: Agents.usage.days ?? []
    readonly property var today: days.length > 0 ? days[days.length - 1] : ({})
    readonly property int span: Agents.usageRange === "today" ? 1 : Agents.usageRange === "week" ? 7 : 14
    readonly property string spanName: span === 1 ? "Today" : "Last " + span + " days"

    // The days of the chosen range added up, with their agents and projects
    readonly property var sum: {
        const keys = ["in", "out", "cache_read", "cache_write", "cost", "took", "requests"]
        const total = { agents: {}, projects: {} }
        const put = (into, from) => { for (const k of keys) into[k] = (into[k] ?? 0) + (from[k] ?? 0) }
        put(total, {})
        for (const d of days.slice(-span)) {
            put(total, d)
            for (const group of ["agents", "projects"])
                for (const name in (d[group] ?? {})) {
                    if (!total[group][name]) { total[group][name] = {}; put(total[group][name], {}) }
                    put(total[group][name], d[group][name])
                }
        }
        return total
    }
    function ranked(group) {
        return Object.keys(sum[group]).map(name => Object.assign({ name: name }, sum[group][name]))
                     .filter(r => Agents.fresh(r) > 0 || r.took > 0)
                     .sort((a, b) => Agents.fresh(b) - Agents.fresh(a)).slice(0, 6)
    }
    readonly property real busiest: Math.max(1, ...days.map(d => Agents.fresh(d)))
    readonly property bool empty: days.every(d => Agents.fresh(d) === 0 && (d.took ?? 0) === 0)
    readonly property var running: Agents.sessions.filter(s => !s.host)
    // Every agent that shows up in the chart, in a steady order
    readonly property var chartAgents: {
        const seen = {}
        for (const d of days) for (const a in (d.agents ?? {})) seen[a] = true
        return Object.keys(seen).sort()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 34
        spacing: 18

        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Text {
                text: "Usage"
                font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.fillWidth: true
                text: "tokens and time, counted each time a request finishes"
                elide: Text.ElideRight
                font.family: Theme.uiFont; font.pixelSize: 14
                color: Theme.muted
            }
            Row {
                spacing: 6
                Repeater {
                    model: [{ id: "today", name: "Today" }, { id: "week", name: "7 days" }, { id: "fortnight", name: "14 days" }]
                    PillButton {
                        required property var modelData
                        text: modelData.name
                        primary: Agents.usageRange === modelData.id
                        onPressed: Agents.usageRange = modelData.id
                    }
                }
            }
            Item { width: 8 }
            PillButton { text: "Back"; onPressed: root.closed() }
        }

        // Nothing counted yet
        ColumnLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            visible: root.empty && root.running.length === 0
            spacing: 10
            Item { Layout.fillHeight: true }
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 150; height: 150
                Monitor { state_: "idle"; tint: Theme.accent }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Nothing counted yet"
                font.family: Theme.uiFont; font.pixelSize: 20; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                horizontalAlignment: Text.AlignHCenter
                text: "Tokens are counted when an agent finishes a request.\nClaude Code and Codex report here once their hooks are in:  " + Theme.riceId + " agent install claude-code"
                font.family: Theme.uiFont; font.pixelSize: 14
                color: Theme.muted
            }
            Item { Layout.fillHeight: true }
        }

        // ---------- the total, and the last 14 days ----------
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 250
            visible: !(root.empty && root.running.length === 0)
            spacing: 18

            Tile {
                Layout.preferredWidth: 360; Layout.fillHeight: true
                title: root.spanName

                // A segmented meter: today against your busiest day
                Item {
                    id: mug
                    readonly property real level: Math.min(1, Agents.fresh(root.today) / root.busiest)
                    anchors { right: parent.right; rightMargin: 26; top: parent.top; topMargin: 22 }
                    width: 36; height: 128
                    Rectangle {
                        anchors.fill: parent
                        anchors { leftMargin: 3; topMargin: 3; rightMargin: -3; bottomMargin: -3 }
                        color: Theme.shadow
                    }
                    Rectangle {
                        id: body
                        anchors.fill: parent
                        color: Theme.screen
                        border.width: 2; border.color: Theme.ink
                        Column {
                            anchors { fill: parent; margins: 8 }
                            spacing: 3
                            Repeater {
                                model: 10
                                Rectangle {
                                    required property int index
                                    width: parent.width; height: (body.height - 16 - 27) / 10
                                    readonly property bool lit: (10 - index) <= Math.ceil(mug.level * 10)
                                    color: lit ? Theme.screenText : Theme.alpha(Theme.screenText, 0.15)
                                    SequentialAnimation on opacity {
                                        running: Agents.working.length > 0 && index === 10 - Math.ceil(mug.level * 10)
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 1; to: 0.3; duration: 600 }
                                        NumberAnimation { from: 0.3; to: 1; duration: 600 }
                                    }
                                }
                            }
                        }
                    }
                }

                Column {
                    anchors { left: parent.left; leftMargin: 26; top: parent.top; topMargin: 58; right: mug.left; rightMargin: 10 }
                    spacing: 4
                    Row {
                        spacing: 8
                        Text {
                            text: Agents.tokens(Agents.fresh(root.sum))
                            font.family: Theme.uiFont; font.pixelSize: 44; font.weight: Font.Bold
                            color: Theme.text
                        }
                        Text {
                            anchors.baseline: parent.children[0].baseline
                            text: "tokens"
                            font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                            color: Theme.muted
                        }
                    }
                    Text {
                        text: Agents.took(root.sum.took) + " of agent work  ·  " + root.sum.requests + (root.sum.requests === 1 ? " request" : " requests")
                        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Item { width: 1; height: 8 }
                    Repeater {
                        model: [
                            { name: "sent in", n: root.sum.in + root.sum.cache_write },
                            { name: "written back", n: root.sum.out },
                            { name: "re-read from memory", n: root.sum.cache_read },
                        ]
                        Row {
                            required property var modelData
                            spacing: 8
                            Text {
                                width: 58
                                text: Agents.tokens(modelData.n)
                                font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.Bold
                                color: Theme.text
                            }
                            Text {
                                text: modelData.name
                                font.family: Theme.uiFont; font.pixelSize: 13
                                color: Theme.muted
                            }
                        }
                    }
                    Item { width: 1; height: 6 }
                    Text {
                        visible: root.sum.cost > 0
                        text: "about " + Agents.money(root.sum.cost) + " at API prices"
                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold
                        color: Theme.accent
                    }
                }
            }

            Tile {
                id: chart
                Layout.fillWidth: true; Layout.fillHeight: true
                title: "Last 14 days"

                Row {   // who is which colour
                    anchors { right: parent.right; rightMargin: 26; top: parent.top; topMargin: 22 }
                    spacing: 16
                    Repeater {
                        model: root.chartAgents
                        Row {
                            required property string modelData
                            spacing: 6
                            Rectangle { width: 12; height: 12; border.width: Theme.line; border.color: Theme.ink; color: Agents.agentColor(modelData); anchors.verticalCenter: parent.verticalCenter }
                            Text {
                                text: Agents.label(modelData)
                                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                                color: Theme.text
                            }
                        }
                    }
                }

                Row {
                    id: bars
                    anchors { fill: parent; leftMargin: 26; rightMargin: 26; topMargin: 62; bottomMargin: 20 }
                    readonly property real slot: width / Math.max(1, root.days.length)
                    readonly property real room: height - 46      // for the bars themselves
                    Repeater {
                        model: root.days
                        Item {
                            id: day
                            required property var modelData
                            required property int index
                            readonly property bool isToday: index === root.days.length - 1
                            readonly property real total: Agents.fresh(modelData)
                            readonly property var date: new Date(modelData.day + "T12:00:00")
                            width: bars.slot; height: bars.height

                            Column {
                                id: stack
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 26 }
                                spacing: 3
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: day.total > 0
                                    text: Agents.tokens(day.total)
                                    font.family: Theme.uiFont; font.pixelSize: 11; font.weight: day.isToday ? Font.Bold : Font.Medium
                                    color: day.isToday ? Theme.text : Theme.muted
                                }
                                Repeater {
                                    // one rounded piece per agent, in its colour
                                    model: root.chartAgents.filter(a => Agents.fresh(day.modelData.agents?.[a]) > 0).reverse()
                                    Rectangle {
                                        required property string modelData
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Math.min(38, bars.slot - 14)
                                        height: Math.max(8, bars.room * Agents.fresh(day.modelData.agents[modelData]) / root.busiest)
                                        color: Agents.agentColor(modelData)
                                        opacity: day.isToday ? 1 : 0.82
                                    }
                                }
                                Rectangle {     // a quiet day still gets a little mark
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: day.total === 0
                                    width: Math.min(38, bars.slot - 14); height: 6
                                    color: Theme.alpha(Theme.text, 0.12)
                                }
                            }
                            Rectangle {
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                                width: Math.max(26, dayName.implicitWidth + 14); height: 20
                                color: day.isToday ? Theme.accent : "transparent"
                                Text {
                                    id: dayName
                                    anchors.centerIn: parent
                                    text: Qt.formatDate(day.date, bars.slot >= 60 ? "ddd d" : "d")
                                    font.family: Theme.uiFont; font.pixelSize: 11; font.weight: day.isToday ? Font.Bold : Font.Medium
                                    color: day.isToday ? Theme.bg : Theme.muted
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---------- who, where, and how full ----------
        RowLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.minimumHeight: 140
            visible: !(root.empty && root.running.length === 0)
            spacing: 18

            Repeater {
                model: [{ group: "agents", title: "By agent" }, { group: "projects", title: "By project" }]
                Tile {
                    id: split
                    required property var modelData
                    readonly property var rows: root.ranked(modelData.group)
                    readonly property real most: Math.max(1, ...rows.map(r => Agents.fresh(r)))
                    Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.fillHeight: true
                    title: modelData.title
                    note: root.spanName.toLowerCase()

                    Column {
                        anchors { fill: parent; leftMargin: 26; rightMargin: 26; topMargin: 62; bottomMargin: 18 }
                        spacing: 12
                        Text {
                            visible: split.rows.length === 0
                            text: "Nothing in this time."
                            font.family: Theme.uiFont; font.pixelSize: 13
                            color: Theme.muted
                        }
                        Repeater {
                            model: split.rows
                            Column {
                                id: line
                                required property var modelData
                                readonly property color tint: split.modelData.group === "agents" ? Agents.agentColor(modelData.name) : Projects.tint(modelData.name)
                                width: parent.width
                                spacing: 5
                                Item {
                                    width: parent.width; height: 18
                                    Text {
                                        anchors { left: parent.left; right: figures.left; rightMargin: 10 }
                                        text: split.modelData.group === "agents" ? Agents.label(line.modelData.name) : line.modelData.name
                                        elide: Text.ElideRight
                                        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                                        color: Theme.text
                                    }
                                    Text {
                                        id: figures
                                        anchors.right: parent.right
                                        text: Agents.tokens(Agents.fresh(line.modelData)) + "  ·  " + Agents.took(line.modelData.took)
                                        font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium
                                        color: Theme.muted
                                    }
                                }
                                Rectangle {
                                    width: parent.width; height: 12
                                    color: Theme.alpha(Theme.text, 0.08)
                                    Rectangle {
                                        width: Math.max(12, parent.width * Agents.fresh(line.modelData) / split.most); height: 12
                                        color: line.tint
                                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Tile {
                Layout.fillWidth: true; Layout.fillHeight: true
                title: "Running now"
                note: "context used"

                Text {
                    anchors { left: parent.left; leftMargin: 26; top: parent.top; topMargin: 64 }
                    visible: root.running.length === 0
                    text: "No agents running."
                    font.family: Theme.uiFont; font.pixelSize: 13
                    color: Theme.muted
                }
                ListView {
                    anchors { fill: parent; leftMargin: 22; rightMargin: 22; topMargin: 60; bottomMargin: 16 }
                    clip: true
                    spacing: 8
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.running
                    delegate: Item {
                        id: seat
                        required property var modelData
                        readonly property var u: modelData.usage ?? null
                        readonly property real share: Agents.contextShare(modelData)
                        readonly property bool full: Agents.nearlyFull(modelData)
                        readonly property color tint: Agents.identity(modelData)
                        width: ListView.view.width; height: 76

                        // The ring: how much of the context window is used
                        Item {
                            id: ring
                            width: 68; height: 68
                            anchors.verticalCenter: parent.verticalCenter
                            Shape {
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeWidth: 9; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                    strokeColor: Theme.alpha(Theme.text, 0.1)
                                    PathAngleArc { centerX: 34; centerY: 34; radiusX: 28; radiusY: 28; startAngle: 0; sweepAngle: 360 }
                                }
                                ShapePath {
                                    strokeWidth: 9; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                                    strokeColor: seat.share <= 0 ? "transparent" : seat.full ? Theme.needs : seat.tint
                                    PathAngleArc { centerX: 34; centerY: 34; radiusX: 28; radiusY: 28; startAngle: -90; sweepAngle: 360 * Math.max(0.02, seat.share) }
                                }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: seat.share >= 0 ? Math.round(seat.share * 100) + "%" : "?"
                                font.family: Theme.uiFont; font.pixelSize: 15; font.weight: Font.Bold
                                color: seat.full ? Theme.needs : Theme.text
                            }
                        }
                        Column {
                            anchors { left: ring.right; leftMargin: 16; right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Item {
                                width: parent.width; height: 20
                                Text {
                                    anchors { left: parent.left; right: warn.visible ? warn.left : parent.right; rightMargin: 8 }
                                    text: Agents.titleOf(seat.modelData)
                                    elide: Text.ElideRight
                                    font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                                Rectangle {
                                    id: warn
                                    anchors.right: parent.right
                                    visible: seat.full
                                    width: warnText.implicitWidth + 18; height: 20
                                    color: Theme.needs
                                    Text {
                                        id: warnText
                                        anchors.centerIn: parent
                                        text: "context almost full"
                                        font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.Bold
                                        color: Theme.bg
                                    }
                                }
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: !seat.u || !seat.u.context ? "Counted when its request finishes"
                                    : Agents.tokens(seat.u.context) + (seat.u.window ? " of " + Agents.tokens(seat.u.window) : "") + " in context"
                                      + (seat.u.model ? "  ·  " + seat.u.model.replace(/^claude-/, "") : "")
                                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                                color: Theme.text
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: (seat.u ? Agents.tokens(Agents.fresh(seat.u)) + " tokens" : "no tokens yet") + "  ·  running " + Agents.elapsed(seat.modelData.started)
                                    + (seat.u && seat.u.cost > 0 ? "  ·  about " + Agents.money(seat.u.cost) : "")
                                font.family: Theme.uiFont; font.pixelSize: 12
                                color: Theme.muted
                            }
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            visible: !(root.empty && root.running.length === 0)
            text: "Cost is an estimate at API list prices" + (Agents.usage.prices_as_of ? " (checked " + Agents.usage.prices_as_of + ")" : "")
                + ". On a subscription you do not pay per token. Models without a known price are left out of it."
            elide: Text.ElideRight
            font.family: Theme.uiFont; font.pixelSize: 12
            color: Theme.muted
        }
    }

    // A soft card with a heading
    component Tile: Rectangle {
        property string title
        property string note
        color: Theme.paper
        border.width: 1; border.color: Theme.ink
        Row {
            x: 26; y: 20
            spacing: 10
            Text {
                text: parent.parent.title
                font.family: Theme.uiFont; font.pixelSize: 17; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                anchors.baseline: parent.children[0].baseline
                text: parent.parent.note
                font.family: Theme.uiFont; font.pixelSize: 12
                color: Theme.muted
            }
        }
    }
}
