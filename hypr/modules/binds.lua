-- Keybindings. SUPER is the main modifier.
-- Binds for shell pieces that do not exist yet (launcher, agent glance, modes)
-- are added together with those pieces.
local mod  = "SUPER"
local apps = RICE.apps
local cli  = RICE.cli

local function run(cmd) return hl.dsp.exec_cmd(cmd) end
-- Straight to the shell, for keys pressed many times in a row (Alt + Tab)
local function shell(target, action)
    if RICE.shell then return run("qs -p '" .. RICE.shell .. "' ipc call " .. target .. " " .. action) end
    return run(cli .. " " .. (target == "switcher" and "switch" or target) .. " " .. action)
end

-- Apps
hl.bind(mod .. " + Return", run(apps.terminal),            { desc = "Terminal" })
hl.bind(mod .. " + E",      run(apps.files),               { desc = "Files" })
hl.bind(mod .. " + B",      run(apps.browser),             { desc = "Browser" })

-- Windows
hl.bind(mod .. " + Q",         hl.dsp.window.close(),                           { desc = "Close window" })
hl.bind(mod .. " + F",         hl.dsp.window.fullscreen({ mode = "fullscreen" }), { desc = "Fullscreen" })
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }),  { desc = "Maximize" })
hl.bind(mod .. " + G",         hl.dsp.window.float({ action = "toggle" }),      { desc = "Float / tile" })
hl.bind(mod .. " + J",         hl.dsp.layout("togglesplit"),                    { desc = "Flip split" })

-- Focus, move and resize with arrows
for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. d,           hl.dsp.focus({ direction = d }))
    hl.bind(mod .. " + SHIFT + " .. d,   hl.dsp.window.move({ direction = d }))
