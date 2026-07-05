#!/usr/bin/env bash
# ==============================================================================
# Script: media_osd.sh
# Purpose: Custom visual popups for brightness and volume control.
#          To be mapped to media keys in hyprland.conf.
# Dependencies: pamixer (volume), brightnessctl (brightness), libnotify (notify-send)
# Usage: ./media_osd.sh [volume_up|volume_down|volume_mute|bright_up|bright_down]
# ==============================================================================

# Notifications use the x-canonical-private-synchronous hint below so they
# overwrite each other instead of stacking.
ACTION=$1

case "$ACTION" in
    volume_up)
        pamixer -i 5
        VOL=$(pamixer --get-volume)
        notify-send -h string:x-canonical-private-synchronous:sys-notify -u low -i audio-volume-high -a "System" "Volume" "Level: ${VOL}%"
        ;;
    volume_down)
        pamixer -d 5
        VOL=$(pamixer --get-volume)
        notify-send -h string:x-canonical-private-synchronous:sys-notify -u low -i audio-volume-low -a "System" "Volume" "Level: ${VOL}%"
        ;;
    volume_mute)
        pamixer -t
        MUTED=$(pamixer --get-mute)
        if [[ "$MUTED" == "true" ]]; then
            notify-send -h string:x-canonical-private-synchronous:sys-notify -u low -i audio-volume-muted -a "System" "Volume" "Muted"
        else
            VOL=$(pamixer --get-volume)
            notify-send -h string:x-canonical-private-synchronous:sys-notify -u low -i audio-volume-high -a "System" "Volume" "Level: ${VOL}%"
        fi
        ;;
    bright_up)
        brightnessctl set 5%+
        BRIGHT=$(brightnessctl info | grep -oP '(?<=\()\d+(?=%\))')
        notify-send -h string:x-canonical-private-synchronous:sys-notify -u low -i display-brightness -a "System" "Brightness" "Level: ${BRIGHT}%"
        ;;
    bright_down)
        brightnessctl set 5%-
        BRIGHT=$(brightnessctl info | grep -oP '(?<=\()\d+(?=%\))')
        notify-send -h string:x-canonical-private-synchronous:sys-notify -u low -i display-brightness -a "System" "Brightness" "Level: ${BRIGHT}%"
        ;;
    *)
        echo "Usage: $0 {volume_up|volume_down|volume_mute|bright_up|bright_down}"
        exit 1
        ;;
esac

exit 0
