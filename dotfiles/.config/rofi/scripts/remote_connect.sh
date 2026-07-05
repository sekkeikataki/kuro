#!/usr/bin/env bash
# ==============================================================================
# Script: remote_connect.sh
# Purpose: Rofi menu to use another PC on your network:
#          - Discovers machines automatically via mDNS (avahi)
#          - Open Terminal: SSH session (also how an AI assistant like
#            Claude Code can run commands on the other machine)
#          - View Screen: starts wayvnc on the remote PC and views it through
#            an SSH tunnel - nothing is exposed on the network.
# Dependencies: openssh, avahi (discovery), wayvnc + tigervnc (screen view)
# Note: 'View Screen' needs passwordless SSH keys (ssh-copy-id) and these
#       dotfiles installed on the other PC.
# ==============================================================================

THEME="$HOME/.config/rofi/config.rasi"
REMOTE_SCRIPT=".config/hypr/scripts/remote_share.sh"

# Discover other SSH-capable machines on the LAN via mDNS
discover_hosts() {
    command -v avahi-browse >/dev/null 2>&1 || return 0
    avahi-browse -t -r -p _ssh._tcp 2>/dev/null | \
        awk -F';' '/^=/ && $3 == "IPv4" {print $7}' | \
        grep -v "^$(hostname).local$" | sort -u
}

HOSTS=$(discover_hosts)
options="󰖟  Enter host manually"
if [[ -n "$HOSTS" ]]; then
    options="$(sed 's/^/󰢹  /' <<< "$HOSTS")
$options"
fi

chosen=$(rofi -dmenu -i -p "󰢹  Remote PC" -theme "$THEME" <<< "$options")
[[ -z "$chosen" ]] && exit 0

if [[ "$chosen" == *"manually"* ]]; then
    target=$(rofi -dmenu -p "user@host" -theme "$THEME")
else
    # Discovered hosts assume the same username on both machines
    target="$USER@$(sed -E 's/^[^ ]+ +//' <<< "$chosen")"
fi
[[ -z "$target" || "$target" == "$USER@" ]] && exit 0

action=$(printf '%s\n' "  Open Terminal (SSH)" "󰺵  Stream Desktop (Moonlight, low latency)" "󰍹  View Screen (VNC over SSH)" | \
    rofi -dmenu -i -p "$target" -theme "$THEME")
[[ -z "$action" ]] && exit 0

case "$action" in
    *Terminal*)
        alacritty -T "SSH: $target" -e ssh "$target" &
        ;;
    *Stream*)
        # Parsec-style streaming: Sunshine host + Moonlight client.
        # Hardware-encoded, 60+ fps, with audio and gamepad support.
        if ! command -v moonlight >/dev/null 2>&1; then
            notify-send -u critical -a "Remote PC" "moonlight-qt is not installed."
            exit 1
        fi
        host_only="${target#*@}"
        # Make sure the Sunshine host is running on the other PC (needs SSH
        # keys; harmless if it fails - the host may already be running).
        ssh -o BatchMode=yes -o ConnectTimeout=5 "$target" \
            "systemctl --user start sunshine" 2>/dev/null
        notify-send -a "Remote PC" -t 4000 -i network-workgroup \
            "Streaming from $host_only..." "Starting Moonlight."
        if ! moonlight stream "$host_only" "Desktop" 2>/dev/null; then
            notify-send -a "Remote PC" -t 8000 \
                "Pairing needed" "First time with this PC: pair it in the Moonlight window (enter the PIN at https://$host_only:47990 on the other machine)."
            moonlight &
        fi
        ;;
    *Screen*)
        if ! command -v vncviewer >/dev/null 2>&1; then
            notify-send -u critical -a "Remote PC" "tigervnc (vncviewer) is not installed."
            exit 1
        fi
        # Random local port to avoid clashes with a local VNC server
        PORT=$(( 5901 + RANDOM % 99 ))
        notify-send -a "Remote PC" -t 4000 -i network-workgroup \
            "Connecting to $target..." "Starting the remote screen server."
        # BatchMode: fail fast instead of hanging on a password prompt we
        # cannot show - key-based auth is required for this action.
        if ssh -f -o BatchMode=yes -o ConnectTimeout=5 -o ExitOnForwardFailure=yes \
               -L "$PORT:localhost:5900" "$target" "$REMOTE_SCRIPT serve 5900"; then
            sleep 2
            vncviewer "localhost::$PORT"
            # Viewer closed: stop the remote server (this also closes the tunnel)
            ssh -o BatchMode=yes -o ConnectTimeout=5 "$target" "$REMOTE_SCRIPT stop" 2>/dev/null
        else
            notify-send -u critical -a "Remote PC" -t 8000 \
                "Connection failed" "Check that SSH keys are set up (ssh-copy-id $target) and these dotfiles are installed on the remote PC."
        fi
        ;;
esac

exit 0
