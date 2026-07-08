#!/usr/bin/env bash
# ==============================================================================
# Script: wallpaper.sh
# Purpose: Make the desktop show a wallpaper immediately on login, and remember
#          the last one you picked across reboots. Without this, swww starts
#          with a blank background until you manually choose an image.
# Dependencies: swww
# Usage: ./wallpaper.sh {init|set <path>}
#   init         - restore the remembered wallpaper (or the default) at startup
#   set <path>   - record <path> as the remembered wallpaper
# ==============================================================================

CACHE_FILE="$HOME/.cache/hypr/last_wallpaper"
DEFAULT="$HOME/Pictures/Wallpapers/elite_v2.png"

case "${1:-init}" in
    init)
        command -v swww >/dev/null 2>&1 || exit 0
        # Wait (up to ~4s) for the swww daemon started in exec-once to be ready.
        for _ in $(seq 1 20); do
            swww query >/dev/null 2>&1 && break
            sleep 0.2
        done
        swww query >/dev/null 2>&1 || exit 0

        wallpaper="$DEFAULT"
        if [[ -f "$CACHE_FILE" ]]; then
            saved="$(<"$CACHE_FILE")"
            [[ -n "$saved" && -f "$saved" ]] && wallpaper="$saved"
        fi
        [[ -f "$wallpaper" ]] || exit 0
        swww img "$wallpaper" --transition-type grow --transition-pos 0.9,0.1 \
            --transition-duration 1 >/dev/null 2>&1
        ;;
    set)
        [[ -n "${2:-}" && -f "$2" ]] || { echo "Usage: $0 set <path>"; exit 1; }
        mkdir -p "$(dirname "$CACHE_FILE")"
        printf '%s\n' "$2" > "$CACHE_FILE"
        ;;
    *)
        echo "Usage: $0 {init|set <path>}"
        exit 1
        ;;
esac

exit 0
