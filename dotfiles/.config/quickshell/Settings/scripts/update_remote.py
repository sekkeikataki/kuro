#!/usr/bin/env python3
import sys
import json
import os
import re
import argparse
import subprocess

def read_ssh_config():
    config = {
        "port": 22,
        "password_auth": True,
        "pubkey_auth": True
    }
    
    # Regex patterns for config fields
    port_re = re.compile(r'^\s*Port\s+(\d+)', re.IGNORECASE)
    pass_re = re.compile(r'^\s*PasswordAuthentication\s+(yes|no)', re.IGNORECASE)
    pubkey_re = re.compile(r'^\s*PubkeyAuthentication\s+(yes|no)', re.IGNORECASE)
    
    files_to_parse = ["/etc/ssh/sshd_config"]
    config_d = "/etc/ssh/sshd_config.d"
    if os.path.exists(config_d):
        try:
            for f in sorted(os.listdir(config_d)):
                if f.endswith(".conf"):
                    files_to_parse.append(os.path.join(config_d, f))
        except Exception:
            pass
            
    for filepath in files_to_parse:
        if not os.path.exists(filepath):
            continue
        try:
            with open(filepath, "r") as f:
                for line in f:
                    # Strip comments
                    line = line.split("#")[0].strip()
                    if not line:
                        continue
                    
                    m_port = port_re.match(line)
                    if m_port:
                        config["port"] = int(m_port.group(1))
                        
                    m_pass = pass_re.match(line)
                    if m_pass:
                        config["password_auth"] = (m_pass.group(1).lower() == "yes")
                        
                    m_pub = pubkey_re.match(line)
                    if m_pub:
                        config["pubkey_auth"] = (m_pub.group(1).lower() == "yes")
        except Exception:
            pass
            
    return config

def get_user_service_status(service_name):
    # Determine the real user (caller or owner of active session)
    user = os.getenv("SUDO_USER") or os.getenv("USER") or "sekkei"
    
    cmd_active = ["systemctl", "--user", "is-active", service_name]
    cmd_enabled = ["systemctl", "--user", "is-enabled", service_name]
    
    if os.getuid() == 0:
        sudo_user = os.getenv("SUDO_USER") or "sekkei"
        cmd_active = ["sudo", "-u", sudo_user, "systemctl", "--user", "is-active", service_name]
        cmd_enabled = ["sudo", "-u", sudo_user, "systemctl", "--user", "is-enabled", service_name]
        
    try:
        res_active = subprocess.run(cmd_active, capture_output=True, text=True)
        active = res_active.stdout.strip() == "active"
    except Exception:
        active = False
        
    try:
        res_enabled = subprocess.run(cmd_enabled, capture_output=True, text=True)
        enabled = res_enabled.stdout.strip() == "enabled" or res_enabled.stdout.strip() == "enabled-runtime"
    except Exception:
        enabled = False
        
    return active, enabled

def set_user_service_status(service_name, active=None, enabled=None):
    prefix = []
    if os.getuid() == 0:
        sudo_user = os.getenv("SUDO_USER") or "sekkei"
        prefix = ["sudo", "-u", sudo_user]
        
    try:
        if enabled is not None:
            cmd = prefix + ["systemctl", "--user", "enable" if enabled else "disable", service_name]
            subprocess.run(cmd, check=True)
        if active is not None:
            cmd = prefix + ["systemctl", "--user", "start" if active else "stop", service_name]
            subprocess.run(cmd, check=True)
    except Exception:
        pass

