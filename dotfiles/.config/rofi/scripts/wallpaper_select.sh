#!/usr/bin/env bash
# ==============================================================================
# Script: wallpaper_select.sh
# Purpose: Wayland-Rofi script to select wallpapers from the wallpaper bank.
#          Invokes Wallust to regenerate colors when a wallpaper is chosen.
# Dependencies: rofi-wayland, swww (or swaybg/hyprpaper), wallust
# ==============================================================================

WALLPAPER_DIR="$HOME/Pictures/Wallpapers"
# Ensure directory exists
mkdir -p "$WALLPAPER_DIR"

# Check if there are any files
if [ -z "$(ls -A "$WALLPAPER_DIR")" ]; then
    notify-send "Wallpaper Select" "No wallpapers found in $WALLPAPER_DIR"
    exit 1
fi

# List images safely and feed to rofi
SELECTED=$(find "$WALLPAPER_DIR" -type f -iregex '.*\.\(jpg\|jpeg\|png\|gif\)' -printf "%f\n" | rofi -dmenu -i -p "Select Wallpaper")

if [[ -n "$SELECTED" ]]; then
    FULL_PATH="$WALLPAPER_DIR/$SELECTED"
    
    # 1. Set the wallpaper
    if ! swww query &> /dev/null; then
        swww-daemon &
        sleep 1
    fi
    swww img "$FULL_PATH" --transition-type wipe --transition-duration 1

    # Remember this choice so it is restored automatically on next login.
    "$HOME/.config/hypr/scripts/wallpaper.sh" set "$FULL_PATH"

    # 2. Extract colors with Wallust (using custom black/red templates)
    #    Skipped gracefully if wallust isn't installed.
    if command -v wallust &> /dev/null; then
        wallust run "$FULL_PATH"

        # 3. Reload UI components that depend on wallust (e.g. swaync, waybar)
        swaync-client -rs >/dev/null 2>&1
        pkill -x waybar && setsid waybar >/dev/null 2>&1 &

        notify-send "Theme Applied" "Wallpaper and colors updated successfully."
    else
        notify-send "Wallpaper Applied" "Install 'wallust' to also update UI colors dynamically."
    fi
fi

exit 0
