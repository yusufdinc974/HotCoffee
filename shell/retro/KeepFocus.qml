import QtQuick

// Keeps the keys in a window when the focused control goes away (a list row
// rebuilt after its data changed). A row that had the keys calls `lost()` as
// it goes; a moment later the keys move to what `pick()` returns (the same
// row, rebuilt) or to `fallback`, so the keyboard never ends up nowhere.
QtObject {
    id: keep
    property Item fallback: null
    property var pick: null               // optional: () => Item, tried first
    function restore() {
        const item = pick ? pick() : null
        if (item) item.forceActiveFocus()
        else if (fallback) fallback.forceActiveFocus()
    }
    function lost() { Qt.callLater(restore) }
}
