-- Keyboard layout comes from the installer's question (settings.json).
hl.config({
    input = {
        kb_layout  = RICE.keyboard.layout,
        kb_variant = RICE.keyboard.variant or "",
        -- 1: focus follows the mouse; 2: it stays with the window you clicked
        -- (Settings > Windows). Either way the shell's pop-ups hold it while open
        -- (shell/services/FocusHold), and moving between a floating dialog and a
        -- tiled window never steals it (float_switch_override_focus 0).
        follow_mouse = RICE.look.focus_follows_mouse == false and 2 or 1,
        float_switch_override_focus = 0,
        sensitivity  = 0,
        touchpad = {
            natural_scroll       = true,
            tap_to_click         = true,
            disable_while_typing = true,
        },
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
