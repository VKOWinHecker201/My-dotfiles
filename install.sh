#!/usr/bin/env bash
set -euo pipefail

if [[ "$EUID" -eq 0 ]]; then
    error "Do not run ./install.sh with sudo (it would write configs to /root/.config)."
    error "Run as your normal user: ./install.sh (it calls sudo internally only when needed)."
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
HYPR_DEST="$CONFIG_DIR/hypr"
QS_DEST="$CONFIG_DIR/quickshell/win11"
BACKUP_DIR="$CONFIG_DIR/win11-dots-backup-$(date +%Y%m%d-%H%M%S)"

BOLD='\033[1m'
CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
RESET='\033[0m'

info()  { printf "${CYAN}[info]${RESET} %s\n" "$*"; }
ok()    { printf "${GREEN}[ ok ]${RESET} %s\n" "$*"; }
warn()  { printf "${YELLOW}[warn]${RESET} %s\n" "$*"; }
error() { printf "${RED}[err ]${RESET} %s\n" "$*" >&2; }

NON_INTERACTIVE=false
INSTALL_DEPS=false
SKIP_RELOAD=false
SKIP_APP_THEMES=false
INSTALL_PLUGINS=false
INSTALL_GREETD=false

usage() {
    cat <<EOF
Windows 11 Hyprland + Quickshell Dotfiles Installer (v14 Pure Hyprland Lua IPC Edition)

Usage: ./install.sh [options]
  --install-deps     Attempt to install missing Arch packages via pacman/yay
  --install-plugins  Install & enable hyprbars, confined-floats & dynamic-cursors via hyprpm
  --install-greetd   Deploy the Win11 Quickshell boot login screen to /etc/greetd (uses sudo)
  --no-app-themes    Skip installing Kitty, GTK 3/4, and Qt6 theme configs
  --no-reload        Install files without restarting Hyprland/Quickshell
  -y, --yes          Non-interactive mode (accept defaults)
  -h, --help         Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --install-deps)    INSTALL_DEPS=true; shift ;;
        --install-plugins) INSTALL_PLUGINS=true; shift ;;
        --install-greetd)  INSTALL_GREETD=true; shift ;;
        --no-app-themes) SKIP_APP_THEMES=true; shift ;;
        --no-reload)     SKIP_RELOAD=true; shift ;;
        -y|--yes)        NON_INTERACTIVE=true; shift ;;
        -h|--help)       usage; exit 0 ;;
        *)               error "Unknown option: $1"; usage; exit 1 ;;
    esac
done

printf "\n${BOLD}Windows 11 / WinUI 3 Dotfiles Installer (v14 Pure Hyprland Lua IPC Edition)${RESET}\n"
printf "Source: %s\n" "$SCRIPT_DIR"
printf "Target: %s\n\n" "$CONFIG_DIR"

if [[ ! -d "$SCRIPT_DIR/hypr" || ! -d "$SCRIPT_DIR/quickshell/win11" ]]; then
    error "Expected 'hypr/' and 'quickshell/win11/' alongside install.sh."
    exit 1
fi

REQUIRED_CMDS=(hyprland quickshell wl-paste cliphist wpctl brightnessctl nmcli grim slurp hyprsunset jq curl)
OPTIONAL_CMDS=(wf-recorder hyprpicker swww satty tesseract kvantummanager qt6ct)
MISSING_REQ=()
MISSING_OPT=()

for cmd in "${REQUIRED_CMDS[@]}"; do
    command -v "$cmd" >/dev/null 2>&1 || MISSING_REQ+=("$cmd")
done
for cmd in "${OPTIONAL_CMDS[@]}"; do
    command -v "$cmd" >/dev/null 2>&1 || MISSING_OPT+=("$cmd")
done

