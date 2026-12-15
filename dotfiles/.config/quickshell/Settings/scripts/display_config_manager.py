#!/usr/bin/env python3
"""
display_config_manager.py - Display configuration backend manager for Quickshell / Hyprland.
Handles monitor listing, presets (extend, extend_swapped, mirror, single),
profile persistence, and updating the managed monitor block in
~/.config/hypr/hyprland.lua (Hyprland 0.57+ Lua config format).

Runtime changes are applied via `hyprctl eval 'hl.monitor({...})'` and made
persistent by rewriting the lines between the __MONITORS_BEGIN__/__MONITORS_END__
markers in hyprland.lua (Hyprland reloads the config automatically on save).
"""

import sys
import os
import json
import subprocess
from typing import List, Dict, Any

PROFILES_FILE = os.path.expanduser("~/.config/quickshell/display_profiles.json")
HYPR_LUA = os.path.expanduser("~/.config/hypr/hyprland.lua")
MONITORS_BEGIN = "-- __MONITORS_BEGIN__"
MONITORS_END = "-- __MONITORS_END__"


def lua_str(s: str) -> str:
    """Escape a python string for embedding in a Lua double-quoted string."""
    return s.replace("\\", "\\\\").replace('"', '\\"')


def run_cmd(cmd: List[str]) -> str:
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, check=True)
        return res.stdout
    except Exception:
        return ""


def monitor_lua(name: str, mode: str = "preferred", position: str = "auto",
                scale: str = "1", transform: int = 0, mirror: str = "",
                disabled: bool = False) -> str:
    """Build one hl.monitor({...}) Lua snippet."""
    fields = [f'output = "{lua_str(name)}"']
    if disabled:
        fields.append("disabled = true")
        return "hl.monitor({ " + ", ".join(fields) + " })"
    if mirror:
        fields.append(f'mode = "{lua_str(mode)}"')
        fields.append(f'position = "{lua_str(position)}"')
        fields.append(f'scale = {scale}')
        fields.append(f'mirror = "{lua_str(mirror)}"')
        return "hl.monitor({ " + ", ".join(fields) + " })"
    fields.append(f'mode = "{lua_str(mode)}"')
    fields.append(f'position = "{lua_str(position)}"')
    fields.append(f'scale = {scale}')
    if transform != 0:
        fields.append(f"transform = {transform}")
    return "hl.monitor({ " + ", ".join(fields) + " })"


def run_monitor_lua(snippet: str) -> bool:
    """Apply a monitor rule to the running compositor via hyprctl eval."""
    try:
        res = subprocess.run(["hyprctl", "eval", snippet],
                             check=False, capture_output=True, text=True)
        return res.returncode == 0 and "error" not in res.stdout.lower()
    except Exception:
        return False


def get_raw_monitors() -> List[Dict[str, Any]]:
    out = run_cmd(["hyprctl", "monitors", "all", "-j"])
    if not out.strip():
        return []
    try:
        data = json.loads(out)
        if isinstance(data, list):
            return data
    except Exception:
        pass
    return []


def format_rate(rate: Any) -> str:
    if rate is None:
        return "60"
    try:
        r_float = float(rate)
        if r_float <= 0:
            return "60"
        r_round = round(r_float)
        if abs(r_float - r_round) < 0.05:
            return str(r_round)
        return f"{r_float:.2f}".rstrip("0").rstrip(".")
    except (ValueError, TypeError):
        return "60"


def format_scale(scale: Any) -> str:
    if scale is None:
        return "1"
    try:
        s_float = float(scale)
        if s_float <= 0:
            return "1"
        if s_float.is_integer():
            return str(int(s_float))
        return f"{s_float:g}"
    except (ValueError, TypeError):
        return "1"


def clean_monitor(m: Dict[str, Any]) -> Dict[str, Any]:
    return {
        "id": m.get("id", 0),
        "name": m.get("name", ""),
        "description": m.get("description", ""),
        "width": int(m.get("width", 0)),
        "height": int(m.get("height", 0)),
        "refreshRate": float(m.get("refreshRate", 60.0)),
        "x": int(m.get("x", 0)),
        "y": int(m.get("y", 0)),
        "scale": float(m.get("scale", 1.0)),
        "transform": int(m.get("transform", 0)),
        "disabled": bool(m.get("disabled", False)),
        "mirrorOf": str(m.get("mirrorOf", "none")),
        "focused": bool(m.get("focused", False)),
    }


