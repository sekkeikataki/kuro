#!/usr/bin/env bash
# ==============================================================================
# File: sys_monitor.sh
# Purpose: Outputs CPU, Memory, Disk, Network and Temp metrics in high-efficiency JSON stream.
# ==============================================================================
prev_cpu_active=0
prev_cpu_total=0

# ── Detect discrete AMD GPU (card with most connectors, or card1 fallback) ──
DGPU_CARD=""
for card_dir in /sys/class/drm/card[0-9]; do
    if [ -f "$card_dir/device/gpu_busy_percent" ]; then
        # Prefer card1 (discrete) over card0 (integrated) for dual-GPU setups
        DGPU_CARD="$card_dir"
    fi
done

# Find the hwmon dir for the discrete GPU
DGPU_HWMON=""
if [ -n "$DGPU_CARD" ] && [ -d "$DGPU_CARD/device/hwmon" ]; then
    DGPU_HWMON=$(find "$DGPU_CARD/device/hwmon" -mindepth 1 -maxdepth 1 -name "hwmon*" -print -quit)
fi

while true; do
    # CPU usage calculation using /proc/stat
    read -r cpu user nice system idle iowait irq softirq steal guest guest_nice < /proc/stat
    cpu_active=$((user + nice + system + irq + softirq + steal))
    cpu_total=$((cpu_active + idle + iowait))
    
    if [ "$prev_cpu_total" -gt 0 ]; then
        diff_active=$((cpu_active - prev_cpu_active))
        diff_total=$((cpu_total - prev_cpu_total))
        if [ "$diff_total" -gt 0 ]; then
            cpu_usage=$((100 * diff_active / diff_total))
        else
            cpu_usage=0
        fi
    else
        cpu_usage=0
    fi
    
    prev_cpu_active=$cpu_active
    prev_cpu_total=$cpu_total
    
    # RAM calculation using /proc/meminfo
    total_mem=1
    avail_mem=1
    while read -r name value unit; do
        case "$name" in
            MemTotal:) total_mem=$value ;;
            MemAvailable:) avail_mem=$value ;;
        esac
    done < /proc/meminfo
    
    used_mem=$((total_mem - avail_mem))
    mem_usage=$((100 * used_mem / total_mem))
    
    # GPU utilization & Temp — AMD discrete GPU via sysfs
    gpu_usage=0
    gpu_temp=0
    gpu_hotspot=0

    if command -v nvidia-smi &> /dev/null && nvidia-smi -L &> /dev/null 2>&1; then
        read -r gpu_usage gpu_temp < <(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null | tr -d '\n' | tr ',' ' ')
    elif [ -n "$DGPU_CARD" ]; then
        # AMD GPU utilization
        gpu_usage=$(cat "$DGPU_CARD/device/gpu_busy_percent" 2>/dev/null || echo 0)

        if [ -n "$DGPU_HWMON" ]; then
            # temp1 = edge (main GPU temp)
            if [ -f "$DGPU_HWMON/temp1_input" ]; then
                gpu_temp=$(( $(cat "$DGPU_HWMON/temp1_input") / 1000 ))
            fi
            # temp2 = junction / hotspot
            if [ -f "$DGPU_HWMON/temp2_input" ]; then
                gpu_hotspot=$(( $(cat "$DGPU_HWMON/temp2_input") / 1000 ))
            fi
        fi
    fi
    
    # CPU Temp
    cpu_temp=0
    # Try hwmon sensors directly (Intel/AMD)
    for hwmon in /sys/class/hwmon/hwmon*; do
        if [ -f "$hwmon/name" ]; then
            name=$(cat "$hwmon/name")
            if [ "$name" = "coretemp" ] || [ "$name" = "k10temp" ] || [ "$name" = "zenpower" ]; then
                if [ -f "$hwmon/temp1_input" ]; then
                    temp_val=$(cat "$hwmon/temp1_input")
                    cpu_temp=$((temp_val / 1000))
                    break
                fi
            fi
        fi
    done
    
    # Fallback to thermal_zone if hwmon wasn't found or returned 0
    if [ "$cpu_temp" -eq 0 ]; then
        for t_file in /sys/class/thermal/thermal_zone*/temp; do
            if [ -f "$t_file" ]; then
                temp_val=$(cat "$t_file")
                if [ "$temp_val" -gt 0 ]; then
                    cpu_temp=$((temp_val / 1000))
                    break
                fi
            fi
        done
    fi
    
    # Battery (first battery found; stays 0 on desktops without one)
    battery_pct=0
    battery_charging=0
    for bat in /sys/class/power_supply/BAT* /sys/class/power_supply/CMB*; do
        [ -e "$bat" ] || continue
        cap=$(cat "$bat/capacity" 2>/dev/null)
        st=$(cat "$bat/status" 2>/dev/null)
        [ -n "$cap" ] && battery_pct=$cap
        [ "$st" = "Charging" ] && battery_charging=1
        break
    done

    # JSON structure output
    printf '{"cpu":%d,"ram":%d,"cpu_temp":%d,"gpu":%d,"gpu_temp":%d,"gpu_hotspot":%d,"battery":%d,"battery_charging":%d}\n' "$cpu_usage" "$mem_usage" "$cpu_temp" "$gpu_usage" "$gpu_temp" "$gpu_hotspot" "$battery_pct" "$battery_charging"
    
    sleep 1
done
