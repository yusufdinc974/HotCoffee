-- Keyboard layout comes from the installer's question (settings.json).
hl.config({
    input = {
        kb_layout  = RICE.keyboard.layout,
        kb_variant = RICE.keyboard.variant or "",
        -- 2: the keyboard stays with the window you clicked (a pop-up keeps it while the
        -- mouse wanders); 1: focus follows the mouse. Settings > Windows.
        follow_mouse = RICE.look.focus_follows_mouse and 1 or 2,
        float_switch_override_focus = RICE.look.focus_follows_mouse and 1 or 0,
        sensitivity  = 0,
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
        },
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
