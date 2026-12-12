import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.retro
import qs.settings.controls

// New agent: pick who, where, maybe a fresh worktree and a first prompt, and
// your terminal opens in that folder with the agent running. The command line
// tool does the work (`hotcoffee agent start`); the line at the bottom is its
// own dry run, so what you see is what will be run.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-launchpad"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property string agent: ""
    property string project: ""           // a folder
    property bool worktree: false
    property string worktreeName: ""
    property string prompt: ""
    property string saved: ""             // name of the saved prompt the text came from
    property var fills: ({})              // {placeholder: value}
    property var prompts: []              // saved prompts for this project (yours and its own)
    property string preview: ""
    property string trouble: ""

    readonly property var chosen: Projects.list.find(p => p.path === project) ?? null
    readonly property var holes: {        // {placeholders} still in the text, apart from the ones filled in for you
        const names = []
        const re = /\{([A-Za-z_][A-Za-z0-9_]*)\}/g
        let m
        while ((m = re.exec(prompt)) !== null)
            if (!["project", "branch", "date"].includes(m[1]) && !names.includes(m[1])) names.push(m[1])
        return names
    }
    readonly property bool ready: agent !== "" && project !== "" && (!worktree || worktreeName !== "")

    function open(agentId, folder, promptName) {
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        Agents.loadLaunchers()
        agent = agentId || (Agents.installed[0]?.id ?? "")
        project = folder || ""
        worktree = false
        worktreeName = "agent-" + Qt.formatDateTime(new Date(), "MMdd-HHmm")
        prompt = ""; saved = ""; fills = ({}); trouble = ""
        pendingPrompt = promptName || ""
        shown = true
        card.forceActiveFocus()
        promptReader.running = true
    }
    property string pendingPrompt: ""
    function close() { shown = false }
    function use(p) { saved = p.name; prompt = p.text; fills = ({}) }
    function fill(name, value) { const f = Object.assign({}, fills); f[name] = value; fills = f }

    // The arguments for `hotcoffee agent start`
    function command(dry) {
        const c = [Theme.riceId, "agent", "start", "--agent", agent, "--project", project]
        if (worktree) c.push("--worktree", worktreeName)
        if (prompt.trim() !== "") c.push("--prompt", prompt.trim())
        for (const name of holes) if ((fills[name] ?? "") !== "") c.push("--fill", name + "=" + fills[name])
        if (dry) c.push("--dry-run")
        return c
    }
    function start() {
        if (!ready) return
        Quickshell.execDetached(command(false))
        close()
    }

    // First pick a project if none was given, as soon as the list is there
    readonly property int projectCount: Projects.list.length
    onProjectCountChanged: if (shown && project === "" && projectCount > 0) project = Projects.list[0].path
    onShownChanged: if (shown && project === "" && projectCount > 0) project = Projects.list[0].path
    readonly property var firstInstalled: Agents.installed[0]?.id ?? ""
    onFirstInstalledChanged: if (agent === "" || !Agents.installed.some(a => a.id === agent)) agent = firstInstalled

    onProjectChanged: if (shown) promptReader.running = true
    Process {
        id: promptReader
        command: [Theme.riceId, "agent", "prompts", "list", "--json"].concat(win.project ? ["--project", win.project] : [])
        stdout: StdioCollector {
            onStreamFinished: {
                try { win.prompts = JSON.parse(text) } catch (e) { return }
                const wanted = win.prompts.find(p => p.name === win.pendingPrompt)
                if (wanted) { win.use(wanted); win.pendingPrompt = "" }
            }
        }
    }

    // The dry run, a moment after the last change
    readonly property string key: JSON.stringify([shown, agent, project, worktree, worktreeName, prompt, fills])
    onKeyChanged: if (shown && ready) soon.restart(); else preview = ""
    Timer { id: soon; interval: 220; onTriggered: { dry.running = false; dry.command = win.command(true); dry.running = true } }
    Process {
        id: dry
        stdout: StdioCollector { onStreamFinished: win.preview = text.trim() }
        stderr: StdioCollector { onStreamFinished: win.trouble = text.trim().split("\n").pop() }
    }

    Connections {
        target: Agents
        function onLaunchRequested(agent, project, prompt) { win.open(agent, project, prompt) }
    }

    IpcHandler {
        target: "launchpad"
        function toggle(): void { win.shown ? win.close() : win.open() }
        function open(): void { win.open() }
        function close(): void { win.close() }
        // For scripts and tests: make the choices without a mouse or keyboard
        function agent(id: string): void { win.agent = id }
        function project(path: string): void { win.project = path }
        function worktree(name: string): void { win.worktree = name !== ""; if (name !== "") win.worktreeName = name }
        function prompt(text: string): void { win.saved = ""; win.prompt = text }
        function use(name: string): void { const p = win.prompts.find(x => x.name === name); if (p) win.use(p) }
        function fill(name: string, value: string): void { win.fill(name, value) }
        function preview(): string { return win.preview }
        function start(): void { win.start() }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.72)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        // only a click outside the card closes (taps on it reach this handler too)
        TapHandler { onTapped: point => { if (!card.contains(card.mapFromItem(parent, point.position.x, point.position.y))) win.close() } }
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(820, parent.width - 60)
        height: Math.min(body.implicitHeight + 60, parent.height - 40)
        color: Theme.paper
        border.width: Theme.line; border.color: Theme.ink
        opacity: win.shown ? 1 : 0
        Rectangle { z: -1; x: Theme.drop; y: Theme.drop; width: parent.width; height: parent.height; color: Theme.shadow }
        scale: win.shown ? 1 : 0.97
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        focus: true
        Keys.onEscapePressed: win.close()
        Keys.onReturnPressed: win.start()
        TapHandler { onTapped: card.forceActiveFocus() }

        ColumnLayout {
            id: body
            anchors { fill: parent; margins: 30 }
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Item {
                    width: 58; height: 58
                    Monitor { state_: "working"; tint: win.agent ? Agents.agentColor(win.agent) : Theme.accent; size: 0.5 }
                }
                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "New agent"
                        font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        text: "It opens in your terminal, in the folder you pick."
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                }
                Item { Layout.fillWidth: true }
                PillButton { text: "Cancel"; onPressed: win.close() }
            }

            // Nothing to start
            Text {
                Layout.fillWidth: true
                visible: Agents.installed.length === 0
                wrapMode: Text.Wrap
                text: "Neither claude (Claude Code) nor codex (Codex) is installed on this machine. Install one and it shows up here."
                font.family: Theme.uiFont; font.pixelSize: 15
                color: Theme.text
            }

            Heading { text: "Who"; visible: Agents.installed.length > 0 }
            Row {
                visible: Agents.installed.length > 0
                spacing: 10
                Repeater {
                    model: Agents.launchers
                    Choice {
                        required property var modelData
                        on: win.agent === modelData.id
                        enabled: modelData.installed
                        tint: Agents.agentColor(modelData.id)
                        title: modelData.label
                        sub: modelData.installed ? "" : "not installed"
                        onPressed: win.agent = modelData.id
                    }
                }
            }

            Heading { text: "Where"; visible: Agents.installed.length > 0 }
            Text {
                visible: Agents.installed.length > 0 && Projects.list.length === 0
                text: Projects.loaded ? "No git projects found. Tell it where to look:  " + Theme.riceId + " set projects.roots '[\"~/code\"]'" : "Looking for your projects…"
                font.family: Theme.uiFont; font.pixelSize: 13
                color: Theme.muted
            }
            Flow {
                Layout.fillWidth: true
                visible: Agents.installed.length > 0 && Projects.list.length > 0
                spacing: 8
                Repeater {
                    model: Projects.list
                    Choice {
                        required property var modelData
                        on: win.project === modelData.path
                        tint: Projects.tint(modelData.name)
                        title: modelData.name
                        sub: modelData.branch
                        onPressed: win.project = modelData.path
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: Agents.installed.length > 0
                spacing: 12
                Toggle { on: win.worktree; onToggled: on => win.worktree = on }
                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "Fresh worktree"
                        font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        text: win.worktree ? "A copy of the project on its own branch, in .worktrees/" + win.worktreeName
                                           : "Off: the agent works in the project folder itself"
                        font.family: Theme.uiFont; font.pixelSize: 12
                        color: Theme.muted
                    }
                }
                Item { Layout.fillWidth: true }
                Field {
                    visible: win.worktree
                    implicitWidth: 200
                    value: win.worktreeName
                    placeholder: "name"
                    onEdited: value => win.worktreeName = value.replace(/[^A-Za-z0-9._-]/g, "-")
                }
            }

            Heading { text: "First prompt"; note: "optional"; visible: Agents.installed.length > 0 }
            Flow {
                Layout.fillWidth: true
                visible: Agents.installed.length > 0 && win.prompts.length > 0
                spacing: 8
                Repeater {
                    model: win.prompts
                    PillButton {
                        required property var modelData
                        text: modelData.name
                        primary: win.saved === modelData.name
                        tint: Theme.done
                        onPressed: win.saved === modelData.name ? (win.saved = "", win.prompt = "") : win.use(modelData)
                    }
                }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 86
                visible: Agents.installed.length > 0
                color: Theme.alpha(Theme.text, 0.06)
                border.width: edit.activeFocus ? 2 : 1
                border.color: edit.activeFocus ? Theme.accent : Theme.outline
                Flickable {
                    anchors { fill: parent; margins: 14 }
                    clip: true
                    contentHeight: edit.implicitHeight
                    TextEdit {
                        id: edit
                        width: parent.width
                        wrapMode: TextEdit.Wrap
                        font.family: Theme.uiFont; font.pixelSize: 14
                        color: Theme.text
                        selectionColor: Theme.accent; selectedTextColor: Theme.bg
                        selectByMouse: true
                        Binding on text { value: win.prompt; when: !edit.activeFocus }
                        onTextChanged: if (activeFocus) { win.prompt = text; win.saved = "" }
                        Keys.onEscapePressed: card.forceActiveFocus()
                        Text {
                            visible: edit.text === ""
                            text: "Say what it should do, or leave this empty and ask in the terminal"
                            font: edit.font
                            color: Theme.muted
                        }
                    }
                }
                HoverHandler { cursorShape: Qt.IBeamCursor }
                TapHandler { onTapped: edit.forceActiveFocus() }
            }
            // The blanks of a saved prompt
            Flow {
                Layout.fillWidth: true
                visible: Agents.installed.length > 0 && win.holes.length > 0
                spacing: 10
                Repeater {
                    model: win.holes
                    Row {
                        required property string modelData
                        spacing: 8
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "{" + modelData + "}"
                            font.family: Theme.monoFont; font.pixelSize: 12; font.weight: Font.Bold
                            color: Theme.accent
                        }
                        Field {
                            implicitWidth: 190
                            value: win.fills[modelData] ?? ""
                            placeholder: "fill in"
                            onEdited: value => win.fill(modelData, value)
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                visible: Agents.installed.length > 0
                spacing: 14
                Text {
                    Layout.fillWidth: true
                    text: !win.ready ? (win.project === "" ? "Pick a project to start in." : "Give the worktree a name.")
                        : win.preview !== "" ? win.preview.split("\n").map(l => "$ " + l).join("\n") : win.trouble
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 4; elide: Text.ElideRight
                    font.family: win.ready && win.preview !== "" ? Theme.monoFont : Theme.uiFont; font.pixelSize: 11
                    color: Theme.muted
                }
                PillButton {
                    implicitHeight: 40
                    implicitWidth: 150
                    opacity: win.ready ? 1 : 0.4
                    text: "Start  ⏎"
                    primary: true
                    tint: win.agent ? Agents.agentColor(win.agent) : Theme.accent
                    onPressed: win.start()
                }
            }
        }
    }

    component Heading: Row {
        property string text
        property string note
        spacing: 8
        Text {
            text: parent.text
            font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Bold
            color: Theme.text
        }
        Text {
            text: parent.note
            font.family: Theme.uiFont; font.pixelSize: 12
            color: Theme.muted
        }
    }

    // One thing to pick: a coloured dot, a name, a small second line
    component Choice: Rectangle {
        id: choice
        property bool on: false
        property color tint: Theme.accent
        property string title
        property string sub
        signal pressed()
        width: line.implicitWidth + 30; height: 40
        opacity: enabled ? 1 : 0.45
        color: on ? Theme.mix(Theme.surface, tint, Theme.dark ? 0.34 : 0.26) : (choiceHover.hovered ? Theme.fill(4) : "transparent")
        border.width: on ? 2 : 1
        border.color: on ? tint : Theme.outline
        Behavior on color { ColorAnimation { duration: 150 } }
        Row {
            id: line
            anchors.centerIn: parent
            spacing: 8
            Rectangle { width: 12; height: 12; border.width: Theme.line; border.color: Theme.ink; color: choice.tint; anchors.verticalCenter: parent.verticalCenter }
            Text {
                text: choice.title
                font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold
                color: Theme.text
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: choice.sub
                font.family: Theme.uiFont; font.pixelSize: 12
                color: Theme.muted
            }
        }
        HoverHandler { id: choiceHover; cursorShape: Qt.PointingHandCursor }
        activeFocusOnTab: true
        Keys.onPressed: event => { if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) { choice.pressed(); event.accepted = true } }
        FocusRing {}
        TapHandler { onTapped: choice.pressed() }
    }
}
