#!/usr/bin/env python3
import sys
import os
import json
import subprocess
import tempfile
import re

def run_cmd(cmd):
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, check=True)
        return res.stdout.strip(), 0
    except subprocess.CalledProcessError as e:
        return e.stderr.strip() or e.stdout.strip(), e.returncode
    except Exception as e:
        return str(e), -1

def list_vpns():
    stdout, code = run_cmd(["nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE", "connection", "show"])
    if code != 0:
        return []
    
    vpns = []
    lines = stdout.splitlines()
    for line in lines:
        parts = line.split(":")
        if len(parts) >= 4:
            name, uuid, conn_type, active = parts[0], parts[1], parts[2], parts[3]
            if conn_type in ("vpn", "wireguard"):
                subtype = "WireGuard" if conn_type == "wireguard" else "VPN"
                if conn_type == "vpn":
                    srv_out, srv_code = run_cmd(["nmcli", "-g", "vpn.service-type", "connection", "show", uuid])
                    if srv_code == 0 and srv_out:
                        srv = srv_out.lower()
                        if "openvpn" in srv:
                            subtype = "OpenVPN"
                        elif "l2tp" in srv:
                            subtype = "L2TP"
                        elif "openconnect" in srv:
                            subtype = "Cisco (OpenConnect)"
                        elif "vpnc" in srv:
                            subtype = "Cisco (VPNC)"
                        elif "strongswan" in srv:
                            subtype = "StrongSwan"
                        else:
                            subtype = srv.split(".")[-1].capitalize()
                
                vpns.append({
                    "name": name,
                    "uuid": uuid,
                    "type": conn_type,
                    "subtype": subtype,
                    "active": active == "yes"
                })
    return vpns

def toggle_vpn(uuid, current_active):
    action = "down" if current_active else "up"
    stdout, code = run_cmd(["nmcli", "connection", action, uuid])
    return {
        "success": code == 0,
        "message": stdout
    }

def import_wireguard(file_path):
    if not os.path.exists(file_path):
        return {"success": False, "message": "File does not exist."}
    
    stdout, code = run_cmd(["nmcli", "connection", "import", "type", "wireguard", "file", file_path])
    return {
        "success": code == 0,
        "message": stdout
    }

def create_wireguard(name, address, dns, private_key, public_key, endpoint, allowed_ips):
    conf_content = f"""[Interface]
PrivateKey = {private_key}
Address = {address}
"""
    if dns:
        conf_content += f"DNS = {dns}\n"
        
    conf_content += f"""
[Peer]
PublicKey = {public_key}
AllowedIPs = {allowed_ips}
"""
    if endpoint:
        conf_content += f"Endpoint = {endpoint}\n"
        
    with tempfile.NamedTemporaryFile(suffix=".conf", mode="w", delete=False) as f:
        f.write(conf_content)
        temp_name = f.name
        
    try:
        stdout, code = run_cmd(["nmcli", "connection", "import", "type", "wireguard", "file", temp_name])
        if code == 0:
            match = re.search(r"Connection '([^']+)' \(([^)]+)\)", stdout)
            if match:
                uuid = match.group(2)
                rename_out, rename_code = run_cmd(["nmcli", "connection", "modify", uuid, "connection.id", name])
                if rename_code == 0:
                    return {"success": True, "message": f"WireGuard profile '{name}' created successfully!"}
                else:
                    return {"success": True, "message": f"WireGuard profile imported, but failed to rename: {rename_out}"}
            return {"success": True, "message": "WireGuard profile imported successfully!"}
        else:
            return {"success": False, "message": stdout}
    finally:
        if os.path.exists(temp_name):
            os.remove(temp_name)

