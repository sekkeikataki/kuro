#!/usr/bin/env python3
import sys
import json
import re
import argparse
import os

GRUB_DEFAULT_FILE = "/etc/default/grub"
GRUB_CFG_FILE = "/boot/grub/grub.cfg"

def parse_grub_default():
    values = {
        "GRUB_DEFAULT": "0",
        "GRUB_TIMEOUT": "5",
        "GRUB_CMDLINE_LINUX_DEFAULT": ""
    }
    if not os.path.exists(GRUB_DEFAULT_FILE):
        return values
    
    try:
        with open(GRUB_DEFAULT_FILE, "r") as f:
            content = f.read()
    except Exception as e:
        print(json.dumps({"error": f"Failed to read {GRUB_DEFAULT_FILE}: {str(e)}"}))
        sys.exit(1)
        
    for line in content.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if "=" not in line:
            continue
        key, val = line.split("=", 1)
        key = key.strip()
        val = val.strip()
        if key in ["GRUB_DEFAULT", "GRUB_TIMEOUT", "GRUB_CMDLINE_LINUX_DEFAULT"]:
            # strip quotes
            if val.startswith('"') and val.endswith('"'):
                val = re.sub(r'\\([\\"$`])', r'\1', val[1:-1])
            elif val.startswith("'") and val.endswith("'"):
                val = val[1:-1]
            values[key] = val
    return values

def parse_grub_cfg():
    entries = []
    if not os.path.exists(GRUB_CFG_FILE):
        return entries
        
    try:
        with open(GRUB_CFG_FILE, "r") as f:
            lines = f.readlines()
    except Exception:
        return entries

    submenu_title = None
    submenu_id = None
    submenu_idx = 0
    menuentry_idx_in_submenu = 0
    top_level_item_idx = 0
    
    # We want to keep track of brace depth
    brace_depth = 0
    submenu_depth = -1
    
    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue
        
        # Simple brace counting
        open_braces = stripped.count("{")
        close_braces = stripped.count("}")
        
        # Check for submenu
        if stripped.startswith("submenu ") or stripped.startswith("submenu\t"):
            title_match = re.search(r"submenu\s+['\"]([^'\"]+)['\"]", stripped)
            id_match = re.search(r"\$menuentry_id_option\s+['\"]([^'\"]+)['\"]", stripped)
            
            submenu_title = title_match.group(1) if title_match else f"Submenu"
            submenu_id = id_match.group(1) if id_match else submenu_title
            submenu_depth = brace_depth
            menuentry_idx_in_submenu = 0
            submenu_idx = top_level_item_idx
            top_level_item_idx += 1
            
        elif stripped.startswith("menuentry ") or stripped.startswith("menuentry\t"):
            title_match = re.search(r"menuentry\s+['\"]([^'\"]+)['\"]", stripped)
            id_match = re.search(r"\$menuentry_id_option\s+['\"]([^'\"]+)['\"]", stripped)
            
            title = title_match.group(1) if title_match else "Unknown Entry"
            entry_id = id_match.group(1) if id_match else title
            
            if submenu_title is not None:
                # Inside submenu
                display_name = f"{submenu_title} ➔ {title}"
                value_str = f"{submenu_id}>{entry_id}"
                index_path = f"{submenu_idx}>{menuentry_idx_in_submenu}"
                entries.append({
                    "name": display_name,
                    "title": title,
                    "submenu_title": submenu_title,
                    "value": value_str,
                    "id": entry_id,
                    "submenu_id": submenu_id,
                    "index_path": index_path,
                    "type": "submenu_entry"
                })
                menuentry_idx_in_submenu += 1
            else:
                # Top level entry
                display_name = title
                value_str = entry_id
                index_path = str(top_level_item_idx)
                entries.append({
                    "name": display_name,
                    "title": title,
                    "submenu_title": "",
                    "value": value_str,
                    "id": entry_id,
                    "submenu_id": "",
                    "index_path": index_path,
                    "type": "top_entry"
                })
                top_level_item_idx += 1
                
        # Update brace depth
        brace_depth += open_braces - close_braces
        
        # If we exited the submenu, reset submenu state
        if submenu_title is not None and brace_depth <= submenu_depth:
            submenu_title = None
            submenu_id = None
            submenu_depth = -1
            
    return entries

def format_grub_value(key, value):
    if key == "GRUB_TIMEOUT":
        return f"{key}={value}\n"
    escaped = value.replace("\\", "\\\\").replace('"', '\\"').replace("$", "\\$").replace("`", "\\`")
    return f'{key}="{escaped}"\n'

def update_grub_default(overrides):
    if not os.path.exists(GRUB_DEFAULT_FILE):
        print(json.dumps({"error": f"{GRUB_DEFAULT_FILE} does not exist."}))
        sys.exit(1)
        
    try:
        with open(GRUB_DEFAULT_FILE, "r") as f:
            lines = f.readlines()
    except Exception as e:
        print(json.dumps({"error": f"Failed to read {GRUB_DEFAULT_FILE}: {str(e)}"}))
        sys.exit(1)
        
    new_lines = []
    keys_updated = set()
    
    for line in lines:
        stripped = line.strip()
        is_match = False
        if not stripped.startswith("#") and "=" in stripped:
            parts = stripped.split("=", 1)
            key = parts[0].strip()
            if key in overrides:
                new_lines.append(format_grub_value(key, overrides[key]))
                keys_updated.add(key)
                is_match = True
                
        if not is_match:
            new_lines.append(line)
            
    for key, val in overrides.items():
        if key not in keys_updated:
            new_lines.append(format_grub_value(key, val))
            
    try:
        with open(GRUB_DEFAULT_FILE, "w") as f:
            f.writelines(new_lines)
    except Exception as e:
        print(json.dumps({"error": f"Failed to write to {GRUB_DEFAULT_FILE}: {str(e)}"}))
        sys.exit(1)
        
    return {"success": True}

def main():
    parser = argparse.ArgumentParser(description="Manage GRUB configurations securely")
    subparsers = parser.add_subparsers(dest="command")
    
    subparsers.add_parser("read")
    
    update_p = subparsers.add_parser("update")
    update_p.add_argument("--json", required=True, help="JSON overrides as a string")
    
    args = parser.parse_args()
    
    if args.command == "read":
        config = parse_grub_default()
        entries = parse_grub_cfg()
        print(json.dumps({
            "config": config,
            "entries": entries
        }))
    elif args.command == "update":
        try:
            overrides = json.loads(args.json)
        except Exception as e:
            print(json.dumps({"error": f"Invalid JSON overrides: {str(e)}"}))
            sys.exit(1)
            
        valid_keys = ["GRUB_DEFAULT", "GRUB_TIMEOUT", "GRUB_CMDLINE_LINUX_DEFAULT"]
        filtered_overrides = {k: str(v) for k, v in overrides.items() if k in valid_keys}
        
        result = update_grub_default(filtered_overrides)
        print(json.dumps(result))
    else:
        parser.print_help()
        sys.exit(1)

if __name__ == "__main__":
    main()
