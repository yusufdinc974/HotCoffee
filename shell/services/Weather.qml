pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The weather, from `hotcoffee weather` (Open-Meteo), every half hour.
// Off until a city is set: `hotcoffee set weather.city <city>`.
Singleton {
    id: root
    readonly property bool on: Settings.weatherCity !== ""
    property var now: ({})                 // weather.json
    readonly property bool ok: on && now.ok === true

    FileView {
        id: file
        path: Theme.stateDir + "/weather.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.now = JSON.parse(file.text()) } catch (e) { } }
    }
    Timer {
        interval: 30 * 60 * 1000; repeat: true; triggeredOnStart: true
        running: root.on
        onTriggered: fetch.running = true
    }
    onOnChanged: if (on) fetch.running = true
    Process { id: fetch; command: [Theme.riceId, "weather"] }
}