def get_proxy():
    enabled = False
    proxy_type = "HTTP"
    host = ""
    port = "8080"
    bypass = "localhost,127.0.0.1"
    
    path = os.path.expanduser("~/.config/environment.d/10-proxy.conf")
    lines = []
    if os.path.exists(path):
        with open(path, "r") as f:
            lines = f.readlines()
    else:
        pam_path = os.path.expanduser("~/.pam_environment")
        if os.path.exists(pam_path):
            with open(pam_path, "r") as f:
                lines = f.readlines()
                
    for line in lines:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        
        parts = []
        if "=" in line:
            if " DEFAULT=" in line:
                parts = line.split(" DEFAULT=", 1)
            elif " OVERRIDE=" in line:
                parts = line.split(" OVERRIDE=", 1)
            else:
                parts = line.split("=", 1)
                
        if len(parts) == 2:
            key = parts[0].strip()
            val = parts[1].strip().strip('"').strip("'")
            
            if key in ("http_proxy", "HTTP_PROXY") and val:
                enabled = True
                try:
                    from urllib.parse import urlparse
                    url_to_parse = val if "://" in val else "http://" + val
                    parsed = urlparse(url_to_parse)
                    host = parsed.hostname or ""
                    port = str(parsed.port) if parsed.port else "8080"
                    
                    if parsed.scheme.startswith("socks5"):
                        proxy_type = "SOCKS5"
                    elif parsed.scheme.startswith("https"):
                        proxy_type = "HTTPS"
                    else:
                        proxy_type = "HTTP"
                except Exception:
                    pass
            elif key in ("no_proxy", "NO_PROXY"):
                bypass = val
                
    if not host:
        val = os.environ.get("http_proxy") or os.environ.get("HTTP_PROXY")
        if val:
            enabled = True
            try:
                from urllib.parse import urlparse
                url_to_parse = val if "://" in val else "http://" + val
                parsed = urlparse(url_to_parse)
                host = parsed.hostname or ""
                port = str(parsed.port) if parsed.port else "8080"
                if parsed.scheme.startswith("socks5"):
                    proxy_type = "SOCKS5"
                elif parsed.scheme.startswith("https"):
                    proxy_type = "HTTPS"
                else:
                    proxy_type = "HTTP"
            except Exception:
                pass
        bypass = os.environ.get("no_proxy") or os.environ.get("NO_PROXY") or bypass
        
    return {
        "enabled": enabled,
        "type": proxy_type,
        "host": host,
        "port": port,
        "bypass": bypass
    }

def set_proxy(enabled_str, proxy_type, host, port, bypass):
    enabled = enabled_str.lower() in ("true", "1", "yes")
    
    env_vars = {}
    if enabled and host and port:
        schema = "http"
        if proxy_type == "SOCKS5":
            schema = "socks5h"
        elif proxy_type == "HTTPS":
            schema = "https"
            
        proxy_url = f"{schema}://{host}:{port}"
        
        env_vars = {
            "http_proxy": proxy_url,
            "https_proxy": proxy_url,
            "ftp_proxy": proxy_url,
            "all_proxy": proxy_url,
            "no_proxy": bypass,
            "HTTP_PROXY": proxy_url,
            "HTTPS_PROXY": proxy_url,
            "FTP_PROXY": proxy_url,
            "ALL_PROXY": proxy_url,
            "NO_PROXY": bypass
        }
    else:
        env_vars = {
            "http_proxy": "",
            "https_proxy": "",
            "ftp_proxy": "",
            "all_proxy": "",
            "no_proxy": "",
            "HTTP_PROXY": "",
            "HTTPS_PROXY": "",
            "FTP_PROXY": "",
            "ALL_PROXY": "",
            "NO_PROXY": ""
        }
        
    env_dir = os.path.expanduser("~/.config/environment.d")
    os.makedirs(env_dir, exist_ok=True)
    env_file = os.path.join(env_dir, "10-proxy.conf")
    
    try:
        with open(env_file, "w") as f:
            f.write("# --- QUICKSHELL PROXY CONFIG ---\n")
            if enabled:
                for k, v in env_vars.items():
                    f.write(f'{k}="{v}"\n')
            f.write("# --- END PROXY CONFIG ---\n")
    except Exception as e:
        return {"success": False, "message": f"Failed to write systemd environment.d: {str(e)}"}
        
    pam_file = os.path.expanduser("~/.pam_environment")
    pam_lines = []
    if os.path.exists(pam_file):
        try:
            with open(pam_file, "r") as f:
                pam_lines = f.readlines()
        except Exception:
            pass
            
    proxy_keys = {"http_proxy", "https_proxy", "ftp_proxy", "all_proxy", "no_proxy",
                  "HTTP_PROXY", "HTTPS_PROXY", "FTP_PROXY", "ALL_PROXY", "NO_PROXY"}
    
    new_pam_lines = []
    for line in pam_lines:
        line_stripped = line.strip()
        is_proxy_key = False
        for pk in proxy_keys:
            if line_stripped.startswith(pk + "=") or line_stripped.startswith(pk + " DEFAULT=") or line_stripped.startswith(pk + " OVERRIDE="):
                is_proxy_key = True
                break
        if not is_proxy_key:
            new_pam_lines.append(line)
            
    if enabled:
        for k, v in env_vars.items():
            new_pam_lines.append(f'{k} DEFAULT="{v}"\n')
            
    try:
        with open(pam_file, "w") as f:
            f.writelines(new_pam_lines)
    except Exception:
        pass

    for shell_config in ("~/.bashrc", "~/.zshrc"):
        config_path = os.path.expanduser(shell_config)
        if os.path.exists(config_path):
            try:
                with open(config_path, "r") as f:
                    content = f.read()
            except Exception:
                continue
                
            pattern = r"# --- QUICKSHELL PROXY CONFIG ---.*?# --- END PROXY CONFIG ---"
            content = re.sub(pattern, "", content, flags=re.DOTALL).strip()
            
            if enabled:
                block = "\n\n# --- QUICKSHELL PROXY CONFIG ---\n"
                for k, v in env_vars.items():
                    block += f'export {k}="{v}"\n'
                block += "# --- END PROXY CONFIG ---\n"
                content += block
                
            try:
                with open(config_path, "w") as f:
                    f.write(content + "\n")
            except Exception:
                pass
                
    return {
        "success": True,
        "message": "Proxy configuration updated successfully! Environment variables written to ~/.config/environment.d/10-proxy.conf, ~/.pam_environment, ~/.bashrc, and ~/.zshrc."
    }

