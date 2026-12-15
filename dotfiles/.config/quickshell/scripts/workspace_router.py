#!/usr/bin/env python3
import json
from pathlib import Path
import subprocess
import sys

CONFIG = Path.home() / ".config/quickshell/workspace-monitors.json"


def load():
    try:
        data = json.loads(CONFIG.read_text())
        return {str(key): value for key, value in data.items()
                if str(key).isdigit() and 1 <= int(key) <= 10 and isinstance(value, str)}
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def monitors():
    output = subprocess.check_output(["hyprctl", "monitors", "-j"], text=True)
    return json.loads(output)


def save(assignments):
    CONFIG.write_text(json.dumps(assignments, indent=2, sort_keys=True) + "\n")


def focus(workspace, target):
    if target:
        lua = (f'(function() hl.dispatch(hl.dsp.focus({{ monitor = {json.dumps(target)} }})); '
               f'hl.dispatch(hl.dsp.focus({{ workspace = {workspace} }})) end)()')
    else:
        lua = f'hl.dispatch(hl.dsp.focus({{ workspace = {workspace} }}))'
    subprocess.run(["hyprctl", "eval", lua], check=True)


def main():
    command = sys.argv[1] if len(sys.argv) > 1 else "list"
    assignments = load()
    if command == "list":
        available = monitors()
        names = {monitor["name"] for monitor in available}
        assignments = {key: value for key, value in assignments.items() if value in names}
        print(json.dumps({"monitors": available, "assignments": assignments}))
    elif command == "route":
        workspace = int(sys.argv[2])
        if not 1 <= workspace <= 10:
            raise SystemExit("Workspace must be between 1 and 10")
        target = assignments.get(str(workspace), "")
        names = {monitor["name"] for monitor in monitors()}
        focus(workspace, target if target in names else "")
    elif command == "set":
        workspace = str(int(sys.argv[2]))
        target = sys.argv[3]
        if workspace not in {str(number) for number in range(1, 11)}:
            raise SystemExit("Workspace must be between 1 and 10")
        if target:
            if target not in {monitor["name"] for monitor in monitors()}:
                raise SystemExit(f"Unknown monitor: {target}")
            assignments[workspace] = target
        else:
            assignments.pop(workspace, None)
        save(assignments)
    elif command == "clear":
        save({})
    else:
        raise SystemExit("Usage: workspace_router.py [list|route ID|set ID MONITOR|clear]")


if __name__ == "__main__":
    main()
