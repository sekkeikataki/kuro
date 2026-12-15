#!/usr/bin/env bash
# ==============================================================================
# Script: sleep.sh
# Purpose: "Sleep" for this desktop = PC keeps running (local AI stays up 24/7)
#          but goes dark and quiet:
#            - all monitors off (any input wakes them again)
#            - all RGB off (GPU, keyboard, mouse, motherboard)
#            - CPU/GPU coolers at a low fixed speed; case fans stopped
#          Wake with wake.sh (bind: Super+Shift+W) to restore lights and fans.
# ==============================================================================
set -u

STATE_DIR=${XDG_RUNTIME_DIR:-/tmp}
STATE_FILE=$STATE_DIR/hypr-standby-$UID.state
PID_FILE=$STATE_DIR/hypr-standby-$UID.watchdog.pid
SCRIPT_PATH=$(readlink -f "$0")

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

set_fans() {
    local mode=$1
    local duty=${2:-}
    local hwmon i channel_duty failed=0
    hwmon=$(find_nct6797) || return 1

    for i in {1..6}; do
        [ -e "$hwmon/pwm${i}_enable" ] || continue
        printf '%s\n' "$mode" | sudo -n tee "$hwmon/pwm${i}_enable" >/dev/null || failed=1
        if [ -n "$duty" ] && [ -e "$hwmon/pwm$i" ]; then
            channel_duty=$duty
            if [ "$mode" -eq 1 ]; then
                case $i in
                    1|2) ;;
                    *) channel_duty=0 ;;
                esac
            fi
            printf '%s\n' "$channel_duty" | sudo -n tee "$hwmon/pwm$i" >/dev/null || failed=1
        fi
    done
    return "$failed"
}

find_tctl_input() {
    local label
    for label in /sys/class/hwmon/hwmon*/temp*_label; do
        [ -r "$label" ] || continue
        if [ "$(<"$label")" = "Tctl" ]; then
            printf '%s\n' "${label%_label}_input"
            return 0
        fi
    done
    return 1
}

thermal_watchdog() {
    local tctl temp
    tctl=$(find_tctl_input) || {
        notify-send -a "Standby Mode" -u critical "Thermal guard unavailable" "Tctl sensor was not found. Fans remain at low fixed speed."
        exit 1
    }

    while :; do
        read -r temp < "$tctl" || temp=""
        case $temp in
            ''|*[!0-9]*) ;;
            *)
                if [ "$temp" -gt 80000 ]; then
                    if set_fans 5; then
                        notify-send -a "Standby Mode" -u critical "Thermal guard activated" "Tctl exceeded 80°C. BIOS Smart Fan control restored."
                    else
                        notify-send -a "Standby Mode" -u critical "Thermal guard fan error" "Tctl exceeded 80°C, but Smart Fan control could not be restored."
                    fi
                    exit 0
                fi
                ;;
        esac
        sleep 5
    done
}

if [ "${1:-}" = "--thermal-watchdog" ]; then
    thermal_watchdog
fi

if [ -r "$PID_FILE" ]; then
    read -r old_pid < "$PID_FILE" || old_pid=""
    case $old_pid in
        ''|*[!0-9]*) rm -f "$PID_FILE" ;;
        *)
            if kill -0 "$old_pid" 2>/dev/null; then
                hyprctl dispatch 'hl.dsp.dpms("off")' >/dev/null
                exit 0
            fi
            rm -f "$PID_FILE"
            ;;
    esac
fi

# 1. Save current RGB state, then kill the lights
sudo -n openrgb -sp pre-sleep >/dev/null 2>&1
sudo -n openrgb -d "Sapphire" -m off      >/dev/null 2>&1   # GPU
sudo -n openrgb -d "G502"     -m off      >/dev/null 2>&1   # mouse
sudo -n openrgb -d "Mintaka"  -c 000000   >/dev/null 2>&1   # keyboard (host-driven: push black)
sudo -n openrgb -d "Mintaka"  -m off      >/dev/null 2>&1   # keyboard: Off mode if it accepts it
sudo -n openrgb -d "MSI"      -c 000000   >/dev/null 2>&1   # motherboard / case RGB

# 2. Fans: CPU/GPU coolers at low fixed duty, case fans stopped
if ! set_fans 1 90; then
    notify-send -a "Standby Mode" -u critical "Fan control error" "Could not configure the nct6797 standby fan duties."
fi

date > "$STATE_FILE"
setsid "$SCRIPT_PATH" --thermal-watchdog >/dev/null 2>&1 &
echo "$!" > "$PID_FILE"

notify-send -a "Standby Mode" -t 3000 -i weather-clear-night \
    "Standby mode on" "Monitors off, lights off, fans quiet. PC keeps running. Super+Shift+W to wake."

# 3. Monitors off last so OpenRGB's device access cannot reawaken them
hyprctl dispatch 'hl.dsp.dpms("off")' >/dev/null

# The AOC HDMI output reconnects shortly after DPMS off and is re-enabled by Hyprland.
(
    sleep 20
    if [ -e "$STATE_FILE" ]; then
        hyprctl dispatch 'hl.dsp.dpms("off")' >/dev/null
    fi
) >/dev/null 2>&1 &
