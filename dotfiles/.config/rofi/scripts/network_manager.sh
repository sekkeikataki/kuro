#!/bin/bash

# Rofi Network Manager
# Debugging variant: Force terminal to stay open

# Get the list of Wi-Fi networks.
# Icon 󰤨 = open network, 󰤪 = secured. SSIDs may contain spaces, so we
# keep the whole SSID column intact instead of splitting on words.
wifi_list=$(nmcli --fields "SECURITY,SSID" device wifi list | sed 1d | \
    awk -F'  +' 'NF >= 2 && $2 != "" && $2 != "--" {
        icon = ($1 == "--") ? "󰤨" : "󰤪"
        print icon " " $2
    }' | sort -u)

# Options
options="󰖩  Toggle Wi-Fi\n󰀂  Network Settings\n$wifi_list"

# Show the menu
chosen=$(echo -e "$options" | grep -v '^[[:space:]]*$' | rofi -dmenu -i -p "󰈀" -theme ~/.config/rofi/network.rasi)

# Handle the selection
if [ -n "$chosen" ]; then
    if [[ "$chosen" == *"Toggle Wi-Fi"* ]]; then
        if nmcli radio wifi | grep -q "enabled"; then
            nmcli radio wifi off
        else
            nmcli radio wifi on
        fi
    elif [[ "$chosen" == *"Network Settings"* ]]; then
        alacritty -T "Network Manager" -e nmtui &
    elif [[ "$chosen" == *"󰤨"* || "$chosen" == *"󰤪"* ]]; then
        # Strip only the leading icon so SSIDs with spaces stay intact
        ssid=$(echo "$chosen" | sed -E 's/^[^ ]+ //')
        if [[ "$chosen" == *"󰤪"* ]]; then
            pass=$(rofi -dmenu -p "󰷦" -password -theme ~/.config/rofi/network.rasi)
            [ -n "$pass" ] && nmcli device wifi connect "$ssid" password "$pass"
        else
            nmcli device wifi connect "$ssid"
        fi
    fi
fi
