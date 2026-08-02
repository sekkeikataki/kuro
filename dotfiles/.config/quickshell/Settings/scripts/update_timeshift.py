#!/usr/bin/env python3
import json
import sys
import os

CONFIG_PATH = "/etc/timeshift/timeshift.json"

def main():
    if len(sys.argv) < 2:
        print("Usage: update_timeshift.py <json_overrides>")
        sys.exit(1)

    try:
        overrides = json.loads(sys.argv[1])
    except Exception as e:
        print(f"Error parsing overrides: {e}")
        sys.exit(1)

    if not os.path.exists(CONFIG_PATH):
        print("Error: Timeshift configuration not found.")
        sys.exit(1)

    try:
        with open(CONFIG_PATH, "r") as f:
            data = json.load(f)
    except Exception as e:
        print(f"Error reading config: {e}")
        sys.exit(1)

    # Apply overrides (preserving other configurations)
    for k, v in overrides.items():
        data[k] = str(v)

    try:
        # Create backups folder if missing (precaution)
        os.makedirs(os.path.dirname(CONFIG_PATH), exist_ok=True)
        with open(CONFIG_PATH, "w") as f:
            json.dump(data, f, indent=2)
        print("SUCCESS")
    except Exception as e:
        print(f"Error writing config: {e}")
        sys.exit(1)

if __name__ == "__main__":
    main()
