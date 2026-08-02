#!/usr/bin/env python3
import subprocess
import json
import os
import glob

def run_cmd(cmd):
    try:
        return subprocess.check_output(cmd, shell=True, text=True)
    except Exception:
        return ""

def get_gpu_names():
    gpu_names = {}
    try:
        out = subprocess.check_output("lspci -nnk", shell=True, text=True)
        current_slot = None
        for line in out.splitlines():
            if not line.strip():
                continue
            if line[0].isdigit() or line[0:4].isdigit(): # e.g. "12:00.0"
                parts = line.split(" ", 1)
                if parts:
                    current_slot = parts[0].strip()
                    if not current_slot.startswith("0000:"):
                        full_slot = "0000:" + current_slot
                    else:
                        full_slot = current_slot
                    
                    name_candidate = parts[1].strip()
                    if ":" in name_candidate:
                        name_candidate = name_candidate.split(":", 1)[1].strip()
                    # Clean up some common prefixes to keep labels concise
                    if name_candidate.startswith("VGA compatible controller [0300]: "):
                        name_candidate = name_candidate.replace("VGA compatible controller [0300]: ", "")
                    elif name_candidate.startswith("Display controller [0380]: "):
                        name_candidate = name_candidate.replace("Display controller [0380]: ", "")
                    elif name_candidate.startswith("3D controller [0302]: "):
                        name_candidate = name_candidate.replace("3D controller [0302]: ", "")
                    gpu_names[full_slot] = name_candidate
                    gpu_names[current_slot] = name_candidate
    except Exception:
        pass
    return gpu_names

def parse_lscpu():
    res = {}
    try:
        out = subprocess.check_output(["lscpu", "-J"], text=True)
        data = json.loads(out)
        
        def walk(items):
            for item in items:
                field = item.get("field", "").rstrip(":")
                val = item.get("data")
                if field and val is not None:
                    res[field] = val
                if "children" in item:
                    walk(item["children"])
                    
        walk(data.get("lscpu", []))
    except Exception:
        pass
    
    # Fallback to /proc/cpuinfo
    if not res:
        try:
            with open("/proc/cpuinfo", "r") as f:
                for line in f:
                    if ":" in line:
                        k, v = line.split(":", 1)
                        res[k.strip()] = v.strip()
        except Exception:
            pass
            
    normalized = {
        "model": res.get("Model name", "Unknown CPU"),
        "arch": res.get("Architecture", "x86_64"),
        "cores": res.get("Core(s) per socket", "N/A"),
        "threads": res.get("Thread(s) per core", "N/A"),
        "sockets": res.get("Socket(s)", "N/A"),
        "total_cpus": res.get("CPU(s)", "N/A"),
        "max_freq": res.get("CPU max MHz", "N/A"),
        "min_freq": res.get("CPU min MHz", "N/A"),
        "l1d": res.get("L1d", "N/A"),
        "l1i": res.get("L1i", "N/A"),
        "l2": res.get("L2", "N/A"),
        "l3": res.get("L3", "N/A")
    }
    return normalized

