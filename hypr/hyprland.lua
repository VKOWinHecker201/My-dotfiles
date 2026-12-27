-- ~/.config/hypr/hyprland.lua
-- Windows 11 / WinUI 3 Hyprland (0.55+/0.57+ Lua) + Quickshell Configuration (v13)

hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})

hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")

-- Autostart Win11 Quickshell, wallpaper daemon & clipboard watchers
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpm reload -n")
    hl.exec_cmd("swww-daemon")
    hl.exec_cmd("quickshell -c win11")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("nm-applet --indicator")
end)

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 1,
        col = {
            active_border = "rgba(ffffff2e)",
            inactive_border = "rgba(ffffff12)",
        },
        layout = "dwindle",
        resize_on_border = true,
    },
    decoration = {
        rounding = 8,
        rounding_power = 2,
        active_opacity = 1.0,
        inactive_opacity = 0.96,
        shadow = {
            enabled = true,
            range = 24,
            render_power = 3,
            color = "rgba(00000055)",
            color_inactive = "rgba(00000033)",
        },
        blur = {
            enabled = true,
            size = 10,
            passes = 3,
            new_optimizations = true,
            xray = false,
            noise = 0.022,
            contrast = 0.92,
            brightness = 0.88,
            vibrancy = 0.22,
            vibrancy_darkness = 0.1,
            popups = true,
        },
    },
    animations = {
        enabled = true,
    },
})

-- Fluent Design easing curves & animations
hl.curve("winFluent", { type = "bezier", points = { { 0.10, 0.90 }, { 0.20, 1.00 } } })
hl.curve("winDecel",  { type = "bezier", points = { { 0.00, 0.00 }, { 0.00, 1.00 } } })
hl.curve("winSnap",   { type = "bezier", points = { { 0.16, 1.00 }, { 0.30, 1.00 } } })

