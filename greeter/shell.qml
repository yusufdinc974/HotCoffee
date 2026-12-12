import QtQuick
import Quickshell

// The HotCoffee login screen. greetd starts it inside cage (a one-window
// compositor) as the `greeter` user, from a copy in /var/lib/hotcoffee-greeter
// that `hotcoffee greeter sync` keeps up to date with your theme.
ShellRoot {
    FloatingWindow {
        id: win
        color: "black"
        implicitWidth: 1280; implicitHeight: 800
        title: "HotCoffee login"
        Greeter { anchors.fill: parent }
    }
}
