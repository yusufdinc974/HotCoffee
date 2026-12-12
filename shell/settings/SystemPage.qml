import QtQuick
import qs.services
import qs.settings.controls

// Everything the desktop does by itself: when the screen dims and sleeps,
// battery warnings, the night light, pop-ups, wallpapers, weather.
Page {
    id: page
    name: "system"; icon: String.fromCodePoint(0xf013)
    title: "System"
    blurb: "When the screen dims and sleeps, warnings, night light, pop-ups, wallpapers and weather."
    keys: ["idle.dim", "idle.off", "idle.suspend", "idle.suspendOnAC", 
           "night.temperature", "notifications.timeout", "wallpaper.shuffle_minutes", "weather.city",
           "media.artColours", "games.gameMode", "vpn.provider", "bar.vpn", "updates.hours", "updates.notify", "bar.updates", "updates.flatpak", "updates.self", "privacy.indicator", "privacy.notify",
           "notifications.plan", "notifications.from", "notifications.to", "notifications.days", "bar.dnd"]

    // idle times are kept in seconds, shown in minutes
    readonly property int dimMin: Math.round(Prefs.get("idle.dim", 240) / 60)
    readonly property int offMin: Math.round(Prefs.get("idle.off", 480) / 60)
    readonly property int sleepMin: Math.round(Prefs.get("idle.suspend", 1200) / 60)
    readonly property bool sleepOnAC: Prefs.get("idle.suspendOnAC", false)
    readonly property int nightK: Prefs.get("night.temperature", 4000)
    readonly property int popupSec: Prefs.get("notifications.timeout", 6)
    readonly property int shuffle: Prefs.get("wallpaper.shuffle_minutes", 0)
    readonly property string city: Prefs.get("weather.city", "")
    readonly property bool artColours: Prefs.get("media.artColours", true)
    readonly property bool gameMode: Prefs.get("games.gameMode", true)
    readonly property bool privShown: Prefs.get("privacy.indicator", true)
    readonly property bool privNotify: Prefs.get("privacy.notify", true)
    readonly property int updHours: Prefs.get("updates.hours", 6)
    readonly property bool updNotify: Prefs.get("updates.notify", true)
    readonly property bool updBar: Prefs.get("bar.updates", true)
    readonly property bool updFlatpak: Prefs.get("updates.flatpak", true)
    readonly property bool updSelf: Prefs.get("updates.self", true)
    readonly property string vpnProvider: Prefs.get("vpn.provider", "none")
    readonly property bool barVpn: Prefs.get("bar.vpn", true)
    readonly property bool quietPlan: Prefs.get("notifications.plan", false)
    readonly property string quietFrom: Prefs.get("notifications.from", "22:00")
    readonly property string quietTo: Prefs.get("notifications.to", "07:00")
    readonly property string quietDays: Prefs.get("notifications.days", "daily")
    readonly property bool barDnd: Prefs.get("bar.dnd", true)
    // quiet hours move in half hours: 0 is 00:00, 47 is 23:30
    function slot(t) { const m = /^(\d{1,2}):(\d{2})$/.exec(t || ""); return m ? Math.min(47, (+m[1]) * 2 + (+m[2] >= 30 ? 1 : 0)) : 0 }
    function clock(i) { return String(Math.floor(i / 2)).padStart(2, "0") + (i % 2 ? ":30" : ":00") }

    Section {
        SettingRow {
            title: "Dim the screen after"
            hint: "Minutes without a key or a touch. 0 never dims."
            Slider { from: 0; to: 60; suffix: " min"; value: page.dimMin; onMoved: v => Prefs.set("idle.dim", v * 60) }
        }
        SettingRow {
            title: "Turn the screen off after"
            hint: "0 keeps it on."
            Slider { from: 0; to: 120; suffix: " min"; value: page.offMin; onMoved: v => Prefs.set("idle.off", v * 60) }
        }
        SettingRow {
            title: "Sleep after"
            hint: "The laptop suspends. 0 never sleeps by itself."
            Slider { from: 0; to: 240; step: 5; suffix: " min"; value: page.sleepMin; onMoved: v => Prefs.set("idle.suspend", v * 60) }
        }
        SettingRow {
            title: "Sleep when plugged in"
            hint: "Off: on the charger the screen still dims and turns off, but the laptop stays awake."
            line: false
            Toggle { on: page.sleepOnAC; onToggled: v => Prefs.set("idle.suspendOnAC", v) }
        }
    }

    Section {
        SettingRow {
            title: "Night light warmth"
            hint: "Lower is warmer and more orange. Used the next time the night light comes on."
            Slider { from: 2500; to: 6000; step: 100; suffix: " K"; value: page.nightK; onMoved: v => Prefs.set("night.temperature", v) }
        }
        SettingRow {
            title: "Pop-ups stay for"
            hint: "Seconds a notification stays on the screen."
            line: false
            Slider { from: 2; to: 30; suffix: " s"; value: page.popupSec; onMoved: v => Prefs.set("notifications.timeout", v) }
        }
    }

    Section {
        SettingRow {
            title: "Quiet hours"
            hint: "Do not disturb switches on by itself at the start and off at the end. Urgent ones still pop up."
            Toggle { on: page.quietPlan; onToggled: v => Prefs.set("notifications.plan", v) }
        }
        SettingRow {
            title: "From"
            hint: "Left and Right move half an hour."
            enabled: page.quietPlan
            Stepper { from: 0; to: 47; wrap: true; implicitWidth: 130; value: page.slot(page.quietFrom); label: page.clock; onMoved: v => Prefs.set("notifications.from", page.clock(v)) }
        }
        SettingRow {
            title: "Until"
            enabled: page.quietPlan
            Stepper { from: 0; to: 47; wrap: true; implicitWidth: 130; value: page.slot(page.quietTo); label: page.clock; onMoved: v => Prefs.set("notifications.to", page.clock(v)) }
        }
        SettingRow {
            title: "On"
            hint: "The day the quiet hours start."
            enabled: page.quietPlan
            Segmented {
                model: [{ value: "daily", label: "Every day" }, { value: "weekdays", label: "Mon to Fri" }, { value: "weekends", label: "Sat and Sun" }]
                value: page.quietDays
                onPicked: v => Prefs.set("notifications.days", v)
            }
        }
        SettingRow {
            title: "Bell in the bar while quiet"
            line: false
            Toggle { on: page.barDnd; onToggled: v => Prefs.set("bar.dnd", v) }
        }
    }

    Section {
        SettingRow {
            title: "Change the wallpaper every"
            hint: "Minutes, through the theme's pictures. 0 keeps one picture."
            Slider { from: 0; to: 120; step: 5; suffix: " min"; value: page.shuffle; onMoved: v => Prefs.set("wallpaper.shuffle_minutes", v) }
        }
        SettingRow {
            title: "Weather city"
            hint: "Only this name is sent, to Open-Meteo. Empty turns weather off."
            Field { value: page.city; placeholder: "e.g. Istanbul"; onEdited: v => Prefs.set("weather.city", v) }
        }
        SettingRow {
            title: "Album cover colours"
            hint: "The media window takes its colours from the song's cover."
            Toggle { on: page.artColours; onToggled: v => Prefs.set("media.artColours", v) }
        }
        SettingRow {
            title: "Game mode for games"
            hint: "Starting a game turns off blur, shadows and motion until it ends."
            line: false
            Toggle { on: page.gameMode; onToggled: v => Prefs.set("games.gameMode", v) }
        }
    }

    Section {
        SettingRow {
            title: "VPN app"
            hint: "WireGuard and OpenVPN files work without one (quick settings > VPN). Mullvad runs its own service; Proton's app adds its servers to the list."
            Segmented {
                model: [{ value: "none", label: "None" }, { value: "mullvad", label: "Mullvad" }, { value: "proton", label: "Proton" }]
                value: page.vpnProvider
                onPicked: v => Prefs.set("vpn.provider", v)
            }
        }
        SettingRow {
            title: "VPN in the bar"
            hint: "A shield next to the network while a VPN is on."
            line: false
            Toggle { on: page.barVpn; onToggled: v => Prefs.set("bar.vpn", v) }
        }
    }

    Section {
        SettingRow {
            title: "Look for updates every"
            hint: "Hours. Packages, Flatpak apps and HotCoffee itself; nothing installs by itself. 0 checks only when you ask (Super + U)."
            Slider { from: 0; to: 24; suffix: " h"; value: page.updHours; onMoved: v => Prefs.set("updates.hours", v) }
        }
        SettingRow {
            title: "A notice for new updates"
            Toggle { on: page.updNotify; onToggled: v => Prefs.set("updates.notify", v) }
        }
        SettingRow {
            title: "Updates in the bar"
            hint: "A box with how many wait, and a restart sign after a kernel update."
            Toggle { on: page.updBar; onToggled: v => Prefs.set("bar.updates", v) }
        }
        SettingRow {
            title: "Check Flatpak apps"
            Toggle { on: page.updFlatpak; onToggled: v => Prefs.set("updates.flatpak", v) }
        }
        SettingRow {
            title: "Check HotCoffee itself"
            hint: "Looks at the HotCoffee repository for new changes."
            line: false
            Toggle { on: page.updSelf; onToggled: v => Prefs.set("updates.self", v) }
        }
    }

    Section {
        SettingRow {
            title: "Microphone and camera sign"
            hint: "A red sign in the bar while an app listens, films or shares the screen. Quick settings names the app."
            Toggle { on: page.privShown; onToggled: v => Prefs.set("privacy.indicator", v) }
        }
        SettingRow {
            title: "A notice when they switch on"
            line: false
            Toggle { on: page.privNotify; onToggled: v => Prefs.set("privacy.notify", v) }
        }
    }
}
