pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Who is listening, watching or sharing the screen right now:
//   microphone  PipeWire streams that record audio
//   camera      programs holding /dev/video* open, and PipeWire video streams
//   screen      a screen share through the desktop portal
// The bar shows a red sign while any is in use; quick settings names the apps.
Singleton {
    id: root

    readonly property var cfg: Settings.all.privacy ?? ({})
    readonly property bool shown: cfg.indicator ?? true
    readonly property bool notify: cfg.notify ?? true

    function cls(n) { return n.properties?.["media.class"] ?? "" }
    function appOf(n) {
        const p = n.properties ?? ({})
        return p["application.name"] || p["application.process.binary"] || p["node.description"] || p["node.name"] || "an app"
    }
    readonly property var nodes: Pipewire.nodes.values
    readonly property var micApps: unique(nodes.filter(n => cls(n) === "Stream/Input/Audio" && !isMeter(n)).map(appOf))
    readonly property var screenApps: unique(nodes.filter(n => (n.properties?.["node.name"] ?? "").startsWith("xdph")).map(() => "Screen share"))
    readonly property var pwCameraApps: unique(nodes.filter(n => cls(n) === "Stream/Input/Video" && !(n.properties?.["node.name"] ?? "").startsWith("xdph")).map(appOf))
    property var v4lApps: []
    readonly property var cameraApps: unique(pwCameraApps.concat(v4lApps))
    readonly property bool mic: micApps.length > 0
    readonly property bool camera: cameraApps.length > 0
    readonly property bool screen: screenApps.length > 0
    readonly property bool any: mic || camera || screen

    // Our own level meter (cava) records the speakers' monitor, not the microphone
    function isMeter(n) {
        const p = n.properties ?? ({})
        return (p["application.process.binary"] ?? "") === "cava" || (p["stream.capture.sink"] ?? "") === "true"
    }
    function unique(list) { return list.filter((x, i) => list.indexOf(x) === i) }
    function line() {
        const parts = []
        if (mic) parts.push("Microphone: " + micApps.join(", "))
        if (camera) parts.push("Camera: " + cameraApps.join(", "))
        if (screen) parts.push("Screen is being shared")
        return parts.join("  ·  ")
    }

    // the camera: programs with /dev/video* open (PipeWire itself does not count)
    Process {
        id: scan
        command: ["sh", "-c", "find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/video*' -printf '%h\\n' 2>/dev/null | cut -d/ -f3 | sort -u | " +
                  "while read p; do cat /proc/$p/comm 2>/dev/null; done | grep -vxE 'pipewire|wireplumber|pipewire-pulse' | sort -u"]
        stdout: StdioCollector { onStreamFinished: root.v4lApps = text.split("\n").filter(l => l.trim() !== "") }
    }
    Timer { interval: 4000; repeat: true; running: true; triggeredOnStart: true; onTriggered: scan.running = true }

    // one notice each time something starts
    property bool wasMic: false
    property bool wasCamera: false
    onMicChanged: { if (mic && !wasMic && notify) tell("Microphone on", micApps.join(", ") + " is listening"); wasMic = mic }
    onCameraChanged: { if (camera && !wasCamera && notify) tell("Camera on", cameraApps.join(", ") + " is using the camera"); wasCamera = camera }
    function tell(title, body) { Quickshell.execDetached(["notify-send", "-a", "Privacy", "-i", "dialog-information", title, body]) }
}