hl.animation({ leaf = "windowsIn",   enabled = true, speed = 3.2, bezier = "winFluent", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 2.2, bezier = "winDecel",  style = "popin 92%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 3.5, bezier = "winSnap" })
hl.animation({ leaf = "fade",        enabled = true, speed = 2.5, bezier = "winFluent" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 3.5, bezier = "winSnap", style = "slide" })
hl.animation({ leaf = "layersIn",    enabled = true, speed = 2.8, bezier = "winFluent", style = "slide bottom" })
hl.animation({ leaf = "layersOut",   enabled = true, speed = 2.0, bezier = "winDecel",  style = "fade" })

-- Per-surface Acrylic/Mica blur & directional animations
hl.layer_rule({ match = { namespace = "win11-taskbar" },    blur = true, ignore_alpha = 0.15 })
hl.layer_rule({ match = { namespace = "win11-start" },      blur = true, ignore_alpha = 0.25, animation = "slide bottom" })
hl.layer_rule({ match = { namespace = "win11-action" },     blur = true, ignore_alpha = 0.25, animation = "slide bottom" })
hl.layer_rule({ match = { namespace = "win11-clipboard" },  blur = true, ignore_alpha = 0.25, animation = "slide bottom" })
hl.layer_rule({ match = { namespace = "win11-osd" },        blur = true, ignore_alpha = 0.25, animation = "slide bottom" })
hl.layer_rule({ match = { namespace = "win11-widgets" },    blur = true, ignore_alpha = 0.25, animation = "slide left" })
hl.layer_rule({ match = { namespace = "win11-notif" },      blur = true, ignore_alpha = 0.25, animation = "slide right" })
hl.layer_rule({ match = { namespace = "win11-toast" },      blur = true, ignore_alpha = 0.25, animation = "slide right" })
hl.layer_rule({ match = { namespace = "win11-snip" },       blur = true, ignore_alpha = 0.25, animation = "slide top" })
hl.layer_rule({ match = { namespace = "win11-magnifier" },  blur = true, ignore_alpha = 0.25, animation = "slide top" })
hl.layer_rule({ match = { namespace = "win11-run" },        blur = true, ignore_alpha = 0.25, animation = "popin 94%" })
hl.layer_rule({ match = { namespace = "win11-alttab" },     blur = true, ignore_alpha = 0.25, animation = "popin 94%" })
hl.layer_rule({ match = { namespace = "win11-snap" },       blur = true, ignore_alpha = 0.25, animation = "popin 94%" })
hl.layer_rule({ match = { namespace = "win11-polkit" },     blur = true, ignore_alpha = 0.25, animation = "popin 94%" })
hl.layer_rule({ match = { namespace = "win11-taskview" },   blur = true, ignore_alpha = 0.05, animation = "fade" })
hl.layer_rule({ match = { namespace = "win11-desktop-bg" }, no_anim = true })

-- Windows 11 Shell Keybinds
local mod = "SUPER"
local function qs(cmd)
    return hl.dsp.exec_cmd("quickshell -c win11 ipc call win11 " .. cmd)
end

hl.bind("Super_L",                qs("toggleStart"),       { release = true })
hl.bind(mod .. " + A",            qs("toggleAction"))
hl.bind(mod .. " + N",            qs("toggleNotif"))
hl.bind(mod .. " + W",            qs("toggleWidgets"))
hl.bind(mod .. " + V",            qs("toggleClipboard"))
hl.bind(mod .. " + period",       qs("toggleEmojiPicker"))
hl.bind(mod .. " + semicolon",    qs("toggleEmojiPicker"))
hl.bind(mod .. " + Tab",          qs("toggleTaskView"))
hl.bind(mod .. " + Z",            qs("toggleSnapLayouts"))
hl.bind(mod .. " + I",            qs("toggleSettings"))
hl.bind("CTRL + SHIFT + Escape",  qs("toggleTaskManager"))
hl.bind(mod .. " + SHIFT + S",    qs("toggleSnip"))
hl.bind(mod .. " + SHIFT + O",    qs("ocrExtract"))
hl.bind(mod .. " + SHIFT + K",    qs("toggleKeepAwake"))
hl.bind(mod .. " + SHIFT + F",    qs("toggleFocus"))
hl.bind(mod .. " + SHIFT + T",    qs("toggleTheme"))
hl.bind("ALT + Space",            qs("togglePalette"))
hl.bind(mod .. " + R",            qs("togglePalette"))
hl.bind(mod .. " + L",            qs("lock"))
hl.bind(mod .. " + equal",        qs("zoomIn"))
hl.bind(mod .. " + minus",        qs("zoomOut"))
hl.bind(mod .. " + 0",            qs("resetZoom"))

-- Print Screen -> Instant full desktop screenshot (save to ~/Pictures/Screenshots + copy to clipboard)
hl.bind("Print", hl.dsp.exec_cmd([[sh -c 'DIR="$HOME/Pictures/Screenshots"; mkdir -p "$DIR"; FILE="$DIR/Screenshot-$(date +%Y%m%d-%H%M%S).png"; grim "$FILE" && wl-copy --type image/png < "$FILE" && notify-send -i "$FILE" "Screenshot" "Saved & copied $(basename "$FILE")"']]))

-- Alt + Tab MRU Switcher Submap (always resets directly in Lua on release/Escape)
hl.bind("ALT + Tab", function()
    hl.dispatch(qs("altTabNext"))
    hl.dispatch(hl.dsp.submap("alttab"))
end)
hl.bind("ALT + SHIFT + Tab", function()
    hl.dispatch(qs("altTabPrev"))
    hl.dispatch(hl.dsp.submap("alttab"))
end)

hl.define_submap("alttab", function()
    hl.bind("ALT + Tab",         qs("altTabNext"))
    hl.bind("ALT + SHIFT + Tab", qs("altTabPrev"))
    hl.bind("ALT + right",       qs("altTabNext"))
    hl.bind("ALT + left",        qs("altTabPrev"))
    hl.bind("ALT + Escape", function()
        hl.dispatch(qs("cancelAltTab"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("Escape", function()
        hl.dispatch(qs("cancelAltTab"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("ALT + Alt_L", function()
        hl.dispatch(qs("commitAltTab"))
        hl.dispatch(hl.dsp.submap("reset"))
    end, { release = true })
    hl.bind("Alt_L", function()
        hl.dispatch(qs("commitAltTab"))
        hl.dispatch(hl.dsp.submap("reset"))
    end, { release = true })
end)

-- Media & Brightness Keys
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("sh -c 'wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 && wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+ && quickshell -c win11 ipc call win11 showVolume'"), { repeating = true, locked = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("sh -c 'wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && quickshell -c win11 ipc call win11 showVolume'"), { repeating = true, locked = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("sh -c 'wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && quickshell -c win11 ipc call win11 showVolume'"), { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("sh -c 'wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle && quickshell -c win11 ipc call win11 showMic'"), { locked = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("sh -c 'brightnessctl set 5%+ && quickshell -c win11 ipc call win11 showBrightness'"), { repeating = true, locked = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("sh -c 'brightnessctl set 5%- && quickshell -c win11 ipc call win11 showBrightness'"), { repeating = true, locked = true })

-- Standard Desktop & Workspace Controls
hl.bind(mod .. " + Return",       hl.dsp.exec_cmd("kitty"), { submap_universal = true })
hl.bind(mod .. " + E",            hl.dsp.exec_cmd("dolphin"))
hl.bind("ALT + F4",               hl.dsp.window.close())
hl.bind(mod .. " + D",            hl.dsp.workspace.toggle_special("desktop"))
hl.bind(mod .. " + F",            hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(mod .. " + SHIFT + V",    hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + left",         hl.dsp.focus({ direction = "left" }))
hl.bind(mod .. " + right",        hl.dsp.focus({ direction = "right" }))
hl.bind(mod .. " + up",           hl.dsp.focus({ direction = "up" }))
hl.bind(mod .. " + down",         hl.dsp.focus({ direction = "down" }))
hl.bind(mod .. " + CTRL + right", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + CTRL + left",  hl.dsp.focus({ workspace = "e-1" }))

for i = 1, 4 do
    hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Optional Hyprland Plugins (hyprbars, confined-floats, hypr-dynamic-cursors)
-- Uncomment after installing plugins (or run `./install.sh --install-plugins` to enable automatically):
-- dofile(os.getenv("HOME") .. "/.config/hypr/plugins.lua")
