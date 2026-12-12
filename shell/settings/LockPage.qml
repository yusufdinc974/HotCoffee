import QtQuick
import Quickshell
import Quickshell.Services.Pam
import qs.services
import qs.settings.controls

// The lock screen: when it is on, what it shows, and how it keeps agents
// running behind it. Login screen and boot splash join this page later.
Page {
    id: page
    name: "lock"; icon: String.fromCodePoint(0xf023)
    title: "Lock & login"
    blurb: "The lock screen, the agents board it can show while you are away, the login screen and the boot splash."
    keys: ["lock.enabled", "lock.mode", "lock.backdrop", "lock.showProjects", "lock.screenOn",
           "power.lockOnSuspend", "power.agentsKeepAwake", "greeter.session", "greeter.backdrop"]

    readonly property bool enabled_: Prefs.get("lock.enabled", false)
    readonly property string mode: Prefs.get("lock.mode", "auto")
    readonly property string backdrop: Prefs.get("lock.backdrop", "wallpaper")
    readonly property bool showProjects: Prefs.get("lock.showProjects", false)
    readonly property bool keepAwake: Prefs.get("lock.keepAwake", true)
    readonly property bool screenOn: Prefs.get("lock.screenOn", true)
    readonly property bool onSuspend: Prefs.get("power.lockOnSuspend", false)
    readonly property bool agentsAwake: Prefs.get("power.agentsKeepAwake", true)
    readonly property string greeterSession: Prefs.get("greeter.session", "hyprland")
    readonly property string greeterBackdrop: Prefs.get("greeter.backdrop", "wallpaper")

    // The lock only goes on after your password has opened it once, here,
    // through the same PAM check the lock uses. Nothing is stored.
    property string tested: ""        // "", "checking", "ok", or what went wrong
    property string pending: ""
    function test(password) {
        if (pam.active) return
        pending = password
        tested = "checking"
        if (!pam.start()) tested = "Password check is not available on this system"
    }
    PamContext {
        id: pam
        config: Settings.lockPamService
        onPamMessage: if (responseRequired) respond(page.pending)
        onCompleted: result => {
            page.pending = ""
            page.tested = result === PamResult.Success ? "ok" : "That password did not open it. Try again."
        }
        onError: error => { page.pending = ""; page.tested = "Password check is not available (" + PamError.toString(error) + ")" }
    }

    Section {
        SettingRow {
            title: "Try your password"
            hint: page.tested === "ok" ? "It works: the lock screen will open with it. You can switch the lock on."
                : page.tested === "checking" ? "Checking…"
                : page.tested !== "" ? page.tested
                : "Type it and press Enter. The lock stays off until it has opened once."
            Field { secret: true; placeholder: "Password"; onEdited: v => page.test(v) }
        }
        SettingRow {
            title: "Lock screen"
            hint: "Super + L locks. Super + Shift + L locks with the agents board."
            enabled: page.enabled_ || page.tested === "ok"
            Toggle { on: page.enabled_; onToggled: v => Prefs.set("lock.enabled", v) }
        }
        SettingRow {
            title: "Lock before sleep"
            hint: "The laptop is locked when it wakes up again."
            line: false
            enabled: page.enabled_
            Toggle { on: page.onSuspend; onToggled: v => Prefs.set("power.lockOnSuspend", v) }
        }
    }

    Section {
        SettingRow {
            title: "What the lock shows"
            hint: "Agents: a board of who is working, how long and on what kind of step. Auto shows it while any agent is open."
            Segmented {
                model: [{ value: "auto", label: "Auto" }, { value: "watch", label: "Agents" }, { value: "plain", label: "Clock" }]
                value: page.mode
                onPicked: v => Prefs.set("lock.mode", v)
            }
        }
        SettingRow {
            title: "Behind the lock"
            hint: "Your wallpaper, dimmed, or the theme's drawn pattern."
            Segmented {
                model: [{ value: "wallpaper", label: "Wallpaper" }, { value: "pattern", label: "Pattern" }]
                value: page.backdrop
                onPicked: v => Prefs.set("lock.backdrop", v)
            }
        }
        SettingRow {
            title: "Project names on the board"
            hint: "Off: agents show as Claude 1, Codex 2. Prompts, files and commands are never shown."
            line: false
            Toggle { on: page.showProjects; onToggled: v => Prefs.set("lock.showProjects", v) }
        }
    }

    Section {
        SettingRow {
            title: "No sleep while agents work"
            hint: "Locked or not, the laptop does not go to sleep by itself while an agent is working."
            Toggle { on: page.agentsAwake; onToggled: v => Prefs.set("power.agentsKeepAwake", v) }
        }
        SettingRow {
            title: "Keep the board on screen"
            hint: "While agents work and the board shows, the screen does not dim or turn off."
            line: false
            enabled: page.agentsAwake
            Toggle { on: page.screenOn; onToggled: v => Prefs.set("lock.screenOn", v) }
        }
    }

    Section {
        SettingRow {
            title: "Login screen"
            hint: "A HotCoffee login screen instead of GDM. Run " + Settings.riceId + " greeter install, then test, then enable: each prints the commands. "
                + Settings.riceId + " greeter disable brings GDM back."
        }
        SettingRow {
            title: "Desktop picked at login"
            hint: "Left / Right on the login screen picks another for one time."
            Segmented {
                model: [{ value: "hyprland", label: "Hyprland" }, { value: "gnome", label: "GNOME" }]
                value: page.greeterSession
                onPicked: v => Prefs.set("greeter.session", v)
            }
        }
        SettingRow {
            title: "Behind the login"
            line: false
            Segmented {
                model: [{ value: "wallpaper", label: "Wallpaper" }, { value: "pattern", label: "Pattern" }]
                value: page.greeterBackdrop
                onPicked: v => Prefs.set("greeter.backdrop", v)
            }
        }
    }

    Section {
        SettingRow {
            title: "Boot splash"
            line: false
            hint: "A coffee cup and a row of blocks while the laptop starts, in this theme's colours. Run " + Settings.riceId
                + " splash install, then test, then enable: each prints the commands. After a theme change, "
                + Settings.riceId + " splash update puts the new colours in."
        }
    }
}
