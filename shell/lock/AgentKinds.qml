pragma Singleton
import QtQuick
import Quickshell
import qs.services

// The colour of each kind of step on the lock screen's board: reading is
// hollow, writing is ink, commands, tests and helpers wear the state colours.
Singleton {
    function color(kind) {
        return kind === "edit" ? Theme.ink : kind === "run" ? Theme.working : kind === "test" ? Theme.done
             : kind === "helper" ? Theme.accent : kind === "look" ? Theme.paper : Theme.muted
    }
}
