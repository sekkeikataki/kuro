#!/usr/bin/env bash
# ==============================================================================
# Script: idle_inhibitor.sh
# Purpose: "Caffeine" - keep the screen awake on demand (for videos, reading,
#          downloads). Toggling OFF idle management stops dimming, locking and
#          sleeping; toggling back ON restores the machine-appropriate profile
#          (laptop vs desktop), exactly matching session_services.sh.
# Dependencies (optional): hypridle
# Usage: ./idle_inhibitor.sh {toggle|status}
#   toggle  - flip caffeine on/off (bind this to a key)
#   status  - print JSON describing the current state (informational;
#             quickshell derives caffeine state directly)
# ==============================================================================

ICON_AWAKE=""    # coffee cup  -> caffeine ON  (idle disabled)
ICON_NORMAL="󰒲"   # zzz         -> caffeine OFF (normal idle/lock/sleep)

start_hypridle() {
    if ls /sys/class/power_supply/BAT* /sys/class/power_supply/CMB* >/dev/null 2>&1; then
        hypridle >/dev/null 2>&1 &
    else
        hypridle --config "$HOME/.config/hypr/hypridle-desktop.conf" >/dev/null 2>&1 &
    fi
}

case "${1:-}" in
    toggle)
        if ! command -v hypridle >/dev/null 2>&1; then
            notify-send -a "Caffeine" "Idle management (hypridle) is not installed."
            exit 0
        fi
        if pgrep -x hypridle >/dev/null; then
            # Idle mgmt is running -> turn caffeine ON by stopping it.
            pkill -x hypridle
            notify-send -a "Caffeine" -t 3000 -i application-x-executable \
                "Caffeine On" "Screen stays awake - idle, lock and sleep are paused."
        else
            # Idle mgmt is off -> turn caffeine OFF by restoring it.
            start_hypridle
            notify-send -a "Caffeine" -t 3000 -i battery \
                "Caffeine Off" "Normal idle, lock and sleep restored."
        fi
        # quickshell derives the caffeine state directly, so there is no bar
        # signal to send anymore.
        ;;
    status)
        # Hidden entirely when idle management isn't part of this install.
        if ! command -v hypridle >/dev/null 2>&1; then
            printf '{"text":"","tooltip":""}\n'
            exit 0
        fi
        if pgrep -x hypridle >/dev/null; then
            printf '{"text":"%s","alt":"off","class":"inactive","tooltip":"Caffeine off - normal idle, lock and sleep"}\n' "$ICON_NORMAL"
        else
            printf '{"text":"%s","alt":"on","class":"active","tooltip":"Caffeine on - screen will stay awake"}\n' "$ICON_AWAKE"
        fi
        ;;
    *)
        echo "Usage: $0 {toggle|status}"
        exit 1
        ;;
esac

exit 0
