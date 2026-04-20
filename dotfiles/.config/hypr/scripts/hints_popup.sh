#!/usr/bin/env bash
# ==============================================================================
# Script: hints_popup.sh
# Purpose: Displays a Rofi popup containing beginner hints and keybinds.
#          Designed to replicate the JaKooLit hints system.
# Dependencies: rofi-wayland
# ==============================================================================

# Define the hints text
HINTS="Super + Enter : Terminal
Super + Q : Close Window
Super + Space : App Launcher
Super + W : Wallpaper Select
Super + Shift + K : Keybinds Search
Super + F : Fullscreen
Super + V : Clipboard Manager
Super + S : Screenshot (Screen)
Super + Shift + S : Screenshot (Area)
Super + H : Show this Hints popup
Super + Shift + Q : Power Menu (wlogout)"

# Pipe the hints into Rofi using a custom configuration/theme if available
echo -e "$HINTS" | rofi -dmenu \
    -i \
    -p "Hints & Keybinds" \
    -theme-str 'window {width: 400px;} listview {lines: 10;}'
