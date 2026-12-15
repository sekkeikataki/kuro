#!/usr/bin/env bash
# ==============================================================================
# Script: hints_popup.sh
# Purpose: Displays a Rofi popup with keybind hints, generated LIVE from
#          hyprland.lua so it never goes stale. Every hl.bind with a trailing
#          '-- comment' in the config shows up here automatically.
# Dependencies: rofi-wayland, python3
# ==============================================================================

CONF="$HOME/.config/hypr/hyprland.lua"

# Active hl.bind lines only (skip '--'-commented ones), with a trailing comment.
grep -E '^[[:space:]]*hl\.bind\(' "$CONF" | grep -E '\)[[:space:]]*--' | \
    python3 -c '
import re, sys

for line in sys.stdin:
    line = line.rstrip("\n")
    m = re.match(r"^\s*hl\.bind\(\s*(.*?)\s*,", line)
    if not m:
        continue
    expr = m.group(1)
    desc = re.sub(r"^.*\)\s*--\s*", "", line)

    mainmod = "mainMod" in expr
    strs = re.findall(r"\"([^\"]*)\"", expr)
    parts = [p.strip() for p in " ".join(strs).split("+") if p.strip()]
    combo = " + ".join(parts)
    if mainmod:
        combo = ("SUPER + " + combo) if combo else "SUPER"

    print(f"{combo:<24} : {desc}")
' | \
    rofi -dmenu -i -p "Hints & Keybinds" \
        -theme-str 'window {width: 700px;} listview {lines: 15;}'
