#!/usr/bin/env bash
# Syncs GTK 3/4, Kvantum (Qt), Kitty (Windows Terminal clone), and swww wallpaper
set -euo pipefail

MODE="${1:-dark}"
WALLPAPER="${2:-}"

if [[ "$MODE" == "light" ]]; then
    COLOR_SCHEME="prefer-light"
    GTK_THEME="Fluent-Light"
    KVANTUM_THEME="FluentLight"
    KITTY_THEME="win11-light.conf"
    DARK_BOOL="0"
else
    COLOR_SCHEME="prefer-dark"
    GTK_THEME="Fluent-Dark"
    KVANTUM_THEME="FluentDark"
    KITTY_THEME="win11-dark.conf"
    DARK_BOOL="1"
fi

# 1. GTK 3/4 & XDG Desktop Portal
if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme "$COLOR_SCHEME" 2>/dev/null || true
    gsettings set org.gnome.desktop.interface gtk-theme "$GTK_THEME" 2>/dev/null || true
fi

for gtk_dir in "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"; do
    if [[ -f "$gtk_dir/settings.ini" ]]; then
        sed -i "s/^gtk-theme-name=.*/gtk-theme-name=$GTK_THEME/" "$gtk_dir/settings.ini" || true
        sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$DARK_BOOL/" "$gtk_dir/settings.ini" || true
    fi
done

# 2. Qt / Kvantum
if command -v kvantummanager >/dev/null 2>&1; then
    kvantummanager --set "$KVANTUM_THEME" >/dev/null 2>&1 || true
fi

# 3. Live Kitty (Windows Terminal) Theme Reload
KITTY_DIR="$HOME/.config/kitty"
if [[ -f "$KITTY_DIR/$KITTY_THEME" ]]; then
    ln -sf "$KITTY_DIR/$KITTY_THEME" "$KITTY_DIR/current-theme.conf"
    pkill -USR1 -x kitty 2>/dev/null || true
fi

# 4. Smooth swww Dark/Light Bloom Wallpaper Cross-Fade
if [[ -n "$WALLPAPER" && -f "$WALLPAPER" ]] && command -v swww >/dev/null 2>&1; then
    if ! swww query >/dev/null 2>&1; then
        nohup swww-daemon >/dev/null 2>&1 &
        sleep 0.4
    fi
    swww img "$WALLPAPER" \
        --transition-type grow \
        --transition-pos bottom-right \
        --transition-fps 60 \
        --transition-duration 0.7 >/dev/null 2>&1 &
fi
