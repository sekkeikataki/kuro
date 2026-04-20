#!/usr/bin/env bash
# ==============================================================================
# Script: battery_monitor.sh
# Purpose: Idempotent battery monitoring daemon for Hyprland.
#          Sends notifications when the battery is critically low or fully charged.
# Dependencies: libnotify (notify-send), acpi
# ==============================================================================

# Ensure only one instance of this script is running
if pgrep -f "battery_monitor.sh" | grep -v $$ > /dev/null; then
    exit 0
fi

# Check if a system battery exists (BAT* or CMB*). 
# This prevents the script from running on desktops where only peripheral batteries might exist.
if ! ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && ! ls /sys/class/power_supply/CMB* >/dev/null 2>&1; then
    exit 0
fi

while true; do
    # Fetch battery status and percentage
    BATTERY_STATE=$(acpi -b | head -n 1 | grep -P -o '(Charging|Discharging|Full)')
    BATTERY_PERCENT=$(acpi -b | head -n 1 | grep -P -o '[0-9]+(?=%)')

    # If acpi doesn't return anything (e.g. desktop PC), exit the loop
    if [[ -z "$BATTERY_PERCENT" ]]; then
        if ! command -v acpi &> /dev/null; then
             notify-send -u critical "Battery Monitor" "acpi is not installed. Please install it."
        fi
        exit 0
    fi

    # Low battery warning (Discharging and <= 20%)
    if [[ "$BATTERY_STATE" == "Discharging" && "$BATTERY_PERCENT" -le 20 ]]; then
        notify-send -u critical -a "Battery Monitor" -t 5000 \
            "Low Battery!" "Battery is at ${BATTERY_PERCENT}%. Please plug in the charger."
    fi

    # Full battery warning (Charging and >= 98%)
    if [[ "$BATTERY_STATE" == "Charging" && "$BATTERY_PERCENT" -ge 98 ]]; then
        notify-send -u normal -a "Battery Monitor" -t 5000 \
            "Battery Full!" "Battery is at ${BATTERY_PERCENT}%. You can unplug the charger."
    fi

    # Check every 5 minutes
    sleep 300
done
