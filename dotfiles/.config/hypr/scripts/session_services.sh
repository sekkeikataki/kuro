#!/usr/bin/env bash
# ==============================================================================
# Script: session_services.sh
# Purpose: Starts idle management with the right profile for this machine:
#          - Laptop (battery present): hypridle.conf
#            (dim -> lock -> screen off -> suspend)
#          - Desktop: hypridle-desktop.conf
#            (lock -> screen off only; longer timeouts, never suspends)
# Dependencies (optional): hypridle
# ==============================================================================

command -v hypridle >/dev/null 2>&1 || exit 0
pgrep -x hypridle >/dev/null && exit 0

if ls /sys/class/power_supply/BAT* /sys/class/power_supply/CMB* >/dev/null 2>&1; then
    hypridle &
else
    hypridle --config "$HOME/.config/hypr/hypridle-desktop.conf" &
fi

exit 0
