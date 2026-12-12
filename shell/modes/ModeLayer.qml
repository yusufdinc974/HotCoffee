import QtQuick
import Quickshell

// What the modes draw on one screen, instead of the bar and the island:
// the focus line, the zen edge glow, the meeting chip and the small toast.
Scope {
    id: layer
    property var screen
    FocusLine   { screen: layer.screen }
    EdgeGlow    { screen: layer.screen }
    MeetingChip { screen: layer.screen }
    Toast       { screen: layer.screen }
}
