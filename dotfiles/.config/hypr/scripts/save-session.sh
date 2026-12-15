#!/usr/bin/env bash
# ==============================================================================
# Script: save-session.sh
# Purpose: Snapshot open windows (app + workspace) so restore-session.sh can
#          reopen them on their original workspaces after reboot. Called by the
#          systemd user service session-save.service at shutdown/logout.
# Dependencies: hyprctl, python3
# Usage: ./save-session.sh
# ==============================================================================

STATE_FILE="$HOME/.config/hypr/session-restore.json"
TMP_RAW="$(mktemp)"
TMP_OUT="${STATE_FILE}.tmp.$$"

mkdir -p "$(dirname "$STATE_FILE")"

# If Hyprland is already gone (crash/kill), keep the previous snapshot.
if ! hyprctl clients -j > "$TMP_RAW" 2>/dev/null; then
    rm -f "$TMP_RAW"
    exit 0
fi

python3 - "$TMP_RAW" "$TMP_OUT" <<'EOF'
import json, sys, os, shutil

raw_path, out_path = sys.argv[1], sys.argv[2]
try:
    clients = json.load(open(raw_path))
except Exception:
    sys.exit(0)  # keep old snapshot

SKIP_CLASSES = {"", "hyprland"}
entries, seen = [], set()

for c in clients:
    ws = c.get("workspace", {}).get("id", 0)
    cls = c.get("class") or ""
    pid = c.get("pid", 0)
    # Skip special/scratchpad workspaces (-99...), windows without class/pid
    if ws <= 0 or pid <= 0 or cls.lower() in SKIP_CLASSES:
        continue
    try:
        cmd = open(f"/proc/{pid}/cmdline", "rb").read().replace(b"\0", b" ").strip().decode()
    except Exception:
        continue
    if not cmd:
        continue
    # AppImages report their FUSE mount path (/tmp/.mount_*) which is gone
    # after reboot. Fall back to a launcher in PATH named like the window class.
    first = cmd.split()[0]
    if "/" in first and (first.startswith("/tmp/") or not os.path.exists(first)):
        if first.startswith("/tmp/") or not os.path.exists(cmd):  # full-line path (may contain spaces) is fine
            for cand in (cls.lower(), cls.split(".")[-1].lower()):
                path = shutil.which(cand)
                if path:
                    cmd = path
                    break
    key = (ws, cmd)
    if key in seen:
        continue
    seen.add(key)
    entries.append({"workspace": ws, "class": cls, "cmd": cmd})

entries = entries[:30]
with open(out_path, "w") as f:
    json.dump(entries, f, indent=2)
EOF

# Only replace the snapshot if the parse produced a file (guards against
# Hyprland dying mid-save and wiping the previous good snapshot).
if [ -s "$TMP_OUT" ]; then
    mv "$TMP_OUT" "$STATE_FILE"
else
    rm -f "$TMP_OUT"
fi
rm -f "$TMP_RAW"
exit 0
