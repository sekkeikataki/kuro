#!/usr/bin/env bash
# ==============================================================================
# Script: keybinds.sh
# Purpose: Dynamically parse hyprland.conf and display keybinds via Rofi.
# ==============================================================================

# Parse the config for bindings, clean up the output, and pass to Rofi
grep -E '^bind(e|m|)?\s*=' ~/.config/hypr/hyprland.conf | \
    sed 's/bind[a-z]* = //g' | \
    sed 's/, exec, / -> /g' | \
    sed 's/, / + /g' | \
    rofi -dmenu -i -p "Keybinds"
