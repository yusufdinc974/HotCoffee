-- One rule for every monitor: native mode, automatic placement. The scale comes
-- from settings (look.scale): Hyprland's own "auto" blows a 1080p laptop up to
-- 1.5, so the default is worked out from the resolution instead.
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = RICE.look.scale or 1 })