def load_profiles() -> List[Dict[str, Any]]:
    if not os.path.exists(PROFILES_FILE):
        return []
    try:
        with open(PROFILES_FILE, "r", encoding="utf-8") as f:
            data = json.load(f)
            if isinstance(data, list):
                return data
            elif isinstance(data, dict) and "profiles" in data and isinstance(data["profiles"], list):
                return data["profiles"]
    except Exception:
        pass
    return []


def save_profiles(profiles: List[Dict[str, Any]]) -> None:
    os.makedirs(os.path.dirname(PROFILES_FILE), exist_ok=True)
    with open(PROFILES_FILE, "w", encoding="utf-8") as f:
        json.dump(profiles, f, indent=2)


def save_monitor_block(snippets: List[str]) -> bool:
    """Rewrite the managed monitor block in hyprland.lua."""
    if not os.path.exists(HYPR_LUA):
        return False
    try:
        with open(HYPR_LUA, "r", encoding="utf-8") as f:
            lines = f.read().splitlines()
    except Exception:
        return False

    begin = end = None
    for i, line in enumerate(lines):
        if line.strip() == MONITORS_BEGIN:
            begin = i
        elif line.strip() == MONITORS_END:
            end = i
            break

    if begin is None or end is None or end <= begin:
        return False

    block = [
        "-- Machine-specific monitor rules. Generated/Updated by Quickshell",
        "-- Display Configuration Manager. Do not edit between the markers.",
    ] + snippets

    # Keep the generic fallback rule (any monitor without an explicit rule,
    # e.g. a laptop's eDP-1 panel when undocked) as the last rule.
    if not any('output = ""' in s for s in snippets):
        block.append('hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })')

    new_lines = lines[: begin + 1] + block + lines[end:]
    with open(HYPR_LUA, "w", encoding="utf-8") as f:
        f.write("\n".join(new_lines) + "\n")
    return True


def detect_active_preset(monitors: List[Dict[str, Any]]) -> str:
    active = [m for m in monitors if not m.get("disabled", False)]
    if not active:
        return "custom"

    # Check mirror
    for m in active:
        mirror_of = m.get("mirrorOf")
        if mirror_of and mirror_of not in ("none", ""):
            return "mirror"

    # Check single
    if len(active) == 1:
        return f"single_{active[0]['name']}"

    # Check side-by-side extend layouts
    std_order = sorted(active, key=lambda m: (m.get("id", 0), m.get("name", "")))
    swp_order = list(reversed(std_order))

    def matches_layout(order_list: List[Dict[str, Any]]) -> bool:
        curr_x = 0
        for m in order_list:
            if m.get("y", 0) != 0:
                return False
            if abs(m.get("x", 0) - curr_x) > 2:
                return False
            scale = m.get("scale", 1.0) or 1.0
            raw_w = m.get("height", 0) if m.get("transform", 0) in (1, 3) else m.get("width", 0)
            curr_x += int(round(raw_w / scale))
        return True

    if matches_layout(std_order):
        return "extend"
    if matches_layout(swp_order):
        return "extend_swapped"

    return "custom"


def handle_list() -> None:
    raw_monitors = get_raw_monitors()
    monitors = [clean_monitor(m) for m in raw_monitors]
    profiles = load_profiles()
    active_preset = detect_active_preset(monitors)

    result = {
        "monitors": monitors,
        "profiles": profiles,
        "active_preset": active_preset
    }
    print(json.dumps(result, indent=2))


def build_monitor_lua(m: Dict[str, Any], x: int = 0, y: int = 0) -> str:
    name = m.get("name", "")
    w = int(m.get("width", 0))
    h = int(m.get("height", 0))
    rate = format_rate(m.get("refreshRate", 60))
    res_str = f"{w}x{h}@{rate}" if w > 0 and h > 0 else "preferred"
    pos_str = f"{x}x{y}"
    scale_str = format_scale(m.get("scale", 1.0))
    transform = int(m.get("transform", 0))
    return monitor_lua(name, mode=res_str, position=pos_str, scale=scale_str, transform=transform)


