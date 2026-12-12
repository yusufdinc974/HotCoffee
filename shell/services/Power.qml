pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick

// Keep awake (read from awake.json, which `hotcoffee awake` writes), and the
// low-battery warnings: one notice at the low mark, a louder one at the
// critical mark, each once per discharge.
Singleton {
    id: root

    // ---------- keep awake ----------
    property bool awake: false
    function toggleAwake() { Quickshell.execDetached([Theme.riceId, "awake", "toggle"]) }
    FileView {
        id: awakeFile
        path: Theme.stateDir + "/awake.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { root.awake = JSON.parse(awakeFile.text()).on === true } catch (e) { } }
        onLoadFailed: root.awake = false
    }

    // ---------- night light (hyprsunset, through `hotcoffee night`) ----------
    property bool night: false
    property int nightTemperature: 4000
    function toggleNight() { Quickshell.execDetached([Theme.riceId, "night", "toggle"]) }
    FileView {
        id: nightFile
        path: Theme.stateDir + "/night.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(nightFile.text())
                root.night = d.on === true
                if (d.temperature) root.nightTemperature = d.temperature
            } catch (e) { }
        }
        onLoadFailed: root.night = false
    }

    // ---------- screen recording (`hotcoffee record`) ----------
    property bool recording: false
    property int recordStarted: 0      // seconds since 1970
    function stopRecording() { Quickshell.execDetached([Theme.riceId, "record", "stop"]) }
    FileView {
        id: recordFile
        path: Theme.stateDir + "/record.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const d = JSON.parse(recordFile.text())
                root.recording = d.on === true
                root.recordStarted = d.started ?? 0
            } catch (e) { }
        }
        onLoadFailed: root.recording = false
    }

    // ---------- battery ----------
    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: battery?.isLaptopBattery ?? false
    readonly property real percent: Math.round((battery?.percentage ?? 1) * 100)
    readonly property bool discharging: hasBattery && battery.state === UPowerDeviceState.Discharging
    readonly property int lowMark: Settings.batteryLow
    readonly property int criticalMark: Settings.batteryCritical
    property int warned: 0        // 0 none yet, 1 low, 2 critical: reset when plugged in

    onDischargingChanged: if (!discharging) warned = 0
    onPercentChanged: { check(); checkUnplug() }
    Component.onCompleted: check()
    function check() {
        if (!discharging) return
        if (percent <= criticalMark && warned < 2) {
            warned = 2
            Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Battery", "-i", "battery-caution",
                "Battery at " + percent + "%", "Plug in now: the laptop will sleep soon."])
        } else if (percent <= lowMark && warned < 1) {
            warned = 1
            Quickshell.execDetached(["notify-send", "-a", "Battery", "-i", "battery-low",
                "Battery at " + percent + "%", "Time to find the charger."])
        }
    }

    // ---------- a soft charge limit: a notice to unplug (power.unplugAt) ----------
    readonly property bool charging: hasBattery && battery.state === UPowerDeviceState.Charging
    property bool toldUnplug: false
    onChargingChanged: { if (!charging) toldUnplug = false; checkUnplug() }
    function checkUnplug() {
        if (!charging || toldUnplug || Settings.unplugAt <= 0 || percent < Settings.unplugAt) return
        toldUnplug = true
        Quickshell.execDetached(["notify-send", "-a", "Battery", "-i", "battery-full-charging",
            "Battery at " + percent + "%", "You can unplug now: stopping at " + Settings.unplugAt + "% keeps the battery healthy longer."])
    }

    // ---------- power profile by power source (power.profileOnBattery / profileOnAC) ----------
    readonly property bool onBattery: UPower.onBattery
    onOnBatteryChanged: applyProfile()
    function applyProfile() {
        const want = onBattery ? Settings.profileOnBattery : Settings.profileOnAC
        const map = { saver: PowerProfile.PowerSaver, balanced: PowerProfile.Balanced, performance: PowerProfile.Performance }
        if (!(want in map) || (want === "performance" && !PowerProfiles.hasPerformanceProfile)) return
        PowerProfiles.profile = map[want]
    }
}
