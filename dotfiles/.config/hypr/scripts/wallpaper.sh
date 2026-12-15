#!/usr/bin/env bash
# ==============================================================================
# Script: wallpaper.sh
# Purpose: Restore or set wallpapers across all monitors via awww, maintain a
#          symlink for hyprlock, and optionally trigger dynamic theme sync.
# Usage: ./wallpaper.sh {init|set <path>|apply <path> [resize_mode]}
# ==============================================================================

set -euo pipefail

CACHE_DIR="$HOME/.cache/hypr"
CACHE_FILE="$CACHE_DIR/last_wallpaper"
CURRENT_LINK="$CACHE_DIR/current_wallpaper"
WALLPAPER_DIR="$HOME/Pictures/Wallpapers"

pick_fallback() {
    if [[ -d "$WALLPAPER_DIR" ]]; then
        find "$WALLPAPER_DIR" -maxdepth 2 -type f \
            \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.avif' \) \
            | sort | head -n 1
    fi
}

remember_wallpaper() {
    local path="$1"
    mkdir -p "$CACHE_DIR"
    printf '%s\n' "$path" > "$CACHE_FILE"
    ln -sfn "$path" "$CURRENT_LINK"
}

ensure_daemon() {
    command -v awww >/dev/null 2>&1 || return 1
    if ! awww query >/dev/null 2>&1; then
        pgrep -x awww-daemon >/dev/null 2>&1 || (awww-daemon >/dev/null 2>&1 &)
        for _ in $(seq 1 25); do
            awww query >/dev/null 2>&1 && return 0
            sleep 0.2
        done
        return 1
    fi
    return 0
}

apply_image() {
    local path="$1"
    local mode="${2:-crop}"
    ensure_daemon || return 1
    remember_wallpaper "$path"
    awww img "$path" \
        --resize "$mode" \
        --transition-type grow \
        --transition-pos 0.85,0.15 \
        --transition-fps 144 \
        --transition-duration 0.9 >/dev/null 2>&1
}

case "${1:-init}" in
    init)
        wallpaper=""
        if [[ -f "$CACHE_FILE" ]]; then
            saved="$(<"$CACHE_FILE")"
            [[ -n "$saved" && -f "$saved" ]] && wallpaper="$saved"
        fi
        if [[ -z "$wallpaper" ]]; then
            wallpaper="$(pick_fallback || true)"
        fi
        [[ -n "$wallpaper" && -f "$wallpaper" ]] || exit 0
        apply_image "$wallpaper" "crop" || true
        ;;
    set)
        [[ -n "${2:-}" && -f "$2" ]] || { echo "Usage: $0 set <path>"; exit 1; }
        remember_wallpaper "$2"
        ;;
    apply)
        [[ -n "${2:-}" && -f "$2" ]] || { echo "Usage: $0 apply <path> [crop|fit|no|stretch]"; exit 1; }
        apply_image "$2" "${3:-crop}"
        ;;
    *)
        echo "Usage: $0 {init|set <path>|apply <path> [mode]}"
        exit 1
        ;;
esac

exit 0