def main():
    if len(sys.argv) < 2:
        print(json.dumps({"success": False, "message": "No command specified."}))
        return

    cmd = sys.argv[1]
    if cmd == "list":
        vpns = list_vpns()
        print(json.dumps(vpns))
    elif cmd == "toggle":
        if len(sys.argv) < 4:
            print(json.dumps({"success": False, "message": "UUID and current state required."}))
            return
        uuid = sys.argv[2]
        current_active = sys.argv[3].lower() in ("true", "1", "yes")
        res = toggle_vpn(uuid, current_active)
        print(json.dumps(res))
    elif cmd == "import":
        if len(sys.argv) < 3:
            print(json.dumps({"success": False, "message": "File path required."}))
            return
        file_path = sys.argv[2]
        res = import_wireguard(file_path)
        print(json.dumps(res))
    elif cmd == "create-wg":
        if len(sys.argv) < 9:
            print(json.dumps({"success": False, "message": "Name, address, dns, private_key, public_key, endpoint, and allowed_ips required."}))
            return
        name = sys.argv[2]
        address = sys.argv[3]
        dns = sys.argv[4]
        private_key = sys.argv[5]
        public_key = sys.argv[6]
        endpoint = sys.argv[7]
        allowed_ips = sys.argv[8]
        res = create_wireguard(name, address, dns, private_key, public_key, endpoint, allowed_ips)
        print(json.dumps(res))
    elif cmd == "get-proxy":
        res = get_proxy()
        print(json.dumps(res))
    elif cmd == "set-proxy":
        if len(sys.argv) < 7:
            print(json.dumps({"success": False, "message": "Enabled, type, host, port, and bypass required."}))
            return
        enabled = sys.argv[2]
        proxy_type = sys.argv[3]
        host = sys.argv[4]
        port = sys.argv[5]
        bypass = sys.argv[6]
        res = set_proxy(enabled, proxy_type, host, port, bypass)
        print(json.dumps(res))
    else:
        print(json.dumps({"success": False, "message": f"Unknown command: {cmd}"}))

if __name__ == "__main__":
    main()
