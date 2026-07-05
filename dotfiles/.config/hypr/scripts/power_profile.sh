#!/usr/bin/env bash
# ==============================================================================
# Script: power_profile.sh
# Purpose: Cycle system power modes (power-saver -> balanced -> performance),
#          like the Windows power mode slider / Lenovo Fn+Q.
# Dependencies: power-profiles-daemon (powerprofilesctl)
# ==============================================================================

if ! command -v powerprofilesctl >/dev/null 2>&1; then
    notify-send -u normal -a "Power Profile" "power-profiles-daemon is not installed."
    exit 1
fi

CURRENT=$(powerprofilesctl get)

case "$CURRENT" in
    power-saver) NEXT="balanced" ;;
    balanced)    NEXT="performance" ;;
    *)           NEXT="power-saver" ;;
esac

# Not every machine exposes a 'performance' profile; fall back gracefully.
if ! powerprofilesctl set "$NEXT" 2>/dev/null; then
    NEXT="power-saver"
    powerprofilesctl set "$NEXT"
fi

notify-send -a "Power Profile" -t 3000 -i battery \
    "Power Mode" "Switched to: ${NEXT}"

exit 0
