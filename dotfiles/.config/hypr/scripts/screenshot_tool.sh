#!/usr/bin/env bash
# ==============================================================================
# Script: screenshot_tool.sh
# Purpose: Silent screenshot utility - captures, saves, and copies to clipboard.
#           No preview/editor popup.
# Dependencies: grim, slurp (for area), wl-clipboard (wl-copy)
# Usage: ./screenshot_tool.sh [area|screen|window]
# ==============================================================================

ACTION=$1
SAVE_DIR="$HOME/Pictures/Screenshots"
mkdir -p "$SAVE_DIR"

FILE_NAME="screenshot_$(date +'%Y-%m-%d_%H-%M-%S').png"
SAVE_PATH="$SAVE_DIR/$FILE_NAME"

if ! command -v grim &> /dev/null || ! command -v wl-copy &> /dev/null; then
    notify-send -u critical "Screenshot Error" "grim and wl-clipboard (wl-copy) are required."
    exit 1
fi

copy_clipboard() {
    tee "$SAVE_PATH" | wl-copy -t image/png && \
        notify-send -t 1500 "Screenshot" "Copied to clipboard"
}

case "$ACTION" in
    area)
        GEOM=$(slurp)
        [ -z "$GEOM" ] && exit 0
        grim -g "$GEOM" - | copy_clipboard
        ;;
    screen)
        grim - | copy_clipboard
        ;;
    window)
        GEOM=$(hyprctl activewindow -j | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
        [ -z "$GEOM" ] && exit 0
        grim -g "$GEOM" - | copy_clipboard
        ;;
    *)
        echo "Usage: $0 {area|screen|window}"
        exit 1
        ;;
esac

exit 0
