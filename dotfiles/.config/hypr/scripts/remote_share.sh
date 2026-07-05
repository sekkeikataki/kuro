#!/usr/bin/env bash
# ==============================================================================
# Script: remote_share.sh
# Purpose: Screen sharing server (wayvnc) for the multi-PC interconnect.
# Modes:
#   serve [port] - Foreground server on 127.0.0.1 (reachable only through an
#                  SSH tunnel; this is what remote_connect.sh starts on the
#                  other PC). Works over headless SSH: finds the Wayland
#                  socket itself.
#   toggle       - Quick LAN share on port 5900 for viewers on your network.
#                  UNAUTHENTICATED - a loud warning is shown while active.
#   stop         - Stop any running server.
# Dependencies: wayvnc
# ==============================================================================

# When invoked over SSH there is no Wayland environment, so locate the
# compositor socket manually.
find_wayland_env() {
    XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    export XDG_RUNTIME_DIR
    if [[ -z "${WAYLAND_DISPLAY:-}" ]]; then
        for sock in "$XDG_RUNTIME_DIR"/wayland-*; do
            [[ "$sock" == *.lock ]] && continue
            if [[ -S "$sock" ]]; then
                WAYLAND_DISPLAY=$(basename "$sock")
                export WAYLAND_DISPLAY
                break
            fi
        done
    fi
    [[ -n "${WAYLAND_DISPLAY:-}" ]]
}

require_wayvnc() {
    if ! command -v wayvnc >/dev/null 2>&1; then
        command -v notify-send >/dev/null 2>&1 && \
            notify-send -u critical -a "Screen Sharing" "wayvnc is not installed."
        echo "wayvnc is not installed." >&2
        exit 1
    fi
}

case "$1" in
    serve)
        require_wayvnc
        find_wayland_env || { echo "No Wayland session found." >&2; exit 1; }
        pkill -x wayvnc 2>/dev/null
        # Foreground on loopback only: the SSH tunnel is the only way in,
        # and the tunnel closes when this process is stopped.
        exec wayvnc 127.0.0.1 "${2:-5900}"
        ;;
    toggle)
        if pgrep -x wayvnc >/dev/null; then
            pkill -x wayvnc
            notify-send -a "Screen Sharing" -t 4000 -i network-workgroup \
                "Screen Sharing Off" "The VNC server has been stopped."
        else
            require_wayvnc
            find_wayland_env || exit 1
            IP=$(ip -4 route get 1 2>/dev/null | awk '{print $7; exit}')
            wayvnc 0.0.0.0 5900 >/dev/null 2>&1 &
            notify-send -u critical -a "Screen Sharing" -i network-workgroup \
                "Screen Sharing ON - No Password!" \
                "Anyone on your network can view and control this PC at ${IP:-this-pc}:5900. Toggle off with SUPER+SHIFT+R when done."
        fi
        ;;
    stop)
        pkill -x wayvnc 2>/dev/null
        ;;
    *)
        echo "Usage: $0 {serve [port]|toggle|stop}"
        exit 1
        ;;
esac

exit 0
