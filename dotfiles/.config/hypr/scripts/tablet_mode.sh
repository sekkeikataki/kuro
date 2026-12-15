#!/usr/bin/env bash
# ==============================================================================
# Script: tablet_mode.sh
# Purpose: Reacts to the Yoga's tablet-mode switch (screen flipped past 360°),
#          replicating the Windows "Tablet Mode" experience:
#          - Starts the on-screen touch keyboard (wvkbd)
#          - Enables accelerometer auto-rotation
#          Triggered by the 'switch' binds in hyprland.lua; those binds
#          never fire on hardware without a tablet-mode switch.
# Dependencies (optional): wvkbd, iio-sensor-proxy, jq
# Usage: ./tablet_mode.sh [on|off]
# ==============================================================================

reset_rotation() {
    command -v jq >/dev/null 2>&1 || return
    local internal
    internal=$(hyprctl monitors all -j | jq -r '.[].name' | grep -m1 '^eDP')
    [[ -z "$internal" ]] && return
    hyprctl eval "hl.monitor({ output = \"$internal\", mode = \"preferred\", position = \"auto\", scale = 1, transform = 0 })" >/dev/null
    hyprctl eval 'hl.config({ input = { touchdevice = { transform = 0 } } })' >/dev/null
    hyprctl eval 'hl.config({ input = { tablet = { transform = 0 } } })' >/dev/null
}

case "$1" in
    on)
        # Touch keyboard, docked at the bottom like the Windows touch keyboard
        if command -v wvkbd-mobintl >/dev/null 2>&1 && ! pgrep -x wvkbd-mobintl >/dev/null; then
            wvkbd-mobintl -L 260 &
        fi
        # Auto-rotation follows how you hold the device
        ~/.config/hypr/scripts/auto_rotate.sh &
        notify-send -a "Tablet Mode" -t 3000 -i input-tablet \
            "Tablet Mode" "Touch keyboard and auto-rotation enabled."
        ;;
    off)
        pkill -x wvkbd-mobintl 2>/dev/null
        pkill -f "auto_rotate.sh" 2>/dev/null
        pkill -x monitor-sensor 2>/dev/null
        reset_rotation
        notify-send -a "Tablet Mode" -t 3000 -i input-keyboard \
            "Laptop Mode" "Back to keyboard and touchpad."
        ;;
    *)
        echo "Usage: $0 {on|off}"
        exit 1
        ;;
esac

exit 0
