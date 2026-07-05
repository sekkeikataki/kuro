#!/usr/bin/env bash
# ==============================================================================
# Script: battery_conservation.sh
# Purpose: Toggle Lenovo Battery Conservation Mode (caps charging at ~80%
#          to preserve battery health), like Lenovo Vantage on Windows.
#          Uses the ideapad_acpi kernel driver, which also covers Yoga models.
# Safety: Exits with a notice on hardware without this sysfs node (desktops,
#         non-Lenovo laptops).
# ==============================================================================

NODE=$(find /sys/bus/platform/drivers/ideapad_acpi -name conservation_mode 2>/dev/null | head -n 1)

if [[ -z "$NODE" ]]; then
    notify-send -u normal -a "Battery" \
        "Conservation Mode" "Not supported on this device."
    exit 0
fi

CURRENT=$(<"$NODE")
NEW=$((1 - CURRENT))

# Writing needs root: try directly (in case a udev rule allows it),
# then fall back to pkexec for a graphical password prompt.
if [[ -w "$NODE" ]]; then
    echo "$NEW" > "$NODE"
elif ! pkexec sh -c "echo $NEW > '$NODE'"; then
    notify-send -u critical -a "Battery" \
        "Conservation Mode" "Could not change setting (authorization failed)."
    exit 1
fi

if [[ "$NEW" -eq 1 ]]; then
    notify-send -a "Battery" -t 4000 -i battery-good \
        "Conservation Mode On" "Charging capped at ~80% to protect battery health."
else
    notify-send -a "Battery" -t 4000 -i battery-full-charged \
        "Conservation Mode Off" "Battery will charge to 100%."
fi

exit 0
