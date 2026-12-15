import subprocess
import json
import os

def run_cmd(cmd):
    try:
        return subprocess.check_output(cmd, shell=True, text=True)
    except Exception:
        return ""

def main():
    lsblk_out = run_cmd("lsblk -J -o NAME,SIZE,FSTYPE,MOUNTPOINTS,UUID")
    if not lsblk_out:
        print(json.dumps({"blockdevices": []}))
        return
        
    try:
        data = json.loads(lsblk_out)
    except Exception:
        print(json.dumps({"blockdevices": []}))
        return
        
    devices = data.get("blockdevices", [])
    for dev in devices:
        name = dev.get("name", "")
        drive_path = ""
        info_out = run_cmd(f"udisksctl info -b /dev/{name}")
        for line in info_out.splitlines():
            if "Drive:" in line:
                parts = line.split("'")
                if len(parts) >= 2:
                    drive_path = parts[1]
                    break
        
        smart_temp = "N/A"
        smart_hours = "N/A"
        smart_warn = "None"
        smart_health = "Unknown"
        smart_data_seen = False
        
        if drive_path and drive_path != "/":
            drive_name = os.path.basename(drive_path)
            drive_info = run_cmd(f"udisksctl info -d {drive_name}")
            temp_k = ""
            for line in drive_info.splitlines():
                if "SmartTemperature:" in line:
                    parts = line.split(":", 1)
                    if len(parts) > 1:
                        temp_k = parts[1].strip()
                        smart_data_seen = True
                elif "SmartPowerOnHours:" in line:
                    parts = line.split(":", 1)
                    if len(parts) > 1:
                        smart_hours = parts[1].strip()
                        smart_data_seen = True
                elif "SmartCriticalWarning:" in line:
                    parts = line.split(":", 1)
                    if len(parts) > 1:
                        smart_warn = parts[1].strip()
                        smart_data_seen = True
            
            try:
                smart_temp = f"{float(temp_k) - 273.15:.0f}°C"
            except (TypeError, ValueError):
                pass

            warning = smart_warn.strip().lower()
            if warning not in ("", "none", "n/a", "0", "0x0", "0x00"):
                smart_health = f"Warning: {smart_warn}"
            elif smart_data_seen:
                smart_health = "Healthy"
        else:
            if "zram" in name:
                smart_health = "Healthy (RAM Disk)"
                smart_temp = "N/A"
                smart_hours = "0"
                smart_warn = "None"
                
        dev["smart"] = {
            "temp": smart_temp,
            "hours": smart_hours,
            "warn": smart_warn or "None",
            "health": smart_health
        }
        
    print(json.dumps(data))

if __name__ == "__main__":
    main()