if [[ ${#MISSING_REQ[@]} -gt 0 || ${#MISSING_OPT[@]} -gt 0 ]]; then
    [[ ${#MISSING_REQ[@]} -gt 0 ]] && warn "Missing core commands: ${MISSING_REQ[*]}"
    [[ ${#MISSING_OPT[@]} -gt 0 ]] && info "Missing optional commands (recording/colorpicker/wallpaper/theming): ${MISSING_OPT[*]}"

    if [[ "$INSTALL_DEPS" == true ]] && command -v pacman >/dev/null 2>&1; then
        info "Installing Arch dependencies..."
        sudo pacman -S --needed --noconfirm \
            kitty qt6-declarative qt6-svg qt6-shadertools pipewire wireplumber brightnessctl networkmanager bluez-utils \
            wl-clipboard cliphist grim slurp hyprsunset jq curl \
            wf-recorder hyprpicker swww satty tesseract tesseract-data-eng kvantum qt6ct \
            ttf-nerd-fonts-symbols ttf-cascadia-code-nerd noto-fonts noto-fonts-emoji \
            papirus-icon-theme || warn "Some pacman packages could not be installed."
        if command -v yay >/dev/null 2>&1; then
            yay -S --needed --noconfirm hyprland quickshell-git fluent-gtk-theme fluent-icon-theme-git kvantum-theme-fluent-git || warn "AUR install partially skipped."
        elif command -v paru >/dev/null 2>&1; then
            paru -S --needed --noconfirm hyprland quickshell-git fluent-gtk-theme fluent-icon-theme-git kvantum-theme-fluent-git || warn "AUR install partially skipped."
        else
            warn "No AUR helper (yay/paru) found. Install 'quickshell-git' and Fluent themes manually."
        fi
    else
        info "On Arch Linux, install dependencies with:"
        printf "  yay -S hyprland quickshell-git fluent-gtk-theme fluent-icon-theme-git kvantum-theme-fluent-git\n"
        printf "  sudo pacman -S pipewire wireplumber brightnessctl networkmanager bluez-utils wl-clipboard cliphist grim slurp hyprsunset jq curl wf-recorder hyprpicker swww satty tesseract tesseract-data-eng kvantum qt6ct ttf-nerd-fonts-symbols ttf-cascadia-code-nerd noto-fonts noto-fonts-emoji papirus-icon-theme\n\n"
    fi
else
    ok "All core and optional CLI dependencies found."
fi

DID_BACKUP=false
backup_path() {
    local target="$1"
    local rel="$2"
    if [[ -e "$target" ]]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        cp -a "$target" "$BACKUP_DIR/$rel"
        DID_BACKUP=true
    fi
}

backup_path "$HYPR_DEST/hyprland.lua"  "hypr/hyprland.lua"
backup_path "$HYPR_DEST/plugins.lua"   "hypr/plugins.lua"
backup_path "$HYPR_DEST/hyprland.conf" "hypr/hyprland.conf"
backup_path "$HYPR_DEST/hypridle.conf" "hypr/hypridle.conf"
backup_path "$HYPR_DEST/plugins.conf"  "hypr/plugins.conf"
backup_path "$QS_DEST"                 "quickshell/win11"
if [[ "$SKIP_APP_THEMES" == false ]]; then
    backup_path "$CONFIG_DIR/kitty/kitty.conf"     "kitty/kitty.conf"
    backup_path "$CONFIG_DIR/gtk-3.0/settings.ini" "gtk-3.0/settings.ini"
    backup_path "$CONFIG_DIR/gtk-4.0/settings.ini" "gtk-4.0/settings.ini"
    backup_path "$CONFIG_DIR/qt6ct/qt6ct.conf"     "qt6ct/qt6ct.conf"
fi

if [[ "$DID_BACKUP" == true ]]; then
    ok "Backed up existing configuration to: $BACKUP_DIR"
fi

TMP_STATE_DIR="$(mktemp -d)"
PRESERVED=false
for state_file in pinned.json pinned-clips.json folders.json settings.json notes.txt wallpaper.jpg wallpaper-dark.jpg wallpaper-light.jpg; do
    if [[ -f "$QS_DEST/$state_file" ]]; then
        cp -a "$QS_DEST/$state_file" "$TMP_STATE_DIR/"
        PRESERVED=true
    fi
done

mkdir -p "$HYPR_DEST" "$QS_DEST/pam" "$QS_DEST/scripts" "$QS_DEST/components" "$QS_DEST/sounds"

cp -f "$SCRIPT_DIR/hypr/hyprland.lua"  "$HYPR_DEST/hyprland.lua"
cp -f "$SCRIPT_DIR/hypr/plugins.lua"   "$HYPR_DEST/plugins.lua"
cp -f "$SCRIPT_DIR/hypr/hyprland.conf" "$HYPR_DEST/hyprland.conf"
cp -f "$SCRIPT_DIR/hypr/hypridle.conf" "$HYPR_DEST/hypridle.conf"
cp -f "$SCRIPT_DIR/hypr/plugins.conf"  "$HYPR_DEST/plugins.conf"
cp -rf "$SCRIPT_DIR/quickshell/win11/." "$QS_DEST/"
chmod +x "$QS_DEST/scripts/sync-theme.sh" "$QS_DEST/scripts/play-sound.sh"

if [[ "$PRESERVED" == true ]]; then
    for state_file in pinned.json pinned-clips.json folders.json settings.json notes.txt wallpaper.jpg wallpaper-dark.jpg wallpaper-light.jpg; do
        [[ -f "$TMP_STATE_DIR/$state_file" ]] && cp -f "$TMP_STATE_DIR/$state_file" "$QS_DEST/"
    done
    ok "Preserved existing user state (pins, settings, notes, wallpapers)."
fi
rm -rf "$TMP_STATE_DIR"

ok "Installed Hyprland configs to $HYPR_DEST"
ok "Installed Quickshell Win11 shell to $QS_DEST"

if [[ "$SKIP_APP_THEMES" == false ]]; then
    mkdir -p "$CONFIG_DIR/kitty" "$CONFIG_DIR/gtk-3.0" "$CONFIG_DIR/gtk-4.0" "$CONFIG_DIR/qt6ct"
    cp -f "$SCRIPT_DIR/kitty/kitty.conf"       "$CONFIG_DIR/kitty/kitty.conf"
    cp -f "$SCRIPT_DIR/kitty/win11-dark.conf"  "$CONFIG_DIR/kitty/win11-dark.conf"
    cp -f "$SCRIPT_DIR/kitty/win11-light.conf" "$CONFIG_DIR/kitty/win11-light.conf"
    ln -sf "$CONFIG_DIR/kitty/win11-dark.conf" "$CONFIG_DIR/kitty/current-theme.conf"

    cp -f "$SCRIPT_DIR/gtk-3.0/settings.ini"   "$CONFIG_DIR/gtk-3.0/settings.ini"
    cp -f "$SCRIPT_DIR/gtk-4.0/settings.ini"   "$CONFIG_DIR/gtk-4.0/settings.ini"
    cp -f "$SCRIPT_DIR/qt6ct/qt6ct.conf"       "$CONFIG_DIR/qt6ct/qt6ct.conf"
    ok "Installed Windows Terminal (Kitty), GTK 3/4, and Qt6/Kvantum configs"
fi


if [[ "$INSTALL_PLUGINS" == true ]]; then
    if command -v hyprpm >/dev/null 2>&1; then
        info "Installing Hyprland plugins via hyprpm (hyprbars, confined-floats, dynamic-cursors)..."
        hyprpm update || warn "hyprpm update returned a warning."
        hyprpm add https://github.com/hyprwm/hyprland-plugins || true
        hyprpm enable hyprbars || warn "Could not enable hyprbars."
        hyprpm add https://github.com/mennemann/hyprland-confined-floats || true
        hyprpm enable confined-floats || warn "Could not enable confined-floats."
        hyprpm add https://github.com/VirtCode/hypr-dynamic-cursors || true
        hyprpm enable dynamic-cursors || warn "Could not enable dynamic-cursors."
        sed -i 's|^-- dofile(os.getenv("HOME") .. "/.config/hypr/plugins.lua")|dofile(os.getenv("HOME") .. "/.config/hypr/plugins.lua")|' "$HYPR_DEST/hyprland.lua"
        sed -i 's|^# source = ~/.config/hypr/plugins.conf|source = ~/.config/hypr/plugins.conf|' "$HYPR_DEST/hyprland.conf"
        hyprpm reload -n || true
        ok "Enabled Hyprland plugins and activated ~/.config/hypr/plugins.conf"
    else
        warn "hyprpm not found; skipping plugin installation."
    fi
fi

if [[ "$INSTALL_GREETD" == true ]]; then
    if [[ ! -d "$SCRIPT_DIR/greetd" ]]; then
        warn "greetd/ directory missing from archive; skipping."
    else
        if ! command -v greetd >/dev/null 2>&1; then
            if [[ "$INSTALL_DEPS" == true ]] && command -v pacman >/dev/null 2>&1; then
                info "Installing greetd..."
                sudo pacman -S --needed --noconfirm greetd || warn "Could not install greetd."
            else
                warn "'greetd' is not installed yet. Install it first with: sudo pacman -S greetd"
            fi
        fi

        info "Deploying Win11 Quickshell greeter to /etc/greetd/win11 (requires sudo)..."
        sudo mkdir -p /etc/greetd/win11
        sudo cp -f "$SCRIPT_DIR/greetd/shell.qml" /etc/greetd/win11/shell.qml
        sudo cp -f "$SCRIPT_DIR/greetd/hyprland-greeter.lua"  /etc/greetd/win11/hyprland-greeter.lua
        sudo cp -f "$SCRIPT_DIR/greetd/hyprland-greeter.conf" /etc/greetd/win11/hyprland-greeter.conf

        for wp in "$QS_DEST/wallpaper-dark.jpg" "$QS_DEST/wallpaper.jpg"; do
            if [[ -f "$wp" ]]; then
                sudo cp -f "$wp" /etc/greetd/win11/wallpaper.jpg
                break
            fi
        done
        if [[ -f "$HOME/.face" ]]; then
            sudo cp -f "$HOME/.face" /etc/greetd/win11/avatar.png
        fi
        sudo chmod -R a+rX /etc/greetd/win11

        if [[ -f /etc/greetd/config.toml ]]; then
            sudo cp -a /etc/greetd/config.toml "/etc/greetd/config.toml.bak-$(date +%Y%m%d-%H%M%S)"
        fi
        sudo cp -f "$SCRIPT_DIR/greetd/config.toml" /etc/greetd/config.toml
        ok "Deployed Win11 greetd boot greeter to /etc/greetd/win11"
        info "To activate greetd on next boot, disable any existing display manager (e.g. sddm/gdm) and run:"
        printf "  sudo systemctl enable greetd.service\n"
    fi
fi

if command -v brightnessctl >/dev/null 2>&1 && ! id -nG "$USER" | grep -qw "video"; then
    warn "User '$USER' is not in the 'video' group. If brightness sliders fail, run: sudo usermod -aG video $USER"
fi

if [[ "$SKIP_RELOAD" == false && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    DO_RELOAD=true
    if [[ "$NON_INTERACTIVE" == false ]]; then
        printf "\n"
        read -r -p "Active Hyprland session detected. Reload Hyprland and launch Quickshell now? [Y/n] " ans
        if [[ "$ans" =~ ^[Nn]$ ]]; then
            DO_RELOAD=false
        fi
    fi

    if [[ "$DO_RELOAD" == true ]]; then
        for daemon in dunst mako swaync polkit-kde-authentication-agent-1 polkit-gnome-authentication-agent-1; do
            if pgrep -x "$daemon" >/dev/null 2>&1; then
                info "Stopping conflicting daemon: $daemon"
                pkill -x "$daemon" || true
            fi
        done

        if command -v swww-daemon >/dev/null 2>&1 && ! pgrep -x swww-daemon >/dev/null 2>&1; then
            nohup swww-daemon >/dev/null 2>&1 &
        fi

        if command -v wl-paste >/dev/null 2>&1 && command -v cliphist >/dev/null 2>&1; then
            if ! pgrep -f "wl-paste --type text --watch cliphist store" >/dev/null 2>&1; then
                nohup wl-paste --type text --watch cliphist store >/dev/null 2>&1 &
            fi
            if ! pgrep -f "wl-paste --type image --watch cliphist store" >/dev/null 2>&1; then
                nohup wl-paste --type image --watch cliphist store >/dev/null 2>&1 &
            fi
        fi

        info "Reloading Hyprland..."
        hyprctl reload >/dev/null 2>&1 || warn "hyprctl reload returned a warning (check Hyprland version for layerrule syntax)."

        if command -v quickshell >/dev/null 2>&1; then
            info "Restarting Quickshell (win11)..."
            pkill -x quickshell >/dev/null 2>&1 || true
            sleep 0.3
            nohup quickshell -c win11 >/tmp/quickshell-win11.log 2>&1 &
            ok "Quickshell started (logs: /tmp/quickshell-win11.log)"
        else
            warn "quickshell binary not found; skipped launch."
        fi
    fi
else
    info "Not inside an active Hyprland session (or --no-reload passed). Log into Hyprland or run: quickshell -c win11"
fi

printf "\n${GREEN}${BOLD}Done!${RESET} Useful tips:\n"
printf "  • Dual Wallpapers:  place images at %s/wallpaper-dark.jpg and wallpaper-light.jpg (or set via Win+I)\n" "$QS_DEST"
printf "  • Profile Avatar:   place a square image at %s/.face\n" "$HOME"
printf "  • Test WinUI 3 UAC: pkexec true\n"
printf "  • Key Shortcuts:    Super (Start), Print (Screenshot), Super+A (Action), Super+N (Notif), Super+W (Widgets), Super+V (Clipboard), Super+. (Emoji)\n"
printf "                      Super+Tab (Task View), Alt+Tab (Switcher), Super+Z (Snap), Super+Shift+S (Snipping), Alt+Space (Run), Super+I (Settings), Super+L (Lock)\n\n"
