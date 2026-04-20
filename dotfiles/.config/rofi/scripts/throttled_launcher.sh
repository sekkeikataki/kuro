#!/bin/bash

# Throttled App Launcher
# Uses trickle to limit bandwidth on demand

# 1. Select the Application
app=$(rofi -dmenu -i -p "󰀂  Select App to Throttle" -theme ~/.config/rofi/config.rasi)

[ -z "$app" ] && exit

# 2. Select the Speed Profile
profiles="󰛶  Slow (100 KB/s)\n󰛶  Medium (500 KB/s)\n󰛶  Fast (1 MB/s)\n󰛶  Custom Limit"
profile=$(echo -e "$profiles" | rofi -dmenu -i -p "󰊖  Speed Limit" -theme-str 'window {width: 400px;}')

[ -z "$profile" ] && exit

# 3. Parse limits
case "$profile" in
    *"Slow"*)   down=100; up=50 ;;
    *"Medium"*) down=500; up=100 ;;
    *"Fast"*)   down=1000; up=200 ;;
    *"Custom"*) 
        down=$(rofi -dmenu -p "Download Limit (KB/s)" -theme-str 'window {width: 200px;}')
        up=$(rofi -dmenu -p "Upload Limit (KB/s)" -theme-str 'window {width: 200px;}')
        ;;
esac

# 4. Launch with trickle
if [[ -n "$down" && -n "$up" ]]; then
    notify-send "Launching Throttled" "App: $app\nDown: ${down}KB/s | Up: ${up}KB/s" -i network-transmit
    trickle -d "$down" -u "$up" "$app" &
fi
