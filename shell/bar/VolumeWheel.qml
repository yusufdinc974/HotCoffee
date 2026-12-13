import QtQuick
import qs.services

// The mouse wheel over the bar's volume: one notch is one step (Settings > Bar).
// `target: null` matters: with the default target the wheel never reached onWheel.
WheelHandler {
    property var sink
    property real rest: 0        // touchpads send small amounts: only whole notches count
    target: null
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
        if (!sink?.audio) return
        rest += event.angleDelta.y
        const notches = rest > 0 ? Math.floor(rest / 120) : Math.ceil(rest / 120)
        if (notches === 0) return
        rest -= notches * 120
        const next = Math.round((sink.audio.volume + notches * Settings.volumeStep / 100) * 100) / 100
        sink.audio.volume = Math.max(0, Math.min(1, next))
        if (notches > 0 && sink.audio.muted) sink.audio.muted = false    // turning it up means you want to hear it
    }
}
