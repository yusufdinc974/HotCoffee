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
    keys: ["idle.dim", "idle.off", "idle.suspend", "idle.suspendOnAC", "power.batteryLow", "power.batteryCritical",
           "night.temperature", "notifications.timeout", "wallpaper.shuffle_minutes", "weather.city",
           "media.artColours", "games.gameMode", "vpn.provider", "bar.vpn"]

    // idle times are kept in seconds, shown in minutes
    readonly property int dimMin: Math.round(Prefs.get("idle.dim", 240) / 60)
    readonly property int offMin: Math.round(Prefs.get("idle.off", 480) / 60)
    readonly property int sleepMin: Math.round(Prefs.get("idle.suspend", 1200) / 60)
    readonly property bool sleepOnAC: Prefs.get("idle.suspendOnAC", false)
    readonly property int batLow: Prefs.get("power.batteryLow", 15)
    readonly property int batCritical: Prefs.get("power.batteryCritical", 7)
    readonly property int nightK: Prefs.get("night.temperature", 4000)
    readonly property int popupSec: Prefs.get("notifications.timeout", 6)
    readonly property int shuffle: Prefs.get("wallpaper.shuffle_minutes", 0)
    readonly property string city: Prefs.get("weather.city", "")
    readonly property bool artColours: Prefs.get("media.artColours", true)
    readonly property bool gameMode: Prefs.get("games.gameMode", true)
    readonly property string vpnProvider: Prefs.get("vpn.provider", "none")
    readonly property bool barVpn: Prefs.get("bar.vpn", true)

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
            title: "Low battery notice"
            hint: "A notice when the battery falls to this."
            Slider { from: 5; to: 50; suffix: " %"; value: page.batLow; onMoved: v => Prefs.set("power.batteryLow", v) }
        }
        SettingRow {
            title: "Critical battery warning"
            hint: "An urgent warning that stays until you plug in."
            Slider { from: 3; to: 30; suffix: " %"; value: page.batCritical; onMoved: v => Prefs.set("power.batteryCritical", v) }
        }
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
}
