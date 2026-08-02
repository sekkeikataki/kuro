#!/usr/bin/env python3
import subprocess
import json
import re
import sys

def get_paired_devices():
    try:
        # Run bluetoothctl devices Paired with timeout
        res = subprocess.run(["timeout", "2", "bluetoothctl", "devices", "Paired"], 
                             capture_output=True, text=True, check=True)
    except Exception:
        return []

    devices = []
    lines = res.stdout.strip().split("\n")
    for line in lines:
        match = re.match(r"^Device\s+([0-9A-Fa-f:]{17})\s+(.*)$", line)
        if match:
            mac = match.group(1)
            name = match.group(2)
            devices.append({"mac": mac, "name": name})
    return devices

def get_device_info(mac):
    try:
        res = subprocess.run(["timeout", "2", "bluetoothctl", "info", mac], 
                             capture_output=True, text=True, check=True)
    except Exception:
        return None

    info = {
        "mac": mac,
        "name": "",
        "connected": False,
        "paired": False,
        "trusted": False,
        "battery": None,
        "icon": "audio-card",
        "category": "other"
    }

    lines = res.stdout.strip().split("\n")
    for line in lines:
        line = line.strip()
        if line.startswith("Name:"):
            info["name"] = line.split(":", 1)[1].strip()
        elif line.startswith("Alias:"):
            if not info["name"]:
                info["name"] = line.split(":", 1)[1].strip()
        elif line.startswith("Connected:"):
            info["connected"] = line.split(":", 1)[1].strip().lower() == "yes"
        elif line.startswith("Paired:"):
            info["paired"] = line.split(":", 1)[1].strip().lower() == "yes"
        elif line.startswith("Trusted:"):
            info["trusted"] = line.split(":", 1)[1].strip().lower() == "yes"
        elif line.startswith("Icon:"):
            info["icon"] = line.split(":", 1)[1].strip()
        elif "Battery Percentage" in line or "Battery" in line:
            m = re.search(r"(\d+)%", line)
            if m:
                info["battery"] = int(m.group(1))
            else:
                m2 = re.search(r"\((\d+)\)", line)
                if m2:
                    info["battery"] = int(m2.group(1))
                else:
                    m3 = re.search(r"(\d+)", line)
                    if m3:
                        info["battery"] = int(m3.group(1))

    # Map icon to category
    icon = info["icon"].lower()
    if any(k in icon for k in ["headset", "headphone", "audio", "mic", "speaker", "card"]):
        info["category"] = "headset"
    elif "keyboard" in icon:
        info["category"] = "keyboard"
    elif "mouse" in icon or "touchpad" in icon or "tablet" in icon:
        info["category"] = "mouse"
    elif "phone" in icon or "mobile" in icon or "tablet-android" in icon:
        info["category"] = "phone"
    elif any(k in icon for k in ["gamepad", "joystick", "controller", "gaming"]):
        info["category"] = "controller"
    else:
        info["category"] = "other"

    return info

def main():
    paired = get_paired_devices()
    result = []
    for dev in paired:
        details = get_device_info(dev["mac"])
        if details:
            if not details["name"]:
                details["name"] = dev["name"]
            result.append(details)
        else:
            result.append({
                "mac": dev["mac"],
                "name": dev["name"],
                "connected": False,
                "paired": True,
                "trusted": False,
                "battery": None,
                "icon": "audio-card",
                "category": "other"
            })
    print(json.dumps(result))

if __name__ == "__main__":
    main()
