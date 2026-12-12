pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// CPU use, memory and the processor's temperature, read from /proc and /sys
// every few seconds, but only while something shows them (`users` > 0).
Singleton {
    id: root
    property int users: 0
    property real cpu: 0          // 0..1
    property real memUsed: 0      // GiB
    property real memTotal: 0
    property int temp: 0          // °C, the hottest zone
    property var last: null       // [busy, total] from /proc/stat

    Timer {
        interval: 3000; repeat: true; triggeredOnStart: true
        running: root.users > 0
        onTriggered: read.running = true
    }
    Process {
        id: read
        command: ["sh", "-c", "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const f = lines[0].split(/\s+/).slice(1).map(Number)
                const idle = f[3] + (f[4] || 0), total = f.reduce((a, b) => a + b, 0)
                if (root.last) {
                    const dt = total - root.last[1], db = (total - idle) - root.last[0]
                    if (dt > 0) root.cpu = Math.max(0, Math.min(1, db / dt))
                }
                root.last = [total - idle, total]
                const kb = name => Number((lines.find(l => l.startsWith(name)) ?? "0 0").split(/\s+/)[1])
                root.memTotal = kb("MemTotal") / 1048576
                root.memUsed = root.memTotal - kb("MemAvailable") / 1048576
                const temps = lines.slice(3).map(Number).filter(t => t > 0 && t < 150000)
                root.temp = temps.length ? Math.round(Math.max(...temps) / 1000) : 0
            }
        }
    }
}
