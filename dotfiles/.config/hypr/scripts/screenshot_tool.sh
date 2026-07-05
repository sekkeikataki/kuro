#!/usr/bin/env bash
# ==============================================================================
# Script: screenshot_tool.sh
# Purpose: Robust screenshot utility with Swappy integration and dependency fallbacks.
# Dependencies: grim, slurp, swappy (optional), grimblast (optional)
# Usage: ./screenshot_tool.sh [area|screen|window]
# ==============================================================================

ACTION=$1
SAVE_DIR="$HOME/Pictures/Screenshots"
mkdir -p "$SAVE_DIR"

# Generate a timestamped filename
FILE_NAME="screenshot_$(date +'%Y-%m-%d_%H-%M-%S').png"
SAVE_PATH="$SAVE_DIR/$FILE_NAME"

# Check for required base dependencies
if ! command -v grim &> /dev/null || ! command -v slurp &> /dev/null; then
    notify-send -u critical "Screenshot Error" "grim and slurp are required. Please install them."
    exit 1
fi

case "$ACTION" in
    area)
        killall swappy 2>/dev/null
        GEOM=$(slurp)
        if [ -z "$GEOM" ]; then
            exit 0
        fi
        grim -g "$GEOM" - | swappy -f - -o "$SAVE_PATH"
        ;;
    screen)
        killall swappy 2>/dev/null
        grim - | swappy -f - -o "$SAVE_PATH"
        ;;
    window)
        killall swappy 2>/dev/null
        if command -v grimblast &> /dev/null; then
            grimblast save active - | swappy -f - -o "$SAVE_PATH"
        else
             GEOM=$(hyprctl activewindow -j | jq -r '"\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"')
             grim -g "$GEOM" - | swappy -f - -o "$SAVE_PATH"
        fi
        ;;
    *)
        echo "Usage: $0 {area|screen|window}"
        exit 1
        ;;
esac

exit 0