def handle_apply_preset(preset_name: str, args: List[str]) -> None:
    raw_monitors = get_raw_monitors()
    monitors = [clean_monitor(m) for m in raw_monitors]
    monitors_by_name = {m["name"]: m for m in monitors}

    snippets: List[str] = []

    if preset_name in ("extend", "extend_swapped"):
        order_names: List[str] = []
        if args and preset_name == "extend":
            joined = ",".join(args)
            order_names = [n.strip() for n in joined.split(",") if n.strip()]

        if order_names:
            ordered_monitors = []
            for name in order_names:
                if name in monitors_by_name:
                    ordered_monitors.append(monitors_by_name[name])
                else:
                    ordered_monitors.append({
                        "name": name, "width": 0, "height": 0, "refreshRate": 60,
                        "scale": 1.0, "transform": 0, "disabled": False
                    })
        else:
            active = [m for m in monitors if not m.get("disabled", False)]
            if not active:
                active = list(monitors)
            std_order = sorted(active, key=lambda m: (m.get("id", 0), m.get("name", "")))
            if preset_name == "extend_swapped":
                ordered_monitors = list(reversed(std_order))
            else:
                ordered_monitors = std_order

        used_names = set()
        curr_x = 0
        for m in ordered_monitors:
            used_names.add(m["name"])
            snippets.append(build_monitor_lua(m, x=curr_x, y=0))

            scale = m.get("scale", 1.0) or 1.0
            raw_w = m.get("height", 0) if m.get("transform", 0) in (1, 3) else m.get("width", 0)
            if raw_w <= 0:
                raw_w = 1920
            curr_x += int(round(raw_w / scale))

        # Disable remaining connected monitors
        for m in monitors:
            if m["name"] not in used_names:
                snippets.append(monitor_lua(m["name"], disabled=True))

    elif preset_name == "mirror":
        primary_name = args[0] if len(args) > 0 else ""
        secondary_name = args[1] if len(args) > 1 else ""

        if not primary_name or not secondary_name:
            std_order = sorted(monitors, key=lambda m: (m.get("id", 0), m.get("name", "")))
            if not primary_name and std_order:
                primary_name = std_order[0]["name"]
            if not secondary_name:
                for m in std_order:
                    if m["name"] != primary_name:
                        secondary_name = m["name"]
                        break

        if not primary_name or not secondary_name:
            print(json.dumps({"status": "error", "message": "Mirror requires at least two monitors."}))
            sys.exit(1)

        primary_mon = monitors_by_name.get(primary_name, {"name": primary_name})
        secondary_mon = monitors_by_name.get(secondary_name, {"name": secondary_name})

        # Primary monitor
        p_w = primary_mon.get("width", 0)
        p_h = primary_mon.get("height", 0)
        p_rate = format_rate(primary_mon.get("refreshRate", 60))
        p_res = f"{p_w}x{p_h}@{p_rate}" if p_w > 0 and p_h > 0 else "preferred"
        p_scale = format_scale(primary_mon.get("scale", 1.0))
        snippets.append(monitor_lua(primary_name, mode=p_res, position="0x0", scale=p_scale))

        # Secondary monitor mirroring primary
        s_w = secondary_mon.get("width", 0)
        s_h = secondary_mon.get("height", 0)
        s_rate = format_rate(secondary_mon.get("refreshRate", 60))
        s_res = f"{s_w}x{s_h}@{s_rate}" if s_w > 0 and s_h > 0 else "preferred"
        snippets.append(monitor_lua(secondary_name, mode=s_res, position="0x0", scale="1", mirror=primary_name))

        # Disable all other monitors
        for m in monitors:
            if m["name"] not in (primary_name, secondary_name):
                snippets.append(monitor_lua(m["name"], disabled=True))

    elif preset_name == "single" or preset_name.startswith("single_"):
        if preset_name.startswith("single_"):
            target_name = preset_name[len("single_"):]
        else:
            if not args:
                print(json.dumps({"status": "error", "message": "Missing target monitor for single preset."}))
                sys.exit(1)
            target_name = args[0]

        snippets.append(monitor_lua(target_name, mode="preferred", position="0x0", scale="1"))

        for m in monitors:
            if m["name"] != target_name:
                snippets.append(monitor_lua(m["name"], disabled=True))

    else:
        print(json.dumps({"status": "error", "message": f"Unknown preset: {preset_name}"}))
        sys.exit(1)

    for snippet in snippets:
        run_monitor_lua(snippet)

    if not save_monitor_block(snippets):
        print(json.dumps({"status": "error", "message": f"Could not write monitor block to {HYPR_LUA} (markers missing?)"}))
        sys.exit(1)
    print(json.dumps({"status": "ok", "message": f"Applied preset {preset_name}"}))


def handle_save_profile(name: str) -> None:
    if not name.strip():
        print(json.dumps({"status": "error", "message": "Profile name cannot be empty."}))
        sys.exit(1)

    raw_monitors = get_raw_monitors()
    cleaned = [clean_monitor(m) for m in raw_monitors]

    profiles = load_profiles()
    updated = False
    for p in profiles:
        if p.get("name") == name:
            p["monitors"] = cleaned
            updated = True
            break
    if not updated:
        profiles.append({"name": name, "monitors": cleaned})

    save_profiles(profiles)
    print(json.dumps({"status": "ok", "message": f"Saved profile {name}"}))


