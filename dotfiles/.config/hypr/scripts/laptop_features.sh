#!/usr/bin/env bash
# ==============================================================================
# Script: laptop_features.sh
# Purpose: Starts laptop-only background services (idle management, etc.).
#          On a Desktop PC (no battery), this script exits immediately,
#          so it is always safe to keep in exec-once.
# Dependencies (optional): hypridle
# ==============================================================================

# Desktop guard: no battery means this is not a laptop -> do nothing.
if ! ls /sys/class/power_supply/BAT* /sys/class/power_supply/CMB* >/dev/null 2>&1; then
    exit 0
fi

# Idle management: dims the screen, locks, turns the display off, and
# suspends after inactivity (like the Windows "Screen and sleep" settings).
if command -v hypridle >/dev/null 2>&1 && ! pgrep -x hypridle >/dev/null; then
    hypridle &
fi

exit 0