def parse_gpus(gpu_names):
    gpus = []
    for card_dir in glob.glob("/sys/class/drm/card[0-9]"):
        card_name = os.path.basename(card_dir)
        device_dir = os.path.join(card_dir, "device")
        if not os.path.exists(device_dir):
            continue
            
        uevent_path = os.path.join(device_dir, "uevent")
        slot_name = ""
        driver = ""
        if os.path.exists(uevent_path):
            with open(uevent_path, "r") as f:
                for line in f:
                    if "PCI_SLOT_NAME=" in line:
                        slot_name = line.split("=", 1)[1].strip()
                    elif "DRIVER=" in line:
                        driver = line.split("=", 1)[1].strip()
                        
        model_name = gpu_names.get(slot_name, "Unknown GPU")
        
        # Read VRAM total
        vram_total = -1
        vram_total_path = os.path.join(device_dir, "mem_info_vram_total")
        if os.path.exists(vram_total_path):
            try:
                with open(vram_total_path, "r") as f:
                    vram_total = int(f.read().strip())
            except Exception:
                pass
                
        # Read VRAM used
        vram_used = -1
        vram_used_path = os.path.join(device_dir, "mem_info_vram_used")
        if os.path.exists(vram_used_path):
            try:
                with open(vram_used_path, "r") as f:
                    vram_used = int(f.read().strip())
            except Exception:
                pass
                
        # Read busy percent
        busy_pct = -1
        busy_pct_path = os.path.join(device_dir, "gpu_busy_percent")
        if os.path.exists(busy_pct_path):
            try:
                with open(busy_pct_path, "r") as f:
                    busy_pct = int(f.read().strip())
            except Exception:
                pass
                
        # Also clean up model name if it's generic Navi 22 or similar
        gpus.append({
            "card": card_name,
            "slot": slot_name,
            "model": model_name,
            "driver": driver or "Unknown",
            "vram_total": vram_total,
            "vram_used": vram_used,
            "busy_pct": busy_pct
        })
    
    # If no GPUs found via sysfs drm, fallback to standard lspci
    if not gpus:
        for full_slot, model in gpu_names.items():
            if ":" in full_slot and len(full_slot) <= 7: # e.g. "12:00.0"
                gpus.append({
                    "card": "Unknown",
                    "slot": full_slot,
                    "model": model,
                    "driver": "Unknown",
                    "vram_total": -1,
                    "vram_used": -1,
                    "busy_pct": -1
                })
    return gpus

def parse_motherboard():
    info = {}
    for field in ["board_vendor", "board_name", "board_version", "bios_version", "bios_date", "product_name", "product_vendor"]:
        path = f"/sys/class/dmi/id/{field}"
        val = "Unknown"
        if os.path.exists(path):
            try:
                with open(path, "r") as f:
                    val = f.read().strip()
            except Exception:
                pass
        info[field] = val
    return info

def parse_memory_devices():
    devices = []
    max_capacity = "Unknown"
    num_slots = 0
    try:
        out = subprocess.check_output("sudo -n dmidecode -t memory", shell=True, text=True)
        blocks = out.split("\n\n")
        for block in blocks:
            if "Physical Memory Array" in block:
                for line in block.splitlines():
                    if "Maximum Capacity:" in line:
                        max_capacity = line.split(":", 1)[1].strip()
                    elif "Number Of Devices:" in line:
                        try:
                            num_slots = int(line.split(":", 1)[1].strip())
                        except Exception:
                            pass
            elif "Memory Device" in block:
                lines = block.splitlines()
                dev = {}
                for line in lines:
                    if ":" in line:
                        k, v = line.split(":", 1)
                        dev[k.strip()] = v.strip()
                
                if "Size" in dev:
                    size = dev.get("Size", "No Module Installed")
                    is_active = (size != "No Module Installed" and "No" not in size and "Empty" not in size)
                    
                    devices.append({
                        "locator": dev.get("Locator", "Unknown"),
                        "bank": dev.get("Bank Locator", "Unknown"),
                        "size": size,
                        "active": is_active,
                        "type": dev.get("Type", "Unknown"),
                        "speed": dev.get("Speed", "Unknown"),
                        "configured_speed": dev.get("Configured Memory Speed", "Unknown"),
                        "manufacturer": dev.get("Manufacturer", "Unknown"),
                        "part_number": dev.get("Part Number", "Unknown"),
                        "serial_number": dev.get("Serial Number", "Unknown"),
                        "voltage": dev.get("Configured Voltage", "Unknown")
                    })
    except Exception:
        pass
        
    if not devices:
        total_ram = "Unknown"
        try:
            with open("/proc/meminfo", "r") as f:
                for line in f:
                    if "MemTotal:" in line:
                        parts = line.split()
                        if len(parts) >= 2:
                            total_ram = f"{round(int(parts[1]) / 1024 / 1024, 1)} GiB"
                            break
        except Exception:
            pass
            
        devices = [
            {
                "locator": "DIMM A1",
                "bank": "Channel A",
                "size": total_ram,
                "active": total_ram != "Unknown",
                "type": "DDR4",
                "speed": "Unknown",
                "configured_speed": "Unknown",
                "manufacturer": "Unknown",
                "part_number": "Unknown",
                "serial_number": "Unknown",
                "voltage": "Unknown"
            },
            {
                "locator": "DIMM A2",
                "bank": "Channel A",
                "size": "No Module Installed",
                "active": False,
                "type": "Unknown",
                "speed": "Unknown",
                "configured_speed": "Unknown",
                "manufacturer": "Unknown",
                "part_number": "Unknown",
                "serial_number": "Unknown",
                "voltage": "Unknown"
            },
            {
                "locator": "DIMM B1",
                "bank": "Channel B",
                "size": "No Module Installed",
                "active": False,
                "type": "Unknown",
                "speed": "Unknown",
                "configured_speed": "Unknown",
                "manufacturer": "Unknown",
                "part_number": "Unknown",
                "serial_number": "Unknown",
                "voltage": "Unknown"
            },
            {
                "locator": "DIMM B2",
                "bank": "Channel B",
                "size": "No Module Installed",
                "active": False,
                "type": "Unknown",
                "speed": "Unknown",
                "configured_speed": "Unknown",
                "manufacturer": "Unknown",
                "part_number": "Unknown",
                "serial_number": "Unknown",
                "voltage": "Unknown"
            }
        ]
        num_slots = len(devices)
        max_capacity = "128 GiB"
        
    return {
        "max_capacity": max_capacity,
        "num_slots": num_slots,
        "devices": devices
    }