def get_active_sessions(ssh_port, wayvnc_port, rdp_port):
    sessions = []
    who_users = {}
    
    # 1. Parse 'who' command output
    try:
        out = subprocess.check_output(["who"], text=True)
        for line in out.splitlines():
            parts = line.split()
            if len(parts) >= 2:
                user = parts[0]
                line_name = parts[1] # e.g. pts/2
                login_time = " ".join(parts[2:4]) if len(parts) >= 4 else ""
                host = parts[4].strip("()") if len(parts) >= 5 else ""
                who_users[line_name] = {"user": user, "login_time": login_time, "host": host}
    except Exception:
        pass

    # 2. Parse active TCP connections via ss -tn state established
    try:
        out = subprocess.check_output(["ss", "-tn", "state", "established"], text=True)
        lines = out.splitlines()
        for line in lines[1:]:
            parts = line.split()
            if len(parts) >= 4:
                local_addr_port = parts[2]
                peer_addr_port = parts[3]
                
                # Split IPv6 and IPv4 ports
                if "]" in local_addr_port:
                    local_port = local_addr_port.split("]")[-1].strip(":")
                    local_ip = local_addr_port.split("]")[0].strip("[")
                else:
                    local_port = local_addr_port.split(":")[-1]
                    local_ip = ":".join(local_addr_port.split(":")[:-1])
                    
                if "]" in peer_addr_port:
                    peer_port = peer_addr_port.split("]")[-1].strip(":")
                    peer_ip = peer_addr_port.split("]")[0].strip("[")
                else:
                    peer_port = peer_addr_port.split(":")[-1]
                    peer_ip = ":".join(peer_addr_port.split(":")[:-1])
                
                try:
                    local_port = int(local_port)
                except ValueError:
                    continue
                
                protocol = None
                if local_port == ssh_port:
                    protocol = "SSH"
                elif local_port == wayvnc_port:
                    protocol = "VNC"
                elif local_port == rdp_port:
                    protocol = "RDP"
                    
                if protocol:
                    user = "unknown"
                    login_time = ""
                    matched_who = None
                    
                    # Match with who record by IP/Host or first record
                    for line_name, info in who_users.items():
                        if info["host"] == peer_ip or (info["host"] and info["host"] in peer_ip):
                            matched_who = info
                            break
                    if not matched_who and who_users:
                        first_key = list(who_users.keys())[0]
                        matched_who = who_users[first_key]
                        
                    if matched_who:
                        user = matched_who["user"]
                        login_time = matched_who["login_time"]
                        
                    duration = "Unknown"
                    if login_time:
                        try:
                            from datetime import datetime
                            login_dt = datetime.strptime(login_time, "%Y-%m-%d %H:%M")
                            diff = datetime.now() - login_dt
                            hours, remainder = divmod(diff.total_seconds(), 3600)
                            minutes, _ = divmod(remainder, 60)
                            if hours > 0:
                                duration = f"{int(hours)}h {int(minutes)}m"
                            else:
                                duration = f"{int(minutes)}m"
                        except Exception:
                            pass
                            
                    sessions.append({
                        "user": user,
                        "ip": peer_ip,
                        "protocol": protocol,
                        "duration": duration,
                        "login_time": login_time or "N/A"
                    })
    except Exception:
        pass
        
    return sessions

