-- Environment for apps started inside the session.
-- A login screen (GDM) starts Hyprland with PATH=/usr/local/bin:/usr/bin, which
-- leaves out ~/.local/bin, where install.sh puts the `hotcoffee` command: the
-- shell, the wallpaper and every HotCoffee key would then do nothing.
do
    local path, here = os.getenv("PATH") or "/usr/local/bin:/usr/bin", os.getenv("HOME") .. "/.local/bin"
    if not (":" .. path .. ":"):find(":" .. here .. ":", 1, true) then path = here .. ":" .. path end
    hl.env("PATH", path)
end
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")   -- Qt apps take the theme's colours (written by apply)
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("MOZ_ENABLE_WAYLAND", "1")
