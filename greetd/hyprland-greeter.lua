-- /etc/greetd/win11/hyprland-greeter.lua
-- Minimal Hyprland Lua session dedicated solely to the Win11 Quickshell boot greeter

hl.monitor({
    output = "",
    mode = "preferred",
    position = "auto",
    scale = 1,
})

hl.env("XCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")

hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        background_color = "0x0b162c",
    },
    animations = {
        enabled = false,
    },
})

hl.on("hyprland.start", function()
    hl.exec_cmd([[sh -c 'quickshell -p /etc/greetd/win11/shell.qml ; hyprctl dispatch "hl.dsp.exit()"']])
end)

hl.bind("CTRL + ALT + BackSpace", hl.dsp.exit())
