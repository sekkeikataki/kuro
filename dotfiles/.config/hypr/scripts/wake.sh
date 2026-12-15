#!/usr/bin/env bash
# ==============================================================================
# Script: wake.sh
# Purpose: Undo sleep.sh — monitors on, RGB restored from saved profile,
#          fans back to BIOS Smart Fan curves.
# ==============================================================================
set -u

STATE_DIR=${XDG_RUNTIME_DIR:-/tmp}
STATE_FILE=$STATE_DIR/hypr-standby-$UID.state
PID_FILE=$STATE_DIR/hypr-standby-$UID.watchdog.pid

find_nct6797() {
    local name
    for name in /sys/class/hwmon/hwmon*/name; do
        [ -r "$name" ] || continue
        if [ "$(<"$name")" = "nct6797" ]; then
            dirname "$name"
            return 0
        fi
    done
    return 1
}

restore_smart_fans() {
    local hwmon i failed=0
    hwmon=$(find_nct6797) || return 1

    for i in {1..6}; do
        [ -e "$hwmon/pwm${i}_enable" ] || continue
        printf '5\n' | sudo -n tee "$hwmon/pwm${i}_enable" >/dev/null || failed=1
    done
    return "$failed"
}

if [ -r "$PID_FILE" ]; then
    read -r watchdog_pid < "$PID_FILE" || watchdog_pid=""
    case $watchdog_pid in
        ''|*[!0-9]*) ;;
        *)
            if kill -0 "$watchdog_pid" 2>/dev/null; then
                kill "$watchdog_pid"
            fi
            ;;
    esac
fi
rm -f "$STATE_FILE" "$PID_FILE"

# 1. Monitors on
hyprctl dispatch 'hl.dsp.dpms("on")' >/dev/null

# 2. Restore RGB from the profile saved by sleep.sh
if sudo -n openrgb -lp 2>/dev/null | grep -q 'pre-sleep'; then
    sudo -n openrgb -p pre-sleep >/dev/null 2>&1
fi

# 3. Fans back to Smart Fan (mode 5)
if ! restore_smart_fans; then
    notify-send -a "Standby Mode" -u critical "Fan restore error" "Could not restore every nct6797 channel to BIOS Smart Fan mode."
fi

notify-send -a "Standby Mode" -t 3000 -i weather-clear \
    "Welcome back" "Monitors, lights and fan control restored."