def main():
    parser = argparse.ArgumentParser(description="Manage SSH & Remote Desktop Access securely")
    subparsers = parser.add_subparsers(dest="command")
    
    # Read sub-command
    subparsers.add_parser("read")
    
    # Write sub-command
    write_p = subparsers.add_parser("write")
    write_p.add_argument("--json", required=True, help="JSON overrides for Remote Settings")
    
    args = parser.parse_args()
    
    if args.command == "read":
        # 1. Read SSH configs
        ssh_config = read_ssh_config()
        
        # 2. Get SSH service status
        ssh_active = False
        ssh_enabled = False
        try:
            res_active = subprocess.run(["systemctl", "is-active", "sshd.service"], capture_output=True, text=True)
            ssh_active = res_active.stdout.strip() == "active"
            res_enabled = subprocess.run(["systemctl", "is-enabled", "sshd.service"], capture_output=True, text=True)
            ssh_enabled = res_enabled.stdout.strip() == "enabled" or res_enabled.stdout.strip() == "enabled-runtime"
        except Exception:
            pass
            
        # 3. Read RDP/VNC status (wayvnc user service and krdp user service)
        wayvnc_active, wayvnc_enabled = get_user_service_status("wayvnc.service")
        # KDE KRDP server
        krdp_active, krdp_enabled = get_user_service_status("app-org.kde.krdpserver.service")
        
        # 4. Get active socket sessions
        sessions = get_active_sessions(
            ssh_port=ssh_config["port"],
            wayvnc_port=5900,
            rdp_port=3389
        )
        
        print(json.dumps({
            "ssh": {
                "active": ssh_active,
                "enabled": ssh_enabled,
                "port": ssh_config["port"],
                "password_auth": ssh_config["password_auth"],
                "pubkey_auth": ssh_config["pubkey_auth"]
            },
            "sharing": {
                "wayvnc_active": wayvnc_active,
                "wayvnc_enabled": wayvnc_enabled,
                "wayvnc_port": 5900,
                "rdp_active": krdp_active,
                "rdp_enabled": krdp_enabled,
                "rdp_port": 3389
            },
            "sessions": sessions
        }))
        
    elif args.command == "write":
        try:
            overrides = json.loads(args.json)
        except Exception as e:
            print(json.dumps({"success": False, "error": f"Invalid JSON format: {str(e)}"}))
            sys.exit(1)
            
        # Keep only valid ssh values to protect files
        ssh_port = overrides.get("port")
        password_auth = overrides.get("password_auth")
        pubkey_auth = overrides.get("pubkey_auth")
        
        ssh_active = overrides.get("ssh_service_active")
        ssh_enabled = overrides.get("ssh_service_enabled")
        
        wayvnc_active = overrides.get("wayvnc_service_active")
        wayvnc_enabled = overrides.get("wayvnc_service_enabled")
        
        rdp_active = overrides.get("rdp_service_active")
        rdp_enabled = overrides.get("rdp_service_enabled")
        
        # 1. Update SSH override file (requires root via pkexec)
        if ssh_port is not None or password_auth is not None or pubkey_auth is not None:
            if os.getuid() != 0:
                print(json.dumps({"success": False, "error": "Root privileges required to update SSH configuration"}))
                sys.exit(1)
                
            try:
                override_file = "/etc/ssh/sshd_config.d/99-quickshell-remote.conf"
                existing = {}
                if os.path.exists(override_file):
                    with open(override_file, "r") as f:
                        for line in f:
                            line = line.strip()
                            if line and not line.startswith("#") and " " in line:
                                k, v = line.split(None, 1)
                                existing[k.lower()] = v
                
                if ssh_port is not None:
                    try:
                        port_int = int(ssh_port)
                        if 1 <= port_int <= 65535:
                            existing["port"] = str(port_int)
                        else:
                            raise ValueError
                    except ValueError:
                        print(json.dumps({"success": False, "error": f"Invalid port number: {ssh_port}"}))
                        sys.exit(1)
                        
                if password_auth is not None:
                    existing["passwordauthentication"] = "yes" if password_auth else "no"
                if pubkey_auth is not None:
                    existing["pubkeyauthentication"] = "yes" if pubkey_auth else "no"
                    
                os.makedirs(os.path.dirname(override_file), exist_ok=True)
                with open(override_file, "w") as f:
                    f.write("# Generated by Quickshell Remote Settings. Do not edit.\n")
                    if "port" in existing:
                        f.write(f"Port {existing['port']}\n")
                    if "passwordauthentication" in existing:
                        f.write(f"PasswordAuthentication {existing['passwordauthentication']}\n")
                    if "pubkeyauthentication" in existing:
                        f.write(f"PubkeyAuthentication {existing['pubkeyauthentication']}\n")
            except Exception as e:
                print(json.dumps({"success": False, "error": f"Failed to write ssh override file: {str(e)}"}))
                sys.exit(1)
                
        # 2. Control SSH systemd service
        if ssh_enabled is not None or ssh_active is not None:
            if os.getuid() != 0:
                print(json.dumps({"success": False, "error": "Root privileges required to manage SSH service"}))
                sys.exit(1)
            try:
                if ssh_enabled is not None:
                    subprocess.run(["systemctl", "enable" if ssh_enabled else "disable", "sshd.service"], check=True)
                if ssh_active is not None:
                    subprocess.run(["systemctl", "start" if ssh_active else "stop", "sshd.service"], check=True)
            except Exception as e:
                print(json.dumps({"success": False, "error": f"Failed to modify sshd system service: {str(e)}"}))
                sys.exit(1)

        # Restart sshd if config changed and sshd is currently active
        if (ssh_port is not None or password_auth is not None or pubkey_auth is not None) and ssh_active != False:
            try:
                res = subprocess.run(["systemctl", "is-active", "sshd.service"], capture_output=True, text=True)
                if res.stdout.strip() == "active":
                    subprocess.run(["systemctl", "restart", "sshd.service"], check=True)
            except Exception:
                pass

        # 3. Control User services (wayvnc and krdp)
        if wayvnc_active is not None or wayvnc_enabled is not None:
            set_user_service_status("wayvnc.service", active=wayvnc_active, enabled=wayvnc_enabled)
            
        if rdp_active is not None or rdp_enabled is not None:
            set_user_service_status("app-org.kde.krdpserver.service", active=rdp_active, enabled=rdp_enabled)
            
        print(json.dumps({"success": True}))
        
    else:
        parser.print_help()
        sys.exit(1)

if __name__ == "__main__":
    main()
