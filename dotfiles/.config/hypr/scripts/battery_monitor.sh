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
if ! ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && ! ls /sys/class/power_supply/CMB* >/dev/null 2>&1; then
    exit 0
fi

# --- The Monitoring Loop ---
# This loop runs forever as long as your computer is on.
while true; do
    # 1. Get the current battery status (Charging, Discharging, or Full)
    BATTERY_STATE=$(acpi -b | head -n 1 | grep -P -o '(Charging|Discharging|Full)')
    
    # 2. Get the current battery percentage (e.g., 85)
    BATTERY_PERCENT=$(acpi -b | head -n 1 | grep -P -o '[0-9]+(?=%)')

    # Safety check: if 'acpi' tool is missing, tell the user and stop.
    if [[ -z "$BATTERY_PERCENT" ]]; then
        if ! command -v acpi &> /dev/null; then
             notify-send -u critical "Battery Monitor" "The 'acpi' tool is missing. Please install it."
        fi
        exit 0
    fi

    # 3. Handle Low Battery (If unplugged and below 20%)
    if [[ "$BATTERY_STATE" == "Discharging" && "$BATTERY_PERCENT" -le 20 ]]; then
        notify-send -u critical -a "Battery Monitor" -t 5000 \
            "Low Battery!" "Battery is at ${BATTERY_PERCENT}%. Please plug in your charger."
    fi

    # 4. Handle Full Battery (If charging and almost full)
    if [[ "$BATTERY_STATE" == "Charging" && "$BATTERY_PERCENT" -ge 98 ]]; then
        notify-send -u normal -a "Battery Monitor" -t 5000 \
            "Battery Full!" "Battery is at ${BATTERY_PERCENT}%. You can unplug your charger now."
    fi

    # 5. Wait 5 minutes (300 seconds) before checking again to save power.
    sleep 300
done
