#!/usr/bin/env python3
import sys
import argparse
import subprocess
import json
import re

def run_command(cmd):
    try:
        res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        return res.returncode, res.stdout, res.stderr
    except Exception as e:
        return -1, "", str(e)

def get_cups_status():
    code, stdout, stderr = run_command(["systemctl", "show", "cups", "--property=ActiveState,UnitFileState"])
    active = "inactive"
    enabled = False
    if code == 0:
        for line in stdout.splitlines():
            if line.startswith("ActiveState="):
                active = line.split("=", 1)[1].strip()
            elif line.startswith("UnitFileState="):
                enabled = line.split("=", 1)[1].strip() in ["enabled", "enabled-runtime"]
    return {"active": active, "enabled": enabled}

def get_printers():
    printers = []
    
    # 1. Get system default printer
    default_printer = ""
    code_d, stdout_d, _ = run_command(["lpstat", "-d"])
    if code_d == 0:
        match = re.search(r"system default destination:\s*(\S+)", stdout_d)
        if match:
            default_printer = match.group(1)
            
    # 2. Get connection URIs from lpstat -v
    uris = {}
    code_v, stdout_v, _ = run_command(["lpstat", "-v"])
    if code_v == 0:
        for line in stdout_v.splitlines():
            match = re.match(r"device for ([^:]+):\s*(.*)", line)
            if match:
                uris[match.group(1).strip()] = match.group(2).strip()

    # 3. Get jobs from lpstat -o
    jobs_map = {}
    code_o, stdout_o, _ = run_command(["lpstat", "-o"])
    if code_o == 0:
        for line in stdout_o.splitlines():
            parts = line.strip().split(None, 4)
            if len(parts) >= 4:
                job_id = parts[0]
                user = parts[1]
                size = parts[2]
                date = parts[3]
                if len(parts) > 4:
                    date += " " + parts[4]
                
                p_match = re.match(r"(.*)-(\d+)", job_id)
                if p_match:
                    p_name = p_match.group(1)
                    job_num = p_match.group(2)
                    job_info = {
                        "job_id": job_id,
                        "job_num": job_num,
                        "user": user,
                        "size": size,
                        "date": date
                    }
                    if p_name not in jobs_map:
                        jobs_map[p_name] = []
                    jobs_map[p_name].append(job_info)

    # 4. Get printers list and status from lpstat -p
    code_p, stdout_p, _ = run_command(["lpstat", "-p"])
    if code_p == 0 and "No destinations added" not in stdout_p:
        for line in stdout_p.splitlines():
            match = re.match(r"printer\s+(\S+)\s+(is idle|is printing|is stopped|disabled)(.*)", line)
            if match:
                name = match.group(1)
                raw_status = match.group(2)
                
                status = "Idle"
                if "printing" in raw_status:
                    status = "Printing"
                elif "stopped" in raw_status or "disabled" in raw_status:
                    status = "Stopped"
                    
                uri = uris.get(name, "Unknown")
                
                port_type = "Local Port"
                if any(x in uri.lower() for x in ["socket://", "http://", "https://", "ipp://", "ipps://", "dnssd://", "lame://"]):
                    port_type = "Network Port"
                elif "cups-pdf" in uri.lower() or "pdf" in uri.lower():
                    port_type = "Virtual PDF Port"
                
                printers.append({
                    "name": name,
                    "status": status,
                    "uri": uri,
                    "port_type": port_type,
                    "is_default": name == default_printer,
                    "jobs": jobs_map.get(name, [])
                })
    return printers

def get_scanners():
    scanners = []
    code, stdout, _ = run_command(["scanimage", "-L"])
    if code == 0:
        for line in stdout.splitlines():
            match = re.match(r"device\s+[`']([^`']+)'?\s+is\s+a\s+(.*)", line)
            if match:
                device = match.group(1).strip()
                model = match.group(2).strip()
                
                port_type = "USB Port"
                if any(x in device.lower() for x in ["net:", "tcp:", "http:", "ipp:"]):
                    port_type = "Network Port"
                
                resolutions = ["75", "150", "300", "600", "1200"]
                
                scanners.append({
                    "name": model,
                    "device": device,
                    "port": port_type,
                    "resolutions": resolutions
                })
    return scanners

