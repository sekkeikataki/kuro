#!/usr/bin/env python3
import sys
import json
import os
import subprocess

def main():
    if len(sys.argv) < 6:
        print("Usage: apply_eq.py <60Hz> <230Hz> <910Hz> <4kHz> <14kHz>")
        sys.exit(1)
        
    try:
        gains = [float(x) for x in sys.argv[1:6]]
    except ValueError as e:
        print(f"Error parsing gain values: {e}", file=sys.stderr)
        sys.exit(1)
        
    preset_dir = os.path.expanduser("~/.local/share/easyeffects/output")
    os.makedirs(preset_dir, exist_ok=True)
    preset_path = os.path.join(preset_dir, "quickshell.json")
    
    preset_data = {
        "output": {
            "blocklist": [],
            "equalizer": {
                "bypass": False,
                "input-gain": 0.0,
                "output-gain": 0.0,
                "num-bands": 5,
                "left": {
                    "band0": { "frequency": 60.0, "gain": gains[0], "q": 1.0, "type": "Bell", "mute": False },
                    "band1": { "frequency": 230.0, "gain": gains[1], "q": 1.0, "type": "Bell", "mute": False },
                    "band2": { "frequency": 910.0, "gain": gains[2], "q": 1.0, "type": "Bell", "mute": False },
                    "band3": { "frequency": 4000.0, "gain": gains[3], "q": 1.0, "type": "Bell", "mute": False },
                    "band4": { "frequency": 14000.0, "gain": gains[4], "q": 1.0, "type": "Bell", "mute": False }
                },
                "right": {
                    "band0": { "frequency": 60.0, "gain": gains[0], "q": 1.0, "type": "Bell", "mute": False },
                    "band1": { "frequency": 230.0, "gain": gains[1], "q": 1.0, "type": "Bell", "mute": False },
                    "band2": { "frequency": 910.0, "gain": gains[2], "q": 1.0, "type": "Bell", "mute": False },
                    "band3": { "frequency": 4000.0, "gain": gains[3], "q": 1.0, "type": "Bell", "mute": False },
                    "band4": { "frequency": 14000.0, "gain": gains[4], "q": 1.0, "type": "Bell", "mute": False }
                },
                "plugins_order": [
                    "equalizer"
                ]
            },
            "plugins_order": [
                "equalizer"
            ]
        }
    }
    
    try:
        with open(preset_path, "w") as f:
            json.dump(preset_data, f, indent=2)
            
        # Run EasyEffects command to apply the preset
        res = subprocess.run(["easyeffects", "-l", "quickshell"], capture_output=True, text=True)
        if res.returncode == 0:
            print(f"Equalizer bands applied successfully: {gains}")
        else:
            print(f"Error applying preset via easyeffects: {res.stderr}", file=sys.stderr)
            sys.exit(res.returncode)
    except Exception as e:
        print(f"Exception encountered: {e}", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()