def handle_apply_profile(name: str) -> None:
    if not name.strip():
        print(json.dumps({"status": "error", "message": "Profile name cannot be empty."}))
        sys.exit(1)

    profiles = load_profiles()
    profile = next((p for p in profiles if p.get("name") == name), None)
    if not profile:
        print(json.dumps({"status": "error", "message": f"Profile '{name}' not found."}))
        sys.exit(1)

    raw_monitors = get_raw_monitors()
    connected_names = {m.get("name") for m in raw_monitors if m.get("name")}

    snippets: List[str] = []
    profile_names = set()

    for m in profile.get("monitors", []):
        m_name = m.get("name", "")
        if not m_name:
            continue
        profile_names.add(m_name)

        if m.get("disabled", False):
            snippets.append(monitor_lua(m_name, disabled=True))
        elif m.get("mirrorOf") and m["mirrorOf"] not in ("none", ""):
            w = m.get("width", 0)
            h = m.get("height", 0)
            rate = format_rate(m.get("refreshRate", 60))
            res = f"{w}x{h}@{rate}" if w > 0 and h > 0 else "preferred"
            snippets.append(monitor_lua(m_name, mode=res, position="0x0", scale="1", mirror=m["mirrorOf"]))
        else:
            w = m.get("width", 0)
            h = m.get("height", 0)
            rate = format_rate(m.get("refreshRate", 60))
            res = f"{w}x{h}@{rate}" if w > 0 and h > 0 else "preferred"
            pos = f"{m.get('x', 0)}x{m.get('y', 0)}"
            scale = format_scale(m.get("scale", 1.0))
            transform = int(m.get("transform", 0))
            snippets.append(monitor_lua(m_name, mode=res, position=pos, scale=scale, transform=transform))

    # Connected monitors not mentioned in profile -> disable them
    for conn in connected_names:
        if conn not in profile_names:
            snippets.append(monitor_lua(conn, disabled=True))

    for snippet in snippets:
        run_monitor_lua(snippet)

    if not save_monitor_block(snippets):
        print(json.dumps({"status": "error", "message": f"Could not write monitor block to {HYPR_LUA} (markers missing?)"}))
        sys.exit(1)
    print(json.dumps({"status": "ok", "message": f"Applied profile {name}"}))


def handle_delete_profile(name: str) -> None:
    if not name.strip():
        print(json.dumps({"status": "error", "message": "Profile name cannot be empty."}))
        sys.exit(1)

    profiles = load_profiles()
    initial_len = len(profiles)
    profiles = [p for p in profiles if p.get("name") != name]

    if len(profiles) == initial_len:
        print(json.dumps({"status": "error", "message": f"Profile '{name}' not found."}))
        sys.exit(1)

    save_profiles(profiles)
    print(json.dumps({"status": "ok", "message": f"Deleted profile {name}"}))


def main() -> None:
    if len(sys.argv) < 2:
        print(json.dumps({"status": "error", "message": "No subcommand provided. Use: list, apply_preset, save_profile, apply_profile, delete_profile"}))
        sys.exit(1)

    cmd = sys.argv[1]

    if cmd == "list":
        handle_list()
    elif cmd == "apply_preset":
        if len(sys.argv) < 3:
            print(json.dumps({"status": "error", "message": "Missing preset name for apply_preset."}))
            sys.exit(1)
        handle_apply_preset(sys.argv[2], sys.argv[3:])
    elif cmd == "save_profile":
        if len(sys.argv) < 3:
            print(json.dumps({"status": "error", "message": "Missing profile name for save_profile."}))
            sys.exit(1)
        handle_save_profile(sys.argv[2])
    elif cmd == "apply_profile":
        if len(sys.argv) < 3:
            print(json.dumps({"status": "error", "message": "Missing profile name for apply_profile."}))
            sys.exit(1)
        handle_apply_profile(sys.argv[2])
    elif cmd == "delete_profile":
        if len(sys.argv) < 3:
            print(json.dumps({"status": "error", "message": "Missing profile name for delete_profile."}))
            sys.exit(1)
        handle_delete_profile(sys.argv[2])
    else:
        print(json.dumps({"status": "error", "message": f"Unknown subcommand: {cmd}"}))
        sys.exit(1)


if __name__ == "__main__":
    main()
