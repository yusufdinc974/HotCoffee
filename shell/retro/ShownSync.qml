import QtQuick

// A window's `shown` and whether it is really on screen stay one. When the
// compositor closes the window itself (Super + Q, killactive), Qt sets
// `visible` by hand, which cuts the `visible: shown` binding: then `shown`
// stayed true and the next open did nothing. Put one in every such window:
//     ShownSync { owner: win }
Connections {
    required property var owner
    target: owner
    function onShownChanged() { if (owner.visible !== owner.shown) owner.visible = owner.shown }
    function onVisibleChanged() { if (owner.visible !== owner.shown) owner.shown = owner.visible }
}
