#!/usr/bin/env bash
# ==============================================================================
# Script: disk_temp_monitor.sh
# Purpose: Checks for critical CPU temperatures or low disk space.
#          Designed to be triggered by a systemd timer or cron, but can run standalone.
# Dependencies: libnotify (notify-send), lm_sensors (sensors), df
# ==============================================================================

# Thresholds
TEMP_CRITICAL=85 # Degrees Celsius
DISK_CRITICAL=90 # Percentage

# 1. Temperature Check (specifically targeting AMD k10temp or similar)
# We extract the Tctl or edge temperature. Fallback to generic hwmon if k10temp isn't found.
# Skipped silently if lm_sensors isn't installed.
CURRENT_TEMP=""
if command -v sensors &> /dev/null; then
    CURRENT_TEMP=$(sensors | grep -E '(Tctl|edge|temp1):' | awk '{print $2}' | sed 's/+//;s/°C//' | head -n 1 | cut -d. -f1)
fi

if [[ -n "$CURRENT_TEMP" && "$CURRENT_TEMP" -ge "$TEMP_CRITICAL" ]]; then
    notify-send -u critical -a "Temp Monitor" -t 10000 \
        "Critical Temperature!" "CPU temp is at ${CURRENT_TEMP}°C. Threshold is ${TEMP_CRITICAL}°C."
fi

# 2. Disk Space Check (Checking root partition /)
CURRENT_DISK_USE=$(df --output=pcent / | tail -n 1 | tr -dc '0-9')

if [[ -n "$CURRENT_DISK_USE" && "$CURRENT_DISK_USE" -ge "$DISK_CRITICAL" ]]; then
    notify-send -u critical -a "Disk Monitor" -t 10000 \
        "Low Disk Space!" "Root partition is ${CURRENT_DISK_USE}% full."
fi

exit 0
