-- Gaps, borders, corners and motion. Colours come from the theme.
-- The retro look: square corners, a solid ink outline and a hard shadow
-- offset to the bottom right, like a window from an old desktop.
local t, look, rgba = RICE.theme, RICE.look, RICE.rgba
local ink, shade = t.ink or t.text, t.shadow or t.ink or t.text

hl.config({
    general = {
        gaps_in     = look.gaps_in,
        gaps_out    = look.gaps_out,
        border_size = look.border,
        col = {
            active_border   = rgba(ink, 1),        -- one solid colour: the theme's ink
            inactive_border = rgba(ink, 0.55),
        },
        resize_on_border = true,
        layout = "dwindle",
    },

    decoration = {
        rounding       = look.rounding,
        active_opacity   = (look.opacity or 100) / 100,          -- Settings > Windows, in percent
        inactive_opacity = (look.opacity_inactive or 100) / 100,
        shadow = {
            enabled      = look.shadow ~= false,
            range        = 1,
            render_power = 1,
            sharp        = true,
            offset       = "5 5",
            color        = rgba(shade, 1),
            color_inactive = rgba(shade, 0.6),
        },
        blur = {
            enabled  = look.blur,
            size     = math.max(1, look.blur_size or 4),   -- Settings > Windows: blur strength
            passes   = 2,          -- kept light for the GTX 1650 / Iris Xe
            vibrancy = 0.17,
            -- darker behind a dark see-through terminal, lighter behind a light one
            brightness = look.blur_brightness or 1.0,
        },
    },

    animations = { enabled = look.animations ~= false },   -- a missing key means on

    dwindle = { preserve_split = true },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        background_color        = rgba(t.bg, 1),
        focus_on_activate       = true,
    },
})

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })
hl.curve("soft",         { type = "spring", mass = 1, stiffness = 238, damping = 24 })

hl.animation({ leaf = "global",       enabled = true, speed = 10,  bezier = "default" })
hl.animation({ leaf = "border",       enabled = true, speed = 5.4, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",      enabled = true, speed = 4.8, spring = "soft" })
hl.animation({ leaf = "windowsIn",    enabled = true, speed = 4.1, spring = "soft",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",   enabled = true, speed = 1.5, bezier = "quick",        style = "popin 87%" })
hl.animation({ leaf = "fade",         enabled = true, speed = 3,   bezier = "quick" })
hl.animation({ leaf = "layers",       enabled = true, speed = 3.8, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",     enabled = true, speed = 4,   bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",    enabled = true, speed = 1.5, bezier = "quick",        style = "fade" })
hl.animation({ leaf = "workspaces",   enabled = true, speed = 3.2, bezier = "easeOutQuint", style = "slide" })
