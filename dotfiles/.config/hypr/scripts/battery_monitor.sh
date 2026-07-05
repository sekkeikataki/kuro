#!/usr/bin/env bash
# ==============================================================================
# Script: battery_monitor.sh
# Purpose: This script runs in the background and watches your battery level.
#          It will send a popup notification if your battery is dying or full.
# ==============================================================================

# --- Setup & Safety ---
# This part makes sure that if you start the script twice, the old one stops.
if pgrep -f "battery_monitor.sh" | grep -v $$ > /dev/null; then
    exit 0
fi

# This checks if your computer actually HAS a battery (like a laptop).
# If you are on a Desktop PC, the script will just stop here.
# We read the battery directly from the kernel (/sys) - no external tools needed.
BAT_PATH=$(ls -d /sys/class/power_supply/BAT* /sys/class/power_supply/CMB* 2>/dev/null | head -n 1)
if [[ -z "$BAT_PATH" ]]; then
    exit 0
fi

# These flags make sure each alert fires only ONCE per event,
# instead of nagging you every 5 minutes.
LOW_NOTIFIED=0
FULL_NOTIFIED=0

# --- The Monitoring Loop ---
# This loop runs forever as long as your computer is on.
while true; do
    # 1. Get status (Charging/Discharging/Full) and percentage straight from the kernel
    BATTERY_STATE=$(<"$BAT_PATH/status")
    BATTERY_PERCENT=$(<"$BAT_PATH/capacity")

    # 2. Handle Low Battery (If unplugged and at/below 20%)
    if [[ "$BATTERY_STATE" == "Discharging" && "$BATTERY_PERCENT" -le 20 ]]; then
        if [[ "$LOW_NOTIFIED" -eq 0 ]]; then
            notify-send -u critical -a "Battery Monitor" -t 5000 \
                "Low Battery!" "Battery is at ${BATTERY_PERCENT}%. Please plug in your charger."
            LOW_NOTIFIED=1
        fi
    else
        LOW_NOTIFIED=0
    fi

    # 3. Handle Full Battery (If charging and almost full)
    if [[ "$BATTERY_STATE" != "Discharging" && "$BATTERY_PERCENT" -ge 98 ]]; then
        if [[ "$FULL_NOTIFIED" -eq 0 ]]; then
            notify-send -u normal -a "Battery Monitor" -t 5000 \
                "Battery Full!" "Battery is at ${BATTERY_PERCENT}%. You can unplug your charger now."
            FULL_NOTIFIED=1
        fi
    else
        FULL_NOTIFIED=0
    fi

    # 4. Check more often when the battery is draining low, otherwise relax.
    if [[ "$BATTERY_STATE" == "Discharging" && "$BATTERY_PERCENT" -le 25 ]]; then
        sleep 60
    else
        sleep 300
    fi
done
