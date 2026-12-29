-- Optional rules for Hyprland's Lua config. Fusion builds its interface from many small floating
-- windows: no effects on those, and moving the mouse across them must not take focus (it closes menus).
hl.window_rule({
    name  = "fusion-panels",
    match = { class = "^fusion360\\.exe$", float = true },
    no_anim = true, no_blur = true, no_shadow = true, border_size = 0, rounding = 0,
    opacity = "1.0 override 1.0 override",
})
hl.window_rule({ name = "fusion-focus", match = { class = "^fusion360\\.exe$" }, no_follow_mouse = true })