end
hl.bind(mod .. " + CTRL + left",  hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + right", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + up",    hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + down",  hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })

-- Workspaces 1-9: plain workspaces, for any windows
-- Key 0 is workspace 10. Sending works for empty workspaces too: Hyprland makes them.
-- workspaces.follow (Settings > Windows): go along with the window you send, or stay.
local follow = not (RICE.workspaces and RICE.workspaces.follow == false)
for i = 1, 10 do
    hl.bind(mod .. " + " .. (i % 10),           hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. (i % 10),   hl.dsp.window.move({ workspace = i, follow = follow }))
end
hl.bind(mod .. " + SHIFT + Space", hl.dsp.window.move({ workspace = "emptynm", follow = follow }), { desc = "Send the window to a new, empty workspace" })
hl.bind(mod .. " + SHIFT + Tab",   shell("overview", "send"), { desc = "Send the window to a workspace you pick (empty ones too)" })
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Scratchpad
hl.bind(mod .. " + S",         hl.dsp.workspace.toggle_special("scratch"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:scratch" }))

-- Test runs: Godot games started by Claude (or by you) open here, out of the way.
-- tests.place (Settings > Windows): drawer (a hidden workspace), a numbered workspace, or off.
hl.bind(mod .. " + D",         hl.dsp.workspace.toggle_special("tests"), { desc = "Show / hide the test runs drawer" })
hl.bind(mod .. " + SHIFT + D", hl.dsp.window.move({ workspace = "special:tests", follow = false }), { desc = "Send the window to the test runs drawer" })

-- Mouse
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Rice
hl.bind(mod .. " + T",         run(cli .. " theme next"),  { desc = "Next theme" })
hl.bind(mod .. " + SHIFT + T", run(cli .. " theme pick"),  { desc = "Choose a theme (and its bar colour)" })
hl.bind(mod .. " + W",         run(cli .. " wallpaper pick"), { desc = "Choose a wallpaper" })
hl.bind(mod .. " + SHIFT + W", run(cli .. " wallpaper next"), { desc = "Next wallpaper" })
hl.bind(mod .. " + A",         run(cli .. " island toggle"),  { desc = "Open / close the island" })
hl.bind(mod .. " + Space",     run(cli .. " launcher toggle"), { desc = "App launcher" })
hl.bind(mod .. " + SHIFT + A", run(cli .. " agent board"),    { desc = "Party: your agents" })
hl.bind(mod .. " + C",         run(cli .. " cal toggle"),     { desc = "Calendar" })
hl.bind(mod .. " + O",         run(cli .. " quest toggle"),   { desc = "Quest log" })
hl.bind(mod .. " + comma",     run(cli .. " settings"),       { desc = "Settings" })
hl.bind(mod .. " + N",         run(cli .. " notify toggle"),  { desc = "Notification centre" })
hl.bind(mod .. " + Tab",       shell("overview", "toggle"),   { desc = "Overview: every workspace and its windows" })
hl.bind("ALT + Tab",           shell("switcher", "next"),     { desc = "Switch windows (keep Alt down, Tab again)" })
hl.bind("ALT + SHIFT + Tab",   shell("switcher", "prev"),     { desc = "Switch windows, backwards" })
hl.bind("ALT + Alt_L",         shell("switcher", "done"),     { release = true, transparent = true })
hl.bind(mod .. " + I",         run(cli .. " quick toggle"),   { desc = "Quick settings: Wi-Fi, Bluetooth, sound, night light" })
hl.bind(mod .. " + U",         run(cli .. " show updates"),   { desc = "Updates: what can be updated" })
hl.bind(mod .. " + SHIFT + I", run(cli .. " show network"),   { desc = "Network: Wi-Fi and Bluetooth in full, pairing" })
hl.bind(mod .. " + V",         run(cli .. " pip"),            { desc = "Cinema PiP: small pinned window in a corner" })
hl.bind(mod .. " + SHIFT + V", run(cli .. " show clip"),     { desc = "Clipboard history, pictures too, with pins" })
hl.bind(mod .. " + P",         run(cli .. " media playing"),  { desc = "Media: what is playing" })
hl.bind(mod .. " + SHIFT + G", run(cli .. " media games"),    { desc = "Games shelf" })
hl.bind(mod .. " + SHIFT + M", run(cli .. " music toggle"),   { desc = "Music effects on / off" })
hl.bind(mod .. " + SHIFT + P", run(cli .. " show projects"), { desc = "Projects" })
hl.bind(mod .. " + SHIFT + C", run(cli .. " show school"),   { desc = "School" })
hl.bind(mod .. " + R",         run(cli .. " show read"),     { desc = "Read" })
hl.bind(mod .. " + SHIFT + N", run(cli .. " show note"),     { desc = "Quick note" })
hl.bind(mod .. " + H",         run(cli .. " focus show"),    { desc = "Focus timer: rounds of work and breaks" })
hl.bind(mod .. " + Y",         run(cli .. " snap show"),     { desc = "Snapshots: save and bring back window layouts" })
for i = 1, 4 do   -- a snapshot on a key (Super + Y, then 1-4 on one)
    hl.bind(mod .. " + CTRL + " .. i, run(cli .. " snap restore --slot " .. i))
end
hl.bind(mod .. " + K",         run(cli .. " keys toggle"),    { desc = "This key sheet" })
hl.bind(mod .. " + slash",     run(cli .. " keys toggle"))   -- the same on US keyboards (on Turkish Q, / needs Shift)
hl.bind(mod .. " + SHIFT + R", hl.dsp.reload_config(),     { desc = "Reload config" })

-- Modes: F1 is normal; pressing a mode's key again also returns to normal
hl.bind(mod .. " + M",  run(cli .. " mode menu"),   { desc = "Mode menu" })
hl.bind(mod .. " + F1", run(cli .. " mode normal"), { desc = "Normal mode" })
for i, name in ipairs({ "focus", "zen", "meeting", "cinema", "game" }) do
    hl.bind(mod .. " + F" .. (i + 1), run(cli .. " mode toggle " .. name), { desc = name:gsub("^%l", string.upper) .. " mode" })
end

-- Screenshots: region, and whole screen
hl.bind("Print",         run(cli .. " shot region"))
hl.bind("SHIFT + Print", run(cli .. " shot screen"))
hl.bind("CTRL + Print",  run(cli .. " shot draw"),  { desc = "Screenshot of a region, then draw on it" })
hl.bind("ALT + Print",   run(cli .. " shot text"),  { desc = "Copy the text in a region" })
hl.bind(mod .. " + X",         run(cli .. " show capture"),     { desc = "Capture: screenshot, draw, copy text, record, colour" })
hl.bind(mod .. " + SHIFT + X", run(cli .. " record toggle"),    { desc = "Record the screen / stop recording" })
hl.bind(mod .. " + period",    run(cli .. " launcher emoji"),   { desc = "Emoji" })
hl.bind(mod .. " + SHIFT + period", run(cli .. " launcher symbols"), { desc = "Symbols: arrows, maths, money, kaomoji" })
hl.bind(mod .. " + CTRL + period",  run(cli .. " launcher colours"), { desc = "Colours: pick one, your palette, hex to rgb" })

-- Session
hl.bind(mod .. " + SHIFT + E", run(cli .. " power toggle"), { desc = "Power menu" })
hl.bind(mod .. " + L",         run(cli .. " lock"),         { desc = "Lock the screen (once switched on in Settings)" })
hl.bind(mod .. " + SHIFT + L", run(cli .. " lock watch"),   { desc = "Lock, showing the agents board" })

-- Laptop keys
hl.bind("XF86AudioRaiseVolume",  run("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  run("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         run("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true })
hl.bind("XF86AudioMicMute",      run("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true })
hl.bind("XF86MonBrightnessUp",   run("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", run("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })
hl.bind("XF86AudioNext",  run("playerctl next"),       { locked = true })
hl.bind("XF86AudioPlay",  run("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", run("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  run("playerctl previous"),   { locked = true })
