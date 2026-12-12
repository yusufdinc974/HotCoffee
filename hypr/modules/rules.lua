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

-- Our own shell surfaces get blur behind them.
hl.layer_rule({
    name  = "shell-blur",
    match = { namespace = "^" .. RICE.id .. "-.*" },
    blur = true,
    ignore_alpha = 0.3,
})
