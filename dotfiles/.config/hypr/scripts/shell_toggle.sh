#!/usr/bin/env bash
# ==============================================================================
# File: shell_toggle.sh
# Purpose: Toggle between Quickshell and legacy Waybar/Swaync desktop environments.
#          Modifies Hyprland startup services and keybindings safely.
# ==============================================================================
set -Eeuo pipefail
shopt -s inherit_errexit 2>/dev/null || true

HYPR_CONF="$HOME/.config/hypr/hyprland.lua"
SCRIPT_NAME=$(basename "$0")

log_info() {
    printf "[INFO] %s\n" "$*" >&2
}

log_error() {
    printf "[ERROR] %s\n" "$*" >&2
}

show_usage() {
    cat <<EOF
Usage: $SCRIPT_NAME [quickshell|waybar]

Commands:
  quickshell   Switch active status bar & notification daemon to Quickshell
  waybar       Switch active status bar & notification daemon to Waybar/Swaync

Options:
  -h, --help   Show this help message and exit
EOF
}

if [[ $# -ne 1 ]]; then
    show_usage
    exit 1
fi

case "$1" in
    -h|--help)
        show_usage
        exit 0
        ;;
    quickshell)
        log_info "Switching system shell to: Quickshell..."
        
        # 1. Update hyprland.lua startup section (Lua '--' comments)
        if [[ -f "$HYPR_CONF" ]]; then
            # Comment out waybar/swaync and uncomment quickshell
            sed -i 's/^\(\s*\)hl\.exec_cmd("waybar")/\1-- hl.exec_cmd("waybar")/g' "$HYPR_CONF"
            sed -i 's/^\(\s*\)hl\.exec_cmd("swaync")/\1-- hl.exec_cmd("swaync")/g' "$HYPR_CONF"
            sed -i 's/^\(\s*\)--\s*hl\.exec_cmd("quickshell")/\1hl.exec_cmd("quickshell")/g' "$HYPR_CONF"

            # Uncomment quickshell keybinds, comment out legacy/rofi ones where appropriate
            for key in D N C X Escape; do
                sed -i "s|^\(\s*\)--\s*\(hl\.bind(mainMod \.\. \" + ${key}\",\s*hl\.dsp\.exec_cmd(\"quickshell\)|\1\2|g" "$HYPR_CONF"
            done
        fi
        
        # 2. Stop waybar and swaync daemons
        log_info "Stopping legacy Waybar and SwayNC..."
        pkill -x waybar || true
        pkill -x swaync || true
        systemctl --user stop swaync || true
        
        # 3. Start quickshell
        log_info "Starting Quickshell..."
        pkill -x quickshell || true
        quickshell -d -p "$HOME/.config/quickshell/shell.qml"
        
        log_info "Quickshell activated successfully!"
        ;;
        
    waybar)
        log_info "Switching system shell to: Waybar / Swaync..."
        
        # 1. Update hyprland.lua startup section (Lua '--' comments)
        if [[ -f "$HYPR_CONF" ]]; then
            # Uncomment waybar/swaync and comment out quickshell
            sed -i 's/^\(\s*\)--\s*hl\.exec_cmd("waybar")/\1hl.exec_cmd("waybar")/g' "$HYPR_CONF"
            sed -i 's/^\(\s*\)--\s*hl\.exec_cmd("swaync")/\1hl.exec_cmd("swaync")/g' "$HYPR_CONF"
            sed -i 's/^\(\s*\)hl\.exec_cmd("quickshell")/\1-- hl.exec_cmd("quickshell")/g' "$HYPR_CONF"

            # Comment out quickshell keybinds
            for key in D N C X Escape; do
                sed -i "s|^\(\s*\)\(hl\.bind(mainMod \.\. \" + ${key}\",\s*hl\.dsp\.exec_cmd(\"quickshell\)|\1-- \2|g" "$HYPR_CONF"
            done
        fi
        
        # 2. Stop quickshell daemon
        log_info "Stopping Quickshell..."
        pkill -x quickshell || true
        
        # 3. Start waybar and swaync
        log_info "Starting Waybar and SwayNC..."
        waybar &
        systemctl --user start swaync || swaync &
        
        log_info "Waybar / Swaync activated successfully!"
        ;;
        
    *)
        log_error "Unknown command: $1"
        show_usage
        exit 1
        ;;
esac
