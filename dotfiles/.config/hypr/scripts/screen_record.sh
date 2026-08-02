#!/usr/bin/env bash
# ==============================================================================
# Script: screen_record.sh
# Purpose: Toggle screen recording with wf-recorder. Records the focused
#          monitor (or a selected region), with audio when a PipeWire/Pulse
#          sink is available. Recordings are saved to ~/Videos/Recordings.
# Dependencies: wf-recorder, jq (focused monitor), slurp (area mode)
# Usage: ./screen_record.sh {screen|area|stop|status}
#   screen - toggle recording of the focused monitor
#   area   - toggle recording of a selected region
#   stop   - stop any active recording
#   status - print a recording indicator (informational; quickshell reads
#            recording state directly, so the bar needs no signal)
# ==============================================================================

SAVE_DIR="$HOME/Videos/Recordings"

is_recording() { pgrep -x wf-recorder >/dev/null; }
# quickshell reads recording state directly, so the bar needs no refresh signal.
refresh_bar()  { :; }

stop_recording() {
    # SIGINT lets wf-recorder finalise (mux) the file cleanly.
    pkill -INT -x wf-recorder 2>/dev/null
    sleep 0.3
    refresh_bar
    notify-send -a "Screen Recording" -t 4000 -i media-record \
        "Recording Saved" "Saved to ~/Videos/Recordings."
}

start_recording() {
    if ! command -v wf-recorder >/dev/null 2>&1; then
        notify-send -u critical -a "Screen Recording" "wf-recorder is not installed."
        exit 1
    fi
    mkdir -p "$SAVE_DIR"
    local file geom output
    file="$SAVE_DIR/rec_$(date +'%Y-%m-%d_%H-%M-%S').mp4"

    # Record audio only if a sink actually exists, otherwise wf-recorder errors out.
    local audio=() audio_note=""
    if command -v pactl >/dev/null 2>&1 && pactl info >/dev/null 2>&1; then
        audio=(--audio)
        audio_note="With audio. "
    fi

    if [[ "$1" == "area" ]]; then
        command -v slurp >/dev/null 2>&1 || { notify-send -u critical -a "Screen Recording" "slurp is required for area recording."; exit 1; }
        geom=$(slurp) || exit 0
        [[ -z "$geom" ]] && exit 0
        wf-recorder "${audio[@]}" -g "$geom" -f "$file" >/dev/null 2>&1 &
    else
        # Focused monitor (falls back to wf-recorder's default output).
        if command -v jq >/dev/null 2>&1; then
            output=$(hyprctl monitors -j | jq -r '.[] | select(.focused==true) | .name' | head -n1)
        fi
        if [[ -n "$output" ]]; then
            wf-recorder "${audio[@]}" -o "$output" -f "$file" >/dev/null 2>&1 &
        else
            wf-recorder "${audio[@]}" -f "$file" >/dev/null 2>&1 &
        fi
    fi

    sleep 0.3
    if is_recording; then
        refresh_bar
        notify-send -a "Screen Recording" -t 3000 -i media-record \
            "Recording Started" "${audio_note}Press the same key again to stop."
    else
        notify-send -u critical -a "Screen Recording" "Could not start the recording."
    fi
}

case "${1:-}" in
    screen|area)
        if is_recording; then
            stop_recording          # same key toggles the recording off
        else
            start_recording "$1"
        fi
        ;;
    stop)
        is_recording && stop_recording
        ;;
    status)
        if is_recording; then
            printf '{"text":"  REC","class":"recording","tooltip":"Recording - click to stop"}\n'
        else
            printf '{"text":"","tooltip":""}\n'
        fi
        ;;
    *)
        echo "Usage: $0 {screen|area|stop|status}"
        exit 1
        ;;
esac

exit 0
