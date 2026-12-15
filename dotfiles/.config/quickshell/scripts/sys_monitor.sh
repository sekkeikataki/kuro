#!/usr/bin/env bash
# ==============================================================================
# File: sys_monitor.sh
# Purpose: Outputs CPU, memory, GPU and temperature metrics as a JSON stream.
# ==============================================================================
prev_cpu_active=0
prev_cpu_total=0

# Select AMD GPU with largest VRAM (picks dGPU like RX 6700 XT on desktop, falls back cleanly to iGPU on Yoga 7 laptop).
DGPU_CARD=""
BEST_VRAM=-1
for card_dir in /sys/class/drm/card[0-9]; do
    if [ -f "$card_dir/device/gpu_busy_percent" ]; then
        vram=0
        [ -r "$card_dir/device/mem_info_vram_total" ] && read -r vram < "$card_dir/device/mem_info_vram_total" 2>/dev/null || vram=0
        if [ "$vram" -gt "$BEST_VRAM" ]; then
            BEST_VRAM="$vram"
            DGPU_CARD="$card_dir"
        fi
    fi
done

DGPU_HWMON=""
if [ -n "$DGPU_CARD" ] && [ -d "$DGPU_CARD/device/hwmon" ]; then
    DGPU_HWMON=$(find "$DGPU_CARD/device/hwmon" -mindepth 1 -maxdepth 1 -name "hwmon*" -print -quit)
fi

USE_NVIDIA=0
if command -v nvidia-smi >/dev/null 2>&1 && nvidia-smi -L >/dev/null 2>&1; then
    USE_NVIDIA=1
fi

CPU_TEMP_FILE=""
for hwmon in /sys/class/hwmon/hwmon*; do
    if [ -r "$hwmon/name" ] && [ -r "$hwmon/temp1_input" ]; then
        read -r name < "$hwmon/name"
        if [ "$name" = "coretemp" ] || [ "$name" = "k10temp" ] || [ "$name" = "zenpower" ]; then
            CPU_TEMP_FILE="$hwmon/temp1_input"
            break
        fi
    fi
done

if [ -z "$CPU_TEMP_FILE" ]; then
    for temp_file in /sys/class/thermal/thermal_zone*/temp; do
        if [ -r "$temp_file" ]; then
            read -r temp_val < "$temp_file"
            if [ "$temp_val" -gt 0 ]; then
                CPU_TEMP_FILE="$temp_file"
                break
            fi
        fi
    done
fi

while true; do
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

    total_mem=1
    avail_mem=1
    while read -r name value unit; do
        case "$name" in
            MemTotal:) total_mem=$value ;;
            MemAvailable:) avail_mem=$value; break ;;
        esac
    done < /proc/meminfo

    used_mem=$((total_mem - avail_mem))
    mem_usage=$((100 * used_mem / total_mem))

    gpu_usage=0
    gpu_temp=0
    gpu_hotspot=0

    if (( USE_NVIDIA )); then
        read -r gpu_usage gpu_temp < <(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null | tr -d '\n' | tr ',' ' ')
    elif [ -n "$DGPU_CARD" ]; then
        read -r gpu_usage < "$DGPU_CARD/device/gpu_busy_percent" 2>/dev/null || gpu_usage=0

        if [ -n "$DGPU_HWMON" ]; then
            if [ -r "$DGPU_HWMON/temp1_input" ]; then
                read -r temp_val < "$DGPU_HWMON/temp1_input" || temp_val=0
                gpu_temp=$((temp_val / 1000))
            fi
            if [ -r "$DGPU_HWMON/temp2_input" ]; then
                read -r temp_val < "$DGPU_HWMON/temp2_input" || temp_val=0
                gpu_hotspot=$((temp_val / 1000))
            fi
        fi
    fi

    cpu_temp=0
    if [ -n "$CPU_TEMP_FILE" ]; then
        read -r temp_val < "$CPU_TEMP_FILE" 2>/dev/null || temp_val=0
        cpu_temp=$((temp_val / 1000))
    fi

    printf '{"cpu":%d,"ram":%d,"cpu_temp":%d,"gpu":%d,"gpu_temp":%d,"gpu_hotspot":%d}\n' "$cpu_usage" "$mem_usage" "$cpu_temp" "$gpu_usage" "$gpu_temp" "$gpu_hotspot"

    sleep 2
done
