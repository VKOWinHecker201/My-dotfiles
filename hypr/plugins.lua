-- ~/.config/hypr/plugins.lua
-- Optional Hyprland Plugins (Lua syntax): Win11 Titlebars (hyprbars),
-- Floating Guardrails (confined-floats), and Cursor Physics (hypr-dynamic-cursors).
-- Enable automatically via: ./install.sh --install-plugins

hl.config({
    plugin = {
        hyprbars = {
            bar_height = 30,
            bar_blur = true,
            bar_color = "rgba(202020cc)",
            col = { text = "rgb(ffffff)" },
            bar_text_size = 10,
            bar_text_font = "Segoe UI Variable",
            bar_text_weight = 500,
            bar_text_align = "left",
            bar_part_of_window = true,
            bar_precedence_over_border = true,
            bar_padding = 12,
            bar_button_padding = 6,
            icon_on_hover = false,
            on_double_click = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized" })']],
        },
        ["dynamic-cursors"] = {
            enabled = true,
            mode = "tilt",
            threshold = 2,
            tilt = {
                limit = 3000,
                ["function"] = "negative_quadratic",
                window = 100,
            },
            shake = {
                enabled = true,
                nearest = true,
                threshold = 6.0,
                base = 3.5,
                speed = 4.0,
                influence = 0.0,
                limit = 0.0,
                timeout = 1200,
                effects = false,
            },
            hyprcursor = {
                enabled = true,
                nearest = true,
            },
        },
    },
})

-- Skip hyprbars on CSD browsers and Quickshell custom-chrome windows
hl.window_rule({
    name = "win11-no-bar-csd",
    match = { class = "^(firefox|chromium|google-chrome|brave-browser|zen|org\\.gnome\\.Nautilus|org\\.quickshell\\.quickshell)$" },
    ["hyprbars:no_bar"] = true,
})

hl.window_rule({
    name = "win11-no-bar-qs-titles",
    match = { title = "^(Settings|Task Manager)$" },
    ["hyprbars:no_bar"] = true,
})

-- Keep floating windows inside the monitor's usable reserved area
hl.window_rule({
    name = "win11-confine-all-floats",
    match = { float = true },
    ["confined-floats:confine"] = 4,
})
