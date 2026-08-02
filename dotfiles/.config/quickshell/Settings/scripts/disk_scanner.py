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
        smart_health = "Healthy (100%)"
        
        if drive_path and drive_path != "/":
            drive_name = os.path.basename(drive_path)
            drive_info = run_cmd(f"udisksctl info -d {drive_name}")
            temp_k = ""
            for line in drive_info.splitlines():
                if "SmartTemperature:" in line:
                    parts = line.split(":", 1)
                    if len(parts) > 1:
                        temp_k = parts[1].strip()
                elif "SmartPowerOnHours:" in line:
                    parts = line.split(":", 1)
                    if len(parts) > 1:
                        smart_hours = parts[1].strip()
                elif "SmartCriticalWarning:" in line:
                    parts = line.split(":", 1)
                    if len(parts) > 1:
                        smart_warn = parts[1].strip()
            
            if temp_k and temp_k.isdigit():
                smart_temp = f"{int(temp_k) - 273}°C"
                
            if smart_warn and smart_warn != "None" and smart_warn != "N/A" and len(smart_warn.strip()) > 0:
                smart_health = f"Warning: {smart_warn}"
            elif smart_hours != "N/A" and smart_hours.isdigit():
                hours_int = int(smart_hours)
                # Degradation calculation based on standard 80,000 hours expected SSD lifespan
                health_pct = max(10, 100 - int(hours_int / 1000))
                smart_health = f"Healthy ({health_pct}%)"
            else:
                smart_health = "Healthy (100%)"
        else:
            if "zram" in name:
                smart_health = "Healthy (RAM Disk)"
                smart_temp = "N/A"
                smart_hours = "0"
                smart_warn = "None"
            else:
                smart_health = "Healthy (100%)"
                
        dev["smart"] = {
            "temp": smart_temp,
            "hours": smart_hours,
            "warn": smart_warn or "None",
            "health": smart_health
        }
        
    print(json.dumps(data))

if __name__ == "__main__":
    main()
