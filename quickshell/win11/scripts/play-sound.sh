#!/usr/bin/env bash
# Plays a named Windows 11 system sound cue via PipeWire (pw-play) or PulseAudio (paplay).
# Custom overrides: drop any <cue>.wav or <cue>.oga into ~/.config/quickshell/win11/sounds/
set -euo pipefail

CUE="${1:-notification}"
VOL="${2:-0.75}"

[[ "$CUE" =~ ^[a-z0-9-]+$ ]] || exit 0
[[ "$VOL" =~ ^[0-9]+(\.[0-9]+)?$ ]] || VOL="0.75"

SOUND_DIR="$HOME/.config/quickshell/win11/sounds"
FILE=""

for ext in wav oga ogg flac; do
    if [[ -f "$SOUND_DIR/$CUE.$ext" ]]; then
        FILE="$SOUND_DIR/$CUE.$ext"
        break
    fi
done

if [[ -z "$FILE" ]]; then
    case "$CUE" in
        notification)     CANDIDATES=(message-new-instant.oga bell.oga) ;;
        critical)         CANDIDATES=(dialog-warning.oga alarm-clock-elapsed.oga) ;;
        volume)           CANDIDATES=(audio-volume-change.oga) ;;
        power-connect)    CANDIDATES=(power-plug.oga device-added.oga) ;;
        power-disconnect) CANDIDATES=(power-unplug.oga device-removed.oga) ;;
        focus-done)       CANDIDATES=(complete.oga bell.oga) ;;
        lock|unlock)      CANDIDATES=(screen-capture.oga bell.oga) ;;
        *)                CANDIDATES=(bell.oga) ;;
    esac
    for c in "${CANDIDATES[@]}"; do
        if [[ -f "/usr/share/sounds/freedesktop/stereo/$c" ]]; then
            FILE="/usr/share/sounds/freedesktop/stereo/$c"
            break
        fi
    done
fi

[[ -n "$FILE" && -f "$FILE" ]] || exit 0

if command -v pw-play >/dev/null 2>&1; then
    exec pw-play --volume "$VOL" "$FILE" >/dev/null 2>&1
elif command -v paplay >/dev/null 2>&1; then
    PA_VOL=$(awk -v v="$VOL" 'BEGIN{p=int(v*65536); if(p<0)p=0; if(p>65536)p=65536; print p}')
    exec paplay --volume="$PA_VOL" "$FILE" >/dev/null 2>&1
fi
