#!/usr/bin/env python3
import os
import re
import json

def parse_desktop_file(filepath):
    try:
        with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
            content = f.read()
    except Exception:
        return None

    # We only care about [Desktop Entry] section
    entry_lines = []
    in_entry = False
    for line in content.splitlines():
        stripped = line.strip()
        if stripped == "[Desktop Entry]":
            in_entry = True
            continue
        if in_entry and stripped.startswith("[") and stripped.endswith("]"):
            break
        if in_entry:
            entry_lines.append(line)
    if not in_entry:
        return None

    data = {}
    for line in entry_lines:
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        data[key.strip()] = val.strip()

    if data.get("NoDisplay") == "true" or data.get("Hidden") == "true":
        return None
    
    if "Name" not in data or "Exec" not in data:
        return None

    # Clean up Exec placeholders (like %f, %F, %u, %U, %i, %c, %k)
    exec_clean = data["Exec"]
    exec_clean = re.sub(r'%[fFuUicak]', '', exec_clean).strip()

    # Get Icon name
    icon = data.get("Icon", "application-x-executable")

    return {
        "name": data["Name"],
        "exec": exec_clean,
        "icon": icon,
        "comment": data.get("Comment", "")
    }

def main():
    paths = [
        "/usr/share/applications",
        os.path.expanduser("~/.local/share/applications")
    ]
    
    apps = {}
    for path in paths:
        if not os.path.exists(path):
            continue
        for filename in os.listdir(path):
            if not filename.endswith(".desktop"):
                continue
            filepath = os.path.join(path, filename)
            app_data = parse_desktop_file(filepath)
            if app_data:
                # Avoid duplicate apps by name, prefer user-local ones
                apps[app_data["name"]] = app_data

    # Return sorted list of apps
    sorted_apps = sorted(list(apps.values()), key=lambda x: x["name"].lower())
    print(json.dumps(sorted_apps))

if __name__ == "__main__":
    main()