def main():
    parser = argparse.ArgumentParser(description="CUPS Printer & Scanner Manager Helper")
    parser.add_argument("--action", choices=["query", "add", "delete", "default", "cancel-all", "service-control"])
    parser.add_argument("--name", help="Printer or Service name")
    parser.add_argument("--uri", help="Printer connection URI")
    parser.add_argument("--cmd", help="Service command (start/stop/restart)")
    
    args = parser.parse_args()
    
    if not args.action or args.action == "query":
        # Default mode: return full JSON with cups state, printers list, scanners list
        data = {
            "cups_status": get_cups_status(),
            "printers": get_printers(),
            "scanners": get_scanners()
        }
        print(json.dumps(data, indent=2))
        return
        
    result = {"success": False, "error": ""}
    
    if args.action == "add":
        if not args.name:
            result["error"] = "Printer name is required for 'add' action"
            print(json.dumps(result))
            sys.exit(1)
            
        uri = args.uri or "cups-pdf:/"
        sanitized_name = re.sub(r"[^a-zA-Z0-9_-]", "_", args.name)
        
        # Add virtual PDF printer (try everywhere model first, then fallback to default)
        cmd = ["pkexec", "lpadmin", "-p", sanitized_name, "-v", uri, "-m", "everywhere", "-E"]
        code, stdout, stderr = run_command(cmd)
        if code != 0:
            cmd = ["pkexec", "lpadmin", "-p", sanitized_name, "-v", uri, "-E"]
            code, stdout, stderr = run_command(cmd)
            
        if code == 0:
            result["success"] = True
        else:
            result["error"] = stderr.strip() or stdout.strip() or f"lpadmin exited with code {code}"
            
    elif args.action == "delete":
        if not args.name:
            result["error"] = "Printer name is required for 'delete' action"
            print(json.dumps(result))
            sys.exit(1)
            
        cmd = ["pkexec", "lpadmin", "-x", args.name]
        code, stdout, stderr = run_command(cmd)
        if code == 0:
            result["success"] = True
        else:
            result["error"] = stderr.strip() or f"lpadmin exited with code {code}"
            
    elif args.action == "default":
        if not args.name:
            result["error"] = "Printer name is required for 'default' action"
            print(json.dumps(result))
            sys.exit(1)
            
        # Change default printer
        cmd = ["lpoptions", "-d", args.name]
        code, stdout, stderr = run_command(cmd)
        if code == 0:
            result["success"] = True
        else:
            result["error"] = stderr.strip() or f"lpoptions exited with code {code}"
            
    elif args.action == "cancel-all":
        if not args.name:
            result["error"] = "Printer name is required for 'cancel-all' action"
            print(json.dumps(result))
            sys.exit(1)
            
        # Clear print queues
        cmd = ["pkexec", "cancel", "-a", args.name]
        code, stdout, stderr = run_command(cmd)
        if code == 0:
            result["success"] = True
        else:
            result["error"] = stderr.strip() or f"cancel exited with code {code}"
            
    elif args.action == "service-control":
        if not args.name or not args.cmd:
            result["error"] = "Service name and command are required for 'service-control' action"
            print(json.dumps(result))
            sys.exit(1)
            
        # Control service start/stop/restart
        cmd = ["pkexec", "systemctl", args.cmd, args.name]
        code, stdout, stderr = run_command(cmd)
        if code == 0:
            result["success"] = True
        else:
            result["error"] = stderr.strip() or f"systemctl exited with code {code}"
            
    print(json.dumps(result))
    if not result["success"]:
        sys.exit(1)

if __name__ == "__main__":
    main()
