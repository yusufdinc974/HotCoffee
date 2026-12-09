-- Entry point of the Hyprland side of the rice.
-- ~/.config/hypr/hyprland.lua (written by install.sh) only points here.
--
-- Everything that changes at runtime (theme colours, keyboard layout) comes
-- from one generated file, so the modules below never need editing to retheme.

local home  = os.getenv("HOME")
local id    = RICE_ID or "hotcoffee"
local state = (os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")) .. "/" .. id .. "/hypr.lua"

local defaults = {
    id       = id,
    cli      = id,
    theme    = {
        mode = "dark",
        bg = "1c1a26", surface = "221f2e", text = "ece6fb", muted = "a49cbc",
        accent = "b8a6ff", working = "b8a6ff", needs = "ffa8c5", done = "a8e6cf",
    },
    keyboard = { layout = "us", variant = "" },
    look     = { gaps_in = 5, gaps_out = 12, border = 2, rounding = 14, blur = true, animations = true, scale = 1 },
    apps     = { terminal = "kitty", files = "nautilus", browser = "firefox" },
}

local ok, generated = pcall(dofile, state)
if not ok or type(generated) ~= "table" then generated = {} end

local function merge(base, over)
    local out = {}
    for k, v in pairs(base) do out[k] = v end
    for k, v in pairs(over) do
        if type(v) == "table" and type(out[k]) == "table" then out[k] = merge(out[k], v) else out[k] = v end
    end
    return out
end

RICE = merge(defaults, generated)

-- "b8a6ff", 0.9 -> "rgba(b8a6ffe6)"
function RICE.rgba(hex, alpha)
    return string.format("rgba(%s%02x)", hex, math.floor((alpha or 1) * 255 + 0.5))
end

require("hypr.modules.env")
require("hypr.modules.monitors")
require("hypr.modules.input")
require("hypr.modules.look")
require("hypr.modules.rules")
require("hypr.modules.binds")
require("hypr.modules.autostart")
