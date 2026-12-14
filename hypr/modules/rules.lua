-- Window and layer rules.
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})

-- The shell's own windows (Party, and the ones to come) open floating in the
-- middle, like a window on an old desktop. You can still tile them.
hl.window_rule({
    name  = "hotcoffee-windows",
    match = { title = "^HotCoffee .*" },
    float = true,
    center = true,
})

-- Test runs: a Godot game (Claude's test runs, or F5 in the editor) opens with
-- the title "Godot" and its project's name as class; the editor's class is
-- "Godot" itself, so the editor is left alone. A test run opens silently in
-- the test runs drawer (Super + D) or on a numbered workspace, never takes the
-- keys, and cannot pull itself to the front.
-- tests.place (Settings > Windows): "drawer", "workspace" (tests.workspace) or "off".
local tests = RICE.tests or {}
if tests.place ~= "off" then
    local where = tests.place == "workspace" and tostring(tests.workspace or 9) or "special:tests"
    hl.window_rule({
        name  = "test-runs",
        match = { initial_title = "^Godot$", initial_class = "negative:^Godot$" },
        workspace        = where .. " silent",
        no_initial_focus = true,
        suppress_event   = "maximize activate activatefocus",
    })
end

-- Our own shell surfaces get blur behind them.
hl.layer_rule({
    name  = "shell-blur",
    match = { namespace = "^" .. RICE.id .. "-.*" },
    blur = true,
    ignore_alpha = 0.3,
})
