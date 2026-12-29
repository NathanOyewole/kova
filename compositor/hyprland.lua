-- KOVA // Engineered Hyprland Configuration
-- Hyprland 0.57.2+ Lua config format.

-- Default monitor setup (preferred mode, auto placement).
hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = "auto",
})

-- Core Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
    hl.exec_cmd("/usr/lib/hyprpolkitagent/hyprpolkitagent")
    hl.exec_cmd("wl-paste --watch cliphist store")
    hl.exec_cmd("qs -p /usr/share/kova/shell")
end)

-- Input, Engineered Minimalism Geometry, Tokens, and Decorations
hl.config({
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        sensitivity = 0,
    },

    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 1,
        col = {
            active_border = "#A3E635",
            inactive_border = "#27272A",
        },
        layout = "dwindle",
    },

    decoration = {
        rounding = 12,
        active_opacity = 1.0,
        inactive_opacity = 0.96,

        blur = {
            enabled = true,
            size = 8,
            passes = 3,
            new_optimizations = true,
        },

        shadow = {
            enabled = false,
        },
    },

    animations = {
        enabled = true,
    },

    misc = {
        disable_hyprland_logo = true,
        force_default_wallpaper = 0,
        disable_xdg_env_checks = true,
    },
})

-- Snappy 120-180ms Transitions
hl.curve("kovaEase", { type = "bezier", points = { {0.2, 0.0}, {0.0, 1.0} } })
hl.animation({ leaf = "windows", enabled = true, speed = 2, bezier = "kovaEase", style = "slide" })
hl.animation({ leaf = "fade", enabled = true, speed = 2, bezier = "kovaEase" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2, bezier = "kovaEase", style = "slide" })

-- Core Keybinds
hl.bind("SUPER + Return", hl.dsp.exec_cmd("kitty -c /usr/share/kova/compositor/kitty.conf"))
hl.bind("SUPER + Space", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova toggleDrawer"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova toggleLauncher"))
hl.bind("SUPER + Q", hl.dsp.window.close())
hl.bind("SUPER + M", hl.dsp.exit())
hl.bind("SUPER + V", hl.dsp.window.float({ action = "toggle" }))
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind("SUPER + L", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova lock"))
hl.bind("SUPER + comma", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova toggleSettings"))
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd("sh -c 'cliphist list | fuzzel --dmenu | cliphist decode | wl-copy'"))
hl.bind("Print", hl.dsp.exec_cmd("kova-screenshot"))

-- Hardware keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"))
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"))

-- Workspace Navigation
for i = 1, 5 do
    hl.bind("SUPER + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end
