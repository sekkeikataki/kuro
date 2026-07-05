#!/usr/bin/env bash
# ==============================================================================
# Script: hints_popup.sh
# Purpose: Displays a Rofi popup with keybind hints, generated LIVE from
#          hyprland.conf so it never goes stale. Every bind with a trailing
#          '# comment' in the config shows up here automatically.
# Dependencies: rofi-wayland
# ==============================================================================

CONF="$HOME/.config/hypr/hyprland.conf"

grep -E '^bind[elm]* = ' "$CONF" | grep '#' | \
    sed -E 's/^bind[elm]* = //; s/\$mainMod/SUPER/g' | \
    awk -F'#' '{
        desc = $2
        sub(/^[ \t]+/, "", desc)
        split($1, parts, ",")
        mods = parts[1]; key = parts[2]
        gsub(/^[ \t]+|[ \t]+$/, "", mods)
        gsub(/^[ \t]+|[ \t]+$/, "", key)
        gsub(/[ \t]+/, " + ", mods)
        combo = (mods == "") ? key : mods " + " key
        printf "%-24s : %s\n", combo, desc
    }' | \
    rofi -dmenu -i -p "Hints & Keybinds" \
        -theme-str 'window {width: 700px;} listview {lines: 15;}'
