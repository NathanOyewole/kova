-- KOVA_TEMPLATE_VERSION: 2
-- KOVA // Engineered Hyprland Configuration
-- Hyprland 0.57.2+ Lua config format.

-- Keep VMs and eco mode responsive by disabling blur and animations. The
-- launcher also exports these flags before Hyprland starts.
local function env_truthy(name)
    local value = string.lower(os.getenv(name) or "")
    return value == "1" or value == "true" or value == "yes" or value == "on"
end

local function file_contains_any(path, needles)
    local handle = io.open(path, "r")
    if not handle then
        return false
    end
    local content = string.lower(handle:read("*a") or "")
    handle:close()
    for _, needle in ipairs(needles) do
        if string.find(content, needle, 1, true) then
            return true
        end
    end
    return false
end

local function vm_environment()
    local markers = {
        "virtualbox",
        "innotek",
        "vmware",
        "qemu",
        "kvm",
        "bochs",
        "xen",
        "parallels",
        "hyper-v",
        "virtual",
    }
    for _, path in ipairs({
        "/sys/class/dmi/id/product_name",
        "/sys/class/dmi/id/sys_vendor",
        "/sys/class/dmi/id/board_vendor",
        "/sys/class/dmi/id/vendor",
    }) do
        if file_contains_any(path, markers) then
            return true
        end
    end
    return false
end

local profile = string.lower(os.getenv("KOVA_PROFILE") or "")
local eco_mode = profile == "eco"
    or env_truthy("KOVA_ECO_MODE")
    or env_truthy("KOVA_SCAN_VM")
    or vm_environment()

-- Default monitor setup (preferred mode, auto placement).
-- VMs with llvmpipe: pin scale=1 to avoid 2x blowout.
local function is_vm()
    return eco_mode or vm_environment()
end

hl.monitor({
    output = "Virtual-1",
    mode = "1280x800@60",
    position = "0x0",
    scale = is_vm() and 1 or "auto",
    disabled = false,
})

-- Core Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE")
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")
    hl.exec_cmd("wl-paste --watch cliphist store")
    -- qs is started via kova-session / systemd user service; avoid double-spawn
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
            enabled = not eco_mode,
            size = 8,
            passes = 3,
            new_optimizations = true,
        },

        shadow = {
            enabled = false,
        },
    },

    animations = {
        enabled = not eco_mode,
    },

    misc = {
        disable_hyprland_logo = true,
        force_default_wallpaper = 0,
        disable_xdg_env_checks = true,
    },
})

-- Snappy 120-180ms Transitions (disabled in eco/software-rendered sessions)
hl.curve("kovaEase", { type = "bezier", points = { {0.2, 0.0}, {0.0, 1.0} } })
hl.animation({ leaf = "windows", enabled = not eco_mode, speed = 2, bezier = "kovaEase", style = "slide" })
hl.animation({ leaf = "fade", enabled = not eco_mode, speed = 2, bezier = "kovaEase" })
hl.animation({ leaf = "workspaces", enabled = not eco_mode, speed = 2, bezier = "kovaEase", style = "slide" })

-- Core Keybinds
-- Use hl.dsp.* dispatchers for native actions (window.close/fullscreen/exit,
-- exec_cmd, focus, workspace). Shelling out to hyprctl is reserved for
-- actions without a Lua helper and must forward HYPRLAND_INSTANCE_SIGNATURE.
hl.bind("SUPER + Return", hl.dsp.exec_cmd("kitty -c /usr/share/kova/compositor/kitty.conf"))
hl.bind("SUPER + Space", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova toggleDrawer"))
hl.bind("SUPER + D", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova toggleLauncher"))
hl.bind("SUPER + Q", hl.dsp.window.close())
hl.bind("SUPER + M", hl.dsp.exit())
hl.bind("SUPER + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind("SUPER + Escape", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova lock"))
hl.bind("SUPER + comma", hl.dsp.exec_cmd("qs -p /usr/share/kova/shell ipc call kova toggleSettings"))
hl.bind("SUPER + SHIFT + V", hl.dsp.exec_cmd("sh -c 'cliphist list | fuzzel --dmenu | cliphist decode | wl-copy'"))
hl.bind("Print", hl.dsp.exec_cmd("kova-screenshot"))

-- Resize active window
-- Dispatchers in this Lua config use hl.dsp.* helpers. When shelling out to
-- hyprctl we explicitly forward HYPRLAND_INSTANCE_SIGNATURE so the call always
-- targets the active instance.
hl.bind("SUPER + R", hl.dsp.exec_cmd("sh -c 'HYPRLAND_INSTANCE_SIGNATURE=\"$HYPRLAND_INSTANCE_SIGNATURE\" hyprctl dispatch resizeactive +5 0'"))

-- Hardware keys
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"))
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"))

-- Media keys (playerctl)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"))
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"))
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"))
hl.bind("XF86AudioStop", hl.dsp.exec_cmd("playerctl stop"))

-- Hyprland Minimal Tiling Navigation
-- focus/swap window
hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind("SUPER + SHIFT + J", hl.dsp.window.move({ direction = "down" }))
hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "up" }))
hl.bind("SUPER + SHIFT + L", hl.dsp.window.move({ direction = "right" }))

-- toggle split (hl.dsp.* dispatcher convention; hyprctl call forwards signature)
hl.bind("SUPER + T", hl.dsp.exec_cmd("sh -c 'HYPRLAND_INSTANCE_SIGNATURE=\"$HYPRLAND_INSTANCE_SIGNATURE\" hyprctl dispatch togglesplit'"))

-- Workspace Navigation
for i = 1, 5 do
    hl.bind("SUPER + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

-- TermWall Integration
-- ALT+W opens the TermWall browser; ALT+SHIFT+W cycles local wallpapers
-- (kova-wallpaper next delegates to the local library; kova-wall random is
-- equivalent).
hl.bind("ALT + W", hl.dsp.exec_cmd("kitty --class kova-termwall -c /usr/share/kova/compositor/kitty.conf -e kova-wallpaper browse"))
hl.bind("ALT + SHIFT + W", hl.dsp.exec_cmd("kova-wallpaper next"))

-- TermWall Window Rule: floating centered terminal
hl.window_rule({
    match = { class = "kova-termwall" },
    float = true,
    center = true,
    size = { 900, 600 },
})
