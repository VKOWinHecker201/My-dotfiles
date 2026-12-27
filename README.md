# Win11 Hyprland + Quickshell

A high-fidelity Windows 11 desktop environment replica for Wayland, built on **Hyprland (Native Lua 0.55+ / 0.57+)** and **Quickshell (Qt 6 / QML)**.

This project recreates the WinUI 3 / Fluent Design 2 visual language—including Dark Acrylic and Light Mica surfaces, directional Fluent animations, dynamic wallpaper accent extraction, native D-Bus hardware integration, and a unified `greetd` boot login screen—while maintaining the speed and tiling workflow of Hyprland.

---

## Table of Contents

1. [Visual Architecture and Design](#visual-architecture-and-design)
2. [Core Features](#core-features)
3. [Keybindings](#keybindings)
4. [Supported Distributions](#supported-distributions)
5. [Folder Hierarchy](#folder-hierarchy)
6. [Installation](#installation)
7. [Troubleshooting and Error Recovery](#troubleshooting-and-error-recovery)
8. [Sources and Acknowledgments](#sources-and-acknowledgments)

---

## Visual Architecture and Design

The appearance of this shell is engineered from the ground up to mirror Microsoft's **WinUI 3 / Fluent Design 2** specification rather than relying on static CSS themes or generic bar widgets.

### 1. Dual Material System: Dark Acrylic and Light Mica
* **Compositor-Backed Glass (`AcrylicSurface.qml`):** Every shell surface (Taskbar, Start Menu, Action Centre, Notification Centre, Clipboard History, Widgets Board, and Settings) is rendered through a shared `AcrylicSurface` component. It combines semi-transparent tinted fills, 1px hairline glass stroke borders, and elevation shadows with Hyprland's native dual-kawase blur (`size = 10`, `passes = 3`, `noise = 0.022`, `vibrancy = 0.22`).
* **Per-Surface Layer Rules (`hypr/hyprland.lua`):** Each Quickshell `PanelWindow` exposes a dedicated `WlrLayershell.namespace` (such as `win11-taskbar`, `win11-start`, `win11-action`, `win11-notif`). Hyprland applies targeted `hl.layer_rule` policies for `blur`, `ignore_alpha`, and directional entrance animations (`slide bottom`, `slide right`, `slide left`, `popin 94%`).
* **Live Theme Switching (`Win + Shift + T`):** Toggling between **Dark Acrylic** and **Light Mica** updates `Theme.qml`, synchronizes Hyprland compositor blur, shadows, and border strokes live via `hyprctl eval` (`hl.config(...)`), switches `swww` wallpapers (`wallpaper-dark.jpg` / `wallpaper-light.jpg`), and runs `scripts/sync-theme.sh` to update GTK, Qt 6, and Kitty.

### 2. Custom Pure-QML WinUI 3 Component Toolkit
To ensure consistent interaction states (hover, pressed, focused, disabled) across all shell windows, the project implements a dedicated component library in `quickshell/win11/components/`:
* `FluentButton.qml`, `FluentToggleSwitch.qml`, `FluentTextBox.qml`, `FluentComboBox.qml`, `FluentProgressRing.qml`, and `FluentToolTip.qml`.
* All interactive flyouts use `exclusionMode: ExclusionMode.Ignore` so they float over tiled windows without squeezing layouts, paired with `HyprlandFocusGrab` for instant click-outside dismissal.

### 3. Automatic Wallpaper Accent Extraction
* **`WallpaperAccent.qml`:** Uses Quickshell's native `ColorQuantizer` (`depth: 3`, `rescaleSize: 64`) directly on the active wallpaper with zero external dependencies (`matugen` or ImageMagick are not required).
* **Luminance Adaptation:** Extracted tones are scored for saturation and mid-tone balance, then automatically adjusted in lightness depending on the active material (`0.60–0.75` for Dark Acrylic legibility; `0.32–0.45` for Light Mica contrast).

### 4. Fluent Motion and Window Chrome
* **Easing Curves:** Three custom cubic-bezier curves (`winFluent`, `winDecel`, `winSnap`) drive window open/close, workspace transitions, and layer flyouts.
* **Cross-Toolkit Consistency:** GTK 3/4 applications use `Fluent-gtk-theme`, Qt 6 applications use `qt6ct` with `Kvantum` (`kvantum-theme-fluent-git`), and Kitty uses matching `win11-dark.conf` / `win11-light.conf` palettes.
* **Optional Hyprland Plugins (`hypr/plugins.lua`):**
  * `hyprbars`: 30px blurred Windows 11 titlebars with right-aligned Minimize, Maximize, and Close buttons (automatically disabled for CSD browsers and Quickshell's own custom-chrome windows).
  * `confined-floats`: Keeps floating windows within the usable monitor area above the taskbar.
  * `hypr-dynamic-cursors`: Adds subtle cursor tilt physics and Shake-to-Find magnification.

### 5. Unified Boot-to-Desktop Experience
* **`greetd/shell.qml`:** Reuses the two-stage **Clock Curtain -> Blurred Wallpaper -> WinUI 3 Sign-In Prompt** design from `LockScreen.qml` over Quickshell's native `Quickshell.Services.Greetd` API, providing multi-monitor support, automatic Wayland session discovery, and user avatar loading.

---

## Core Features

* **Desktop Shell:** Centered multi-monitor Taskbar with window previews (`TaskbarPreview.qml`), context menus, system tray overflow (`TrayOverflow.qml`), Start Menu with 2x2 App Folders (`folders.json`), and Desktop Icons (`~/Desktop`).
* **System Flyouts:** Action Centre with native D-Bus **BlueZ Bluetooth** (battery badges, pairing, trust/forget), native **UPower Battery & Power Profiles**, **Keep Awake (`IdleInhibitor`)**, Wi-Fi/Night Light toggles, and MPRIS Media Card.
* **Productivity:** Notification Centre with actionable toasts and **Calendar Focus Sessions** (Pomodoro timer synced with Do Not Disturb), **Clipboard History** (`cliphist` + Emoji Picker), **Command Palette** (`Alt + Space`), **Snap Layouts** (`Win + Z`), **Task View** (`Win + Tab`), and **Alt + Tab** MRU switcher.
* **Native Utilities:** **Win11 Task Manager** (`Ctrl + Shift + Esc`) with live CPU/Memory/Network sparklines, **Settings App** (`Win + I`), **Snipping Tool** (`Win + Shift + S`) with `wf-recorder` screen recording and **Tesseract OCR** (`Win + Shift + O`), **Screen Magnifier** (`Win + =`), **Polkit UAC Dialog**, and a bundled **Windows 11 Sound Scheme** (`sounds/*.wav`).

---

## Keybindings

| Shortcut | Action |
| :--- | :--- |
| `Super` (tap) | Toggle Start Menu |
| `Super + A` | Toggle Action Centre (Quick Settings) |
| `Super + N` | Toggle Notification Centre and Calendar Focus |
| `Super + W` | Toggle Widgets Board |
| `Super + V` | Toggle Clipboard History |
| `Super + .` / `Super + ;` | Toggle Emoji Picker |
| `Super + Tab` | Toggle Task View (Virtual Desktops) |
| `Super + Z` | Toggle Snap Layouts (`T` to re-tile) |
| `Super + I` | Open Win11 Settings |
| `Ctrl + Shift + Esc` | Open Win11 Task Manager |
| `Alt + Space` / `Super + R` | Open Command Palette |
| `Super + Shift + S` | Open Snipping Tool / Screen Recorder |
| `Super + Shift + O` | PowerToys Text Extractor (Screen OCR) |
| `Print Screen` | Full-desktop screenshot (save + copy to clipboard) |
| `Super + Shift + F` | Toggle Calendar Focus Session |
| `Super + Shift + K` | Toggle Keep Awake (Idle Inhibitor) |
| `Super + Shift + T` | Toggle Dark Acrylic / Light Mica |
| `Super + L` | Lock Screen |
| `Super + =` / `-` / `0` | Screen Magnifier Zoom In / Out / Reset |
| `Super + Enter` | Open Kitty Terminal (universal across submaps) |
| `Super + E` | Open Dolphin File Manager |
| `Alt + Tab` | MRU Window Switcher |
| `Alt + F4` | Close Active Window |

---

## Supported Distributions

### Officially Supported (Automated via `install.sh`)
* **Arch Linux** (and Arch-based distributions including **CachyOS**, **EndeavourOS**, and **Manjaro**)
  * Requires **Hyprland 0.55+ / 0.57+** (Native Lua configuration).
  * Requires upstream **`quickshell-git`** built against your system's current Qt 6 version.
  * Automated dependency installation (`./install.sh --install-deps`) uses `pacman` and an AUR helper (`yay` or `paru`).

### Community / Manual Installation
* **NixOS, Fedora, openSUSE Tumbleweed, Gentoo:** The QML shell and `hyprland.lua` configuration are distribution-agnostic as long as **Hyprland 0.55+**, **Quickshell (Qt 6)**, and the runtime CLI dependencies (`pipewire`, `wireplumber`, `brightnessctl`, `networkmanager`, `bluez`, `wl-clipboard`, `cliphist`, `grim`, `slurp`, `swww`, `wf-recorder`, `tesseract`, `jq`, `qt6ct`, `kvantum`) are installed via your distribution's package manager. Do not pass `--install-deps` on non-Arch systems; run `./install.sh` directly after installing dependencies manually.

---

## Folder Hierarchy

```text
win11-hyprland-quickshell-dots/
├── README.md
├── install.sh                          # Main installer (--install-deps, --install-plugins, --install-greetd)
├── greetd/
│   ├── config.toml                     # /etc/greetd/config.toml template
│   ├── hyprland-greeter.lua            # Minimal Hyprland Lua session for greetd
│   ├── hyprland-greeter.conf           # Legacy .conf fallback for greetd
│   └── shell.qml                       # Self-contained Win11 boot login screen
├── gtk-3.0/
│   └── settings.ini                    # Fluent GTK 3 theme and icon configuration
├── gtk-4.0/
│   └── settings.ini                    # Fluent GTK 4 theme and icon configuration
├── hypr/
│   ├── hyprland.lua                    # Primary Hyprland 0.55+/0.57+ Lua configuration
│   ├── plugins.lua                     # Optional hyprbars, confined-floats, dynamic-cursors (Lua)
│   ├── hypridle.conf                   # Idle lock and DPMS configuration (Lua dispatchers)
│   ├── hyprland.conf                   # Legacy .conf fallback
│   └── plugins.conf                    # Legacy plugins .conf fallback
├── kitty/
│   ├── kitty.conf                      # Base terminal config
│   ├── win11-dark.conf                 # Dark Acrylic terminal palette
│   └── win11-light.conf                # Light Mica terminal palette
├── qt6ct/
│   └── qt6ct.conf                      # Qt 6 Kvantum integration
└── quickshell/
    └── win11/
        ├── shell.qml                   # Shell entrypoint and IPC handler
        ├── qmldir                      # Explicit registration of all 31 QML types & singletons
        ├── ShellState.qml              # Global state, persistence, and hyprctl eval Lua bridge
        ├── Theme.qml                   # Design tokens, Dark/Light materials, accent colors
        ├── AcrylicSurface.qml          # Reusable WinUI 3 glass container
        ├── WallpaperAccent.qml         # Native ColorQuantizer accent extractor
        ├── FocusManager.qml            # Background Pomodoro timer + DND sync
        ├── SoundEngine.qml             # PipeWire event sound controller
        ├── SystemSync.qml              # NetworkManager & hyprsunset state bridge
        ├── Taskbar.qml                 # Multi-monitor taskbar + IdleInhibitor
        ├── TaskbarPreview.qml          # Hover window preview cards
        ├── TaskbarContextMenu.qml      # Taskbar right-click menu
        ├── TrayOverflow.qml            # System tray overflow flyout
        ├── StartMenu.qml               # Start Menu, search, and 2x2 App Folders
        ├── ActionCentre.qml            # Quick Settings panel
        ├── ActionSubPages.qml          # Native BlueZ Bluetooth, Wi-Fi, Audio, UPower Battery
        ├── NotificationCentre.qml      # Notification history, toasts, Calendar Focus bar
        ├── MediaCard.qml               # MPRIS media player widget
        ├── WidgetsBoard.qml            # Slide-in Widgets panel
        ├── ClipboardHistory.qml        # cliphist manager and Emoji Picker
        ├── CommandPalette.qml          # Alt + Space launcher
        ├── AltTabSwitcher.qml          # MRU window switcher
        ├── TaskView.qml                # Virtual desktop overview
        ├── SnapLayouts.qml             # Win + Z window snapping overlay
        ├── SnippingTool.qml            # Screenshot, wf-recorder, and Tesseract OCR bar
        ├── Magnifier.qml               # Native Hyprland cursor zoom toolbar
        ├── DesktopMenu.qml             # ~/Desktop icon grid and desktop context menu
        ├── SettingsWindow.qml          # WinUI 3 Settings application
        ├── TaskManager.qml             # Processes and Performance sparklines
        ├── OsdPopup.qml                # Volume, mic, and brightness OSD
        ├── PolkitDialog.qml            # Native WinUI 3 UAC authentication dialog
        ├── LockScreen.qml              # Two-stage Lock Screen
        ├── LockContext.qml             # PAM authentication context
        ├── folders.json                # Start Menu folder definitions
        ├── pinned.json                 # Pinned taskbar/start applications
        ├── components/                 # Pure-QML WinUI 3 control library
        │   ├── qmldir
        │   ├── FluentButton.qml
        │   ├── FluentComboBox.qml
        │   ├── FluentProgressRing.qml
        │   ├── FluentTextBox.qml
        │   ├── FluentToggleSwitch.qml
        │   └── FluentToolTip.qml
        ├── pam/
        │   └── password.conf           # PAM service configuration
        ├── scripts/
        │   ├── play-sound.sh           # PipeWire / PulseAudio sound player
        │   └── sync-theme.sh           # GTK, Qt 6, and Kitty theme synchronizer
        └── sounds/                     # Bundled 48 kHz Fluent .wav chimes
            ├── critical.wav
            ├── focus-done.wav
            ├── lock.wav
            ├── notification.wav
            ├── power-connect.wav
            ├── power-disconnect.wav
            ├── unlock.wav
            └── volume.wav
```

---

## Installation

### 1. Automated Installation (Arch Linux / CachyOS / EndeavourOS)

> **Important:** Do **not** run `./install.sh` with `sudo`. Running as root writes configs to `/root/.config/` instead of your user home directory. The installer will prompt for `sudo` internally only when required for package installation or `greetd`.

```bash
# Clone or extract the repository
cd win11-hyprland-quickshell-dots
chmod +x install.sh

# Install dependencies and deploy all dotfiles
./install.sh --install-deps
```

#### Optional Installer Flags
* `--install-plugins`: Installs and enables `hyprbars`, `confined-floats`, and `hypr-dynamic-cursors` via `hyprpm` and activates `~/.config/hypr/plugins.lua`.
* `--install-greetd`: Backs up `/etc/greetd/config.toml` and deploys the Win11 boot login screen to `/etc/greetd/win11/`.
* `--no-reload`: Skips reloading Hyprland and launching Quickshell (useful when running from a TTY before starting a graphical session).

### 2. Manual Dependency Installation (Arch Linux)

If you prefer to install packages before running `./install.sh`:

```bash
sudo pacman -S --needed \
  kitty pipewire wireplumber brightnessctl networkmanager bluez-utils \
  wl-clipboard cliphist grim slurp hyprsunset jq curl \
  wf-recorder hyprpicker swww satty tesseract tesseract-data-eng \
  qt6-declarative qt6-svg qt6-shadertools kvantum qt6ct \
  ttf-nerd-fonts-symbols ttf-cascadia-code-nerd \
  noto-fonts noto-fonts-emoji papirus-icon-theme

yay -S --needed hyprland aur/quickshell-git \
  fluent-gtk-theme fluent-icon-theme-git kvantum-theme-fluent-git

# Required for laptop backlight control
sudo usermod -aG video "$USER"
```

### 3. Setting Wallpapers
Place your preferred dark and light wallpapers at:
* `~/.config/quickshell/win11/wallpaper-dark.jpg`
* `~/.config/quickshell/win11/wallpaper-light.jpg`

Alternatively, configure custom paths inside **`Win + I` -> Personalization**.

---

## Troubleshooting and Error Recovery

### 1. Hyprland Shows the Yellow "Autogenerated Config" Banner
* **Cause:** Hyprland 0.55+ prioritizes `~/.config/hypr/hyprland.lua` over `hyprland.conf`, and Hyprland 0.57+ removed `.conf` support entirely. If an autogenerated `hyprland.lua` exists (or `install.sh` was run with `sudo`), Hyprland ignores `hyprland.conf`.
* **Fix:** Re-run `./install.sh` as your regular user (without `sudo`) so `~/.config/hypr/hyprland.lua` is deployed, then run `hyprctl reload`.

### 2. Hyprland Emergency Mode / Lua Syntax Error
* **Cause:** Invalid Lua syntax in `~/.config/hypr/hyprland.lua`.
* **Fix:**
  1. Press `Super + Q` (emergency terminal) or switch to a TTY with `Ctrl + Alt + F3`.
  2. Inspect the exact line number with `hyprctl configerrors` or restore the backup at `~/.config/hypr/hyprland.lua.bak`.
  3. Re-run `./install.sh` to restore a clean `hyprland.lua`.

### 3. `WARN: noctalia-qs was built against Qt 6.11.2...`
* **Cause:** The deprecated `noctalia-qs` fork is installed and out of sync with your system's Qt 6 version, which can cause crashes or blank panels.
* **Fix:** Replace it with a fresh build of upstream Quickshell:
  ```bash
  sudo pacman -Rdd noctalia-qs
  yay -S aur/quickshell-git
  ```

### 4. `Connections is not a type` or `SnapLayouts is not a type`
* **Cause:** Missing `import QtQuick` in `shell.qml` or an incomplete `quickshell/win11/qmldir` (in Qt 6, the presence of a `qmldir` disables automatic type discovery for unlisted `.qml` files).
* **Fix:** Ensure you are using the v14 `shell.qml` and `qmldir` (which explicitly registers all 31 uppercase `.qml` components and singletons).

### 5. Start Menu Opens, but Taskbar Is Missing
* **Cause:** Using `required property int index` inside a Quickshell `Variants` delegate (which only exposes `modelData`).
* **Fix:** Resolved in v13+ by computing primary-monitor status via `Quickshell.screens[0] === modelData` in `Taskbar.qml`, `DesktopMenu.qml`, and `greetd/shell.qml`.

### 6. Keyboard Shortcuts Stop Working After `Alt + Tab`
* **Cause:** Hyprland remained trapped inside the `alttab` submap.
* **Fix:** Recover immediately by running:
  ```bash
  hyprctl dispatch 'hl.dsp.submap("reset")'
  ```
  In v13+, `hyprland.lua` resets the submap natively on `Alt_L` release and `Escape`, and binds `Super + Enter` with `submap_universal = true` so Kitty remains accessible even inside submaps.

### 7. Screen Recording Will Not Stop
* **Cause:** `wf-recorder` can stall waiting for a new compositor frame after receiving `SIGINT`.
* **Fix:** Resolved in v13+ (`SnippingTool.qml` uses `exec wf-recorder`, sends graceful `SIGINT` on first click, automatically escalates to `SIGTERM` after 2.5 seconds, and force-kills on a second click). To manually clear a stuck process:
  ```bash
  pkill -INT -x wf-recorder; sleep 1; pkill -TERM -x wf-recorder; pkill -x slurp
  ```

### 8. Debugging Quickshell Manually
If the shell fails to appear after login, run it in the foreground to inspect live QML logs:
```bash
pkill -x quickshell 2>/dev/null
quickshell -c win11
```
Once verified, detach it cleanly (in Bash or Fish):
```bash
nohup quickshell -c win11 >/tmp/quickshell-win11.log 2>&1 &
```

---

## Sources and Acknowledgments

This project builds upon the following open-source projects and themes:

* **Hyprland & Official Plugins:** [hyprwm/Hyprland](https://github.com/hyprwm/Hyprland), [hyprwm/hyprland-plugins](https://github.com/hyprwm/hyprland-plugins) (`hyprbars`), [hyprwm/hypridle](https://github.com/hyprwm/hypridle), [hyprwm/hyprsunset](https://github.com/hyprwm/hyprsunset), [hyprwm/hyprpicker](https://github.com/hyprwm/hyprpicker)
* **Quickshell:** [outfoxxed/quickshell](https://github.com/outfoxxed/quickshell) (Qt 6 / QML Wayland shell framework, `ColorQuantizer`, `UPower`, `Bluetooth`, `Greetd`, and `Hyprland` integrations)
* **Fluent Visual Themes:** [vinceliuice/Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme), [vinceliuice/Fluent-icon-theme](https://github.com/vinceliuice/Fluent-icon-theme), [vinceliuice/Fluent-kde](https://github.com/vinceliuice/Fluent-kde) (Kvantum theme), [PapirusDevelopmentTeam/papirus-icon-theme](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme)
* **Wayland Ecosystem Utilities:** [LGFae/swww](https://github.com/LGFae/swww), [sentriz/cliphist](https://github.com/sentriz/cliphist), [emersion/grim](https://github.com/emersion/grim), [emersion/slurp](https://github.com/emersion/slurp), [ammen99/wf-recorder](https://github.com/ammen99/wf-recorder), [gabm/Satty](https://github.com/gabm/Satty), [kennylevinsen/greetd](https://github.com/kennylevinsen/greetd), [tesseract-ocr/tesseract](https://github.com/tesseract-ocr/tesseract)
* **Design Reference:** Microsoft Fluent Design 2 / WinUI 3 specification
