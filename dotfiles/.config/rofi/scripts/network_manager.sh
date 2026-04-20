#!/bin/bash

# Rofi Network Manager
# Debugging variant: Force terminal to stay open

# Get the list of Wi-Fi networks
wifi_list=$(nmcli --fields "SECURITY,SSID" device wifi list | sed 1d | sed 's/^--/󰤨 /' | sed 's/^[A-Z]/󰤪 /' | awk -F'  +' '{print $1 " " $2}' | grep -v '^[[:space:]]*$' | uniq)

# Options
options="󰖩  Toggle Wi-Fi\n󰀂  Network Settings\n$wifi_list"

# Show the menu
chosen=$(echo -e "$options" | grep -v '^[[:space:]]*$' | rofi -dmenu -i -p "󰈀" -theme ~/.config/rofi/network.rasi)

# Handle the selection
if [ -n "$chosen" ]; then
    if [[ "$chosen" == *"Toggle Wi-Fi"* ]]; then
        nmcli radio wifi | grep -q "enabled" && nmcli radio wifi off || nmcli radio wifi on
    elif [[ "$chosen" == *"Network Settings"* ]]; then
        alacritty -T "Network Manager" -e nmtui &
    elif [[ "$chosen" == *"󰤨"* || "$chosen" == *"󰤪"* ]]; then
        ssid=$(echo "$chosen" | awk '{print $2}')
        if [[ "$chosen" == *"󰤪"* ]]; then
            pass=$(rofi -dmenu -p "󰷦" -password -theme ~/.config/rofi/network.rasi)
            [ -n "$pass" ] && nmcli device wifi connect "$ssid" password "$pass"
        else
            nmcli device wifi connect "$ssid"
        fi
    fi
fi
