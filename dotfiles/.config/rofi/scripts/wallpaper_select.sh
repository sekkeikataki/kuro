#!/usr/bin/env bash
set -euo pipefail

WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
mkdir -p "$WALLPAPER_DIR"

if [ -z "$(ls -A "$WALLPAPER_DIR")" ]; then
    notify-send "Wallpaper Select" "No wallpapers found in $WALLPAPER_DIR"
    exit 1
fi

SELECTED=$(find "$WALLPAPER_DIR" -type f -iregex '.*\.\(jpg\|jpeg\|png\|webp\|gif\|avif\)' -printf "%f\n" | sort | rofi -dmenu -i -p "Select Wallpaper")

if [[ -n "$SELECTED" ]]; then
    FULL_PATH="$WALLPAPER_DIR/$SELECTED"
    "$HOME/.config/hypr/scripts/wallpaper.sh" apply "$FULL_PATH" crop
    python3 "$HOME/.config/quickshell/scripts/apply_theme.py" --from-wallust "$FULL_PATH" >/dev/null 2>&1 || true
    notify-send "Wallpaper & Palette Applied" "$SELECTED"
fi
