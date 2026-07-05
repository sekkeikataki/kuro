#!/usr/bin/env bash
# ==============================================================================
# Script: night_light.sh
# Purpose: Toggle a warm color temperature, like the Windows "Night light".
#          Works on both laptop and desktop (only runs when you press the key).
# Dependencies: hyprsunset
# ==============================================================================

TEMP=4000 # Kelvin. Lower = warmer/more orange.

if ! command -v hyprsunset >/dev/null 2>&1; then
    notify-send -u normal -a "Night Light" "hyprsunset is not installed."
    exit 1
fi

if pgrep -x hyprsunset >/dev/null; then
    pkill -x hyprsunset
    notify-send -a "Night Light" -t 3000 -i weather-clear \
        "Night Light Off" "Normal colors restored."
else
    hyprsunset -t "$TEMP" >/dev/null 2>&1 &
    notify-send -a "Night Light" -t 3000 -i weather-clear-night \
        "Night Light On" "Color temperature: ${TEMP}K"
fi

exit 0
