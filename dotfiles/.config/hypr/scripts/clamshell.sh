#!/usr/bin/env bash
# ==============================================================================
# Script: clamshell.sh
# Purpose: Windows-style lid behavior. Closing the lid with an external
#          monitor connected keeps the session running on that monitor
#          (clamshell/docked mode). With no external monitor, it locks.
#          Triggered by the 'Lid Switch' binds in hyprland.lua; desktops
#          have no lid switch, so this never runs there.
# Dependencies: jq
# Usage: ./clamshell.sh [close|open]
# ==============================================================================

command -v jq >/dev/null 2>&1 || exit 0

# Find the internal laptop panel (eDP-*). No panel -> nothing to manage.
INTERNAL=$(hyprctl monitors all -j | jq -r '.[].name' | grep -m1 '^eDP')
[[ -z "$INTERNAL" ]] && exit 0

case "$1" in
    close)
        EXTERNALS=$(hyprctl monitors -j | jq --arg i "$INTERNAL" \
            '[.[] | select(.name != $i)] | length')
        if [[ "$EXTERNALS" -gt 0 ]]; then
            # Docked: hand the workspaces over to the external monitor
            hyprctl eval "hl.monitor({ output = \"$INTERNAL\", disabled = true })" >/dev/null
        else
            # On the go: just lock. Suspend-on-lid stays managed by
            # systemd-logind, exactly as before.
            pidof hyprlock >/dev/null || hyprlock &
        fi
        ;;
    open)
        hyprctl eval "hl.monitor({ output = \"$INTERNAL\", mode = \"preferred\", position = \"auto\", scale = 1 })" >/dev/null
        ;;
    *)
        echo "Usage: $0 {close|open}"
        exit 1
        ;;
esac

exit 0