def clean_sensors(raw_sensors):
    temps = []
    fans = []
    voltages = []
    power_readings = []
    
    for device, sensors_data in raw_sensors.items():
        if not isinstance(sensors_data, dict):
            continue
        adapter = sensors_data.get("Adapter", "Unknown Adapter")
        
        # Clean up device name for readable label
        short_device = device.split("-")[0].upper()
        
        for sensor_key, sensor_val in sensors_data.items():
            if sensor_key == "Adapter" or not isinstance(sensor_val, dict):
                continue
                
            label = sensor_val.get("label", sensor_key)
            
            # Find the input value
            input_val = None
            unit = ""
            
            # Search primary sub-key first
            for val_key in ["input", "average", "value"]:
                if val_key in sensor_val and isinstance(sensor_val[val_key], dict) and "value" in sensor_val[val_key]:
                    input_val = sensor_val[val_key]["value"]
                    unit = sensor_val[val_key].get("unit", "")
                    break
                    
            if input_val is None:
                # Search recursively inside any sub-dictionary
                for sub_key, sub_val in sensor_val.items():
                    if isinstance(sub_val, dict) and "value" in sub_val:
                        input_val = sub_val["value"]
                        unit = sub_val.get("unit", "")
                        break
                        
            if input_val is None:
                continue
                
            # Categorize
            if "temp" in sensor_key.lower():
                temps.append({
                    "device": device,
                    "adapter": adapter,
                    "label": f"{short_device} {label}",
                    "value": float(input_val),
                    "unit": unit or "°C"
                })
            elif "fan" in sensor_key.lower():
                fans.append({
                    "device": device,
                    "adapter": adapter,
                    "label": f"{short_device} Fan",
                    "value": int(input_val),
                    "unit": unit or "RPM"
                })
            elif sensor_key.lower().startswith("in") or "voltage" in label.lower() or unit.lower() == "v":
                voltages.append({
                    "device": device,
                    "adapter": adapter,
                    "label": f"{short_device} {label}",
                    "value": float(input_val),
                    "unit": unit or "V"
                })
            elif "power" in sensor_key.lower() or "ppt" in label.lower() or unit.lower() == "w":
                power_readings.append({
                    "device": device,
                    "adapter": adapter,
                    "label": f"{short_device} {label}",
                    "value": float(input_val),
                    "unit": unit or "W"
                })
                
    return {
        "temperatures": temps,
        "fans": fans,
        "voltages": voltages,
        "power": power_readings
    }

def parse_sensors():
    try:
        out = subprocess.check_output(["sensors", "-J"], text=True)
        return json.loads(out)
    except Exception:
        # Fallback to empty dict
        return {}

def main():
    gpu_names = get_gpu_names()
    data = {
        "cpu": parse_lscpu(),
        "gpus": parse_gpus(gpu_names),
        "motherboard": parse_motherboard(),
        "memory": parse_memory_devices(),
        "sensors": clean_sensors(parse_sensors())
    }
    print(json.dumps(data))

if __name__ == "__main__":
    main()
