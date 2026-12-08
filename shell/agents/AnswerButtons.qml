import QtQuick
import QtQuick.Layouts
import qs.services

// What you can do when an agent needs you: Allow or Deny right here when its
// question is waiting on the desktop, otherwise go and answer in its terminal.
RowLayout {
    id: root
    required property var session
    property bool compact: false
    signal acted()
    readonly property string key: session.helper ? session.parentKey : session.key
    spacing: 8

    PillButton {
        visible: Agents.canAnswer(root.session)
        text: "Allow"; primary: true; tint: Theme.done
        onPressed: { Agents.answer(root.key, "allow"); root.acted() }
    }
    PillButton {
        visible: Agents.canAnswer(root.session)
        text: "Deny"; primary: true; tint: Theme.needs
        onPressed: { Agents.answer(root.key, "deny"); root.acted() }
    }
    PillButton {
        visible: (root.session.window ?? "") !== ""
        text: Agents.canAnswer(root.session) ? "Terminal" : (root.compact ? "Answer" : "Answer in terminal")
        primary: !Agents.canAnswer(root.session); tint: Theme.needs
        onPressed: { Agents.focusWindow(root.key); root.acted() }
    }
}
