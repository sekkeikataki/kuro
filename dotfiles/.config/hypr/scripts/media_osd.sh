#!/usr/bin/env bash
# ==============================================================================
# Script: media_osd.sh
# Purpose: Volume & brightness key handler.
#          Volume changes are automatically displayed by Quickshell's native
#          PipeWire MediaOSD; brightness pushes directly to Quickshell IPC OSD.
# ==============================================================================

ACTION="${1:-}"

case "$ACTION" in
    volume_up)
        pamixer -i 5
        ;;
    volume_down)
        pamixer -d 5
        ;;
    volume_mute)
        pamixer -t
        ;;
    bright_up)
        brightnessctl set 5%+ >/dev/null
        BRIGHT=$(brightnessctl info | grep -oP '(?<=\()\d+(?=%\))' | head -n 1)
        VAL=$(awk "BEGIN { printf \"%.2f\", ${BRIGHT:-50} / 100 }")
        quickshell ipc call shell showOsd "󰃠" "Brightness" "$VAL" false >/dev/null 2>&1 || true
        ;;
    bright_down)
        brightnessctl set 5%- >/dev/null
        BRIGHT=$(brightnessctl info | grep -oP '(?<=\()\d+(?=%\))' | head -n 1)
        VAL=$(awk "BEGIN { printf \"%.2f\", ${BRIGHT:-50} / 100 }")
        quickshell ipc call shell showOsd "󰃞" "Brightness" "$VAL" false >/dev/null 2>&1 || true
        ;;
    *)
        echo "Usage: $0 {volume_up|volume_down|volume_mute|bright_up|bright_down}"
        exit 1
        ;;
esac
