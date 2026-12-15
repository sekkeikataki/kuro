#!/usr/bin/env bash
# ==============================================================================
# Script: restore-session.sh
# Purpose: Reopen the apps saved by save-session.sh, each locked to the
#          workspace it was on. The "[workspace N silent]" exec rule is applied
#          BEFORE the window maps, so windows never flash/jump on the current
#          (main) workspace.
# Dependencies: hyprctl, python3
# Usage: ./restore-session.sh [--dry-run]
# ==============================================================================

STATE_FILE="$HOME/.config/hypr/session-restore.json"
DRY_RUN=0
[ "${1:-}" = "--dry-run" ] && DRY_RUN=1

[ -s "$STATE_FILE" ] || exit 0

# Wait (up to ~10s) for the Hyprland socket to be ready after login.
for _ in $(seq 1 40); do
    if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ] && \
       [ -S "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock" ]; then
        break
    fi
    sleep 0.25
done

# Give the shell/bar a moment to settle before the app flood.
sleep 2

python3 - "$STATE_FILE" "$DRY_RUN" <<'EOF'
import json, subprocess, sys, time, os

state_path, dry = sys.argv[1], sys.argv[2] == "1"
entries = json.load(open(state_path))

for e in entries:
    # Hyprland 0.57+: dispatch strings are Lua. "N silent" keeps windows from
    # flashing on the current workspace, same as the old [workspace N silent].
    cmd = e['cmd'].replace('\\', '\\\\').replace('"', '\\"')
    rule = f'hl.dsp.exec_cmd("{cmd}", {{ workspace = "{e["workspace"]} silent" }})'
    if dry:
        print(f"workspace {e['workspace']:>2}  <-  {e['cmd'][:100]}")
    else:
        # Detached: never block the script if one app hangs at launch.
        with open(os.devnull, "wb") as dn:
            subprocess.Popen(["hyprctl", "dispatch", rule],
                             stdout=dn, stderr=dn)
        # Small stagger so 15 apps don't hammer the disk/CPU at once.
        time.sleep(0.6)
EOF
