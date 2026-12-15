#!/usr/bin/env bash
# ==============================================================================
# Script: auto_rotate.sh
# Purpose: Auto-rotates the internal screen (and touch input) using the
#          accelerometer, replicating Windows tablet auto-rotation.
#          Started by tablet_mode.sh when the 2-in-1 is flipped, stopped
#          when it returns to laptop mode.
# Dependencies: iio-sensor-proxy (monitor-sensor), jq
# Safety: Exits immediately if the sensor tools or an internal panel
#         are missing, so it can never affect a desktop.
# ==============================================================================

# Only one instance at a time
if pgrep -f "auto_rotate.sh" | grep -v $$ > /dev/null; then
    exit 0
fi

# Bail out quietly on machines without the required tools (e.g. desktops)
command -v monitor-sensor >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

# Find the internal laptop panel (eDP-*). No panel -> not a laptop -> exit.
INTERNAL=$(hyprctl monitors all -j | jq -r '.[].name' | grep -m1 '^eDP')
[[ -z "$INTERNAL" ]] && exit 0

# Rotate the screen AND the touchscreen/stylus input together,
# otherwise touches would land in the wrong place after rotating.
apply_transform() {
    hyprctl eval "hl.monitor({ output = \"$INTERNAL\", mode = \"preferred\", position = \"auto\", scale = 1, transform = $1 })" >/dev/null
    hyprctl eval "hl.config({ input = { touchdevice = { transform = $1 } } })" >/dev/null
    hyprctl eval "hl.config({ input = { tablet = { transform = $1 } } })" >/dev/null
}

# Listen to orientation events from the accelerometer daemon
monitor-sensor 2>/dev/null | while read -r line; do
    case "$line" in
        *"orientation changed: normal"*)    apply_transform 0 ;;
        *"orientation changed: left-up"*)   apply_transform 1 ;;
        *"orientation changed: bottom-up"*) apply_transform 2 ;;
        *"orientation changed: right-up"*)  apply_transform 3 ;;
    esac
done
