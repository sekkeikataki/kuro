#!/usr/bin/env python3
import sys
import os
import json
import re
import argparse
import subprocess
import socket
import threading

# Security helper: validate pathways and avoid shell injection
def is_safe_path(path):
    if not path:
        return False
    # Avoid path traversal
    if ".." in path:
        return False
    # Standard linux path characters
    return bool(re.match(r'^[a-zA-Z0-9_\-\/\.\@\:]+$', path))

def get_mounts():
    """Parse currently active network mounts from /proc/mounts."""
    mounts = []
    network_types = {"cifs", "nfs", "nfs4", "fuse.sshfs", "sshfs"}
    
    try:
        with open("/proc/mounts", "r") as f:
            for line in f:
                parts = line.strip().split()
                if len(parts) >= 4:
                    source = parts[0]
                    mountpoint = parts[1]
                    fstype = parts[2]
                    options = parts[3]
                    
                    # Check if it is a network filesystem
                    if fstype in network_types or "sshfs" in fstype or "sshfs" in source:
                        type_mapped = "samba" if fstype == "cifs" else ("nfs" if "nfs" in fstype else "sshfs")
                        mounts.append({
                            "source": source,
                            "mountpoint": mountpoint,
                            "type": type_mapped,
                            "options": options,
                            "active": True
                        })
    except Exception as e:
        sys.stderr.write(f"Error reading /proc/mounts: {str(e)}\n")
        
    return mounts

def get_configured_fstab():
    """Parse network shares defined in /etc/fstab."""
    configured = []
    network_types = {"cifs", "nfs", "nfs4", "fuse.sshfs", "sshfs"}
    
    try:
        if os.path.exists("/etc/fstab"):
            with open("/etc/fstab", "r") as f:
                for line in f:
                    line = line.strip()
                    if not line or line.startswith("#"):
                        continue
                    parts = line.split()
                    if len(parts) >= 4:
                        source = parts[0]
                        mountpoint = parts[1]
                        fstype = parts[2]
                        options = parts[3]
                        
                        is_network = False
                        type_mapped = ""
                        
                        if fstype in network_types:
                            is_network = True
                            type_mapped = "samba" if fstype == "cifs" else ("nfs" if "nfs" in fstype else "sshfs")
                        elif source.startswith("//") or ":" in source or "sshfs#" in source:
                            is_network = True
                            if source.startswith("//"):
                                type_mapped = "samba"
                            elif "sshfs" in source or "sshfs" in fstype:
                                type_mapped = "sshfs"
                            else:
                                type_mapped = "nfs"
                                
                        if is_network:
                            configured.append({
                                "source": source,
                                "mountpoint": mountpoint,
                                "type": type_mapped,
                                "options": options,
                                "write_mode": "fstab",
                                "active": False # will be updated if also in /proc/mounts
                            })
    except Exception as e:
        sys.stderr.write(f"Error reading fstab: {str(e)}\n")
        
    return configured

def get_configured_systemd():
    """Search for systemd mount units representing network shares."""
    configured = []
    systemd_dir = "/etc/systemd/system"
    
    try:
        if os.path.exists(systemd_dir):
            for file in os.listdir(systemd_dir):
                if file.endswith(".mount"):
                    filepath = os.path.join(systemd_dir, file)
                    if os.path.isfile(filepath):
                        with open(filepath, "r") as f:
                            content = f.read()
                            
                        # Parse INI-like systemd mount unit
                        what = re.search(r'^\s*What\s*=\s*(.+)$', content, re.MULTILINE)
                        where = re.search(r'^\s*Where\s*=\s*(.+)$', content, re.MULTILINE)
                        fstype = re.search(r'^\s*Type\s*=\s*(.+)$', content, re.MULTILINE)
                        options = re.search(r'^\s*Options\s*=\s*(.+)$', content, re.MULTILINE)
                        
                        if what and where:
                            source = what.group(1).strip()
                            mountpoint = where.group(1).strip()
                            t = fstype.group(1).strip() if fstype else "nfs"
                            opts = options.group(1).strip() if options else ""
                            
                            type_mapped = "samba" if t == "cifs" else ("nfs" if "nfs" in t else "sshfs")
                            configured.append({
                                "source": source,
                                "mountpoint": mountpoint,
                                "type": type_mapped,
                                "options": opts,
                                "write_mode": "systemd",
                                "active": False
                            })
    except Exception as e:
        sys.stderr.write(f"Error reading systemd mount units: {str(e)}\n")
        
    return configured

def check_port(ip, port, results, protocol):
    """Attempt a quick TCP handshake to check if port is open."""
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        s.settimeout(0.25)
        result = s.connect_ex((ip, port))
        if result == 0:
            results.append({"host": ip, "type": protocol, "port": port})
        s.close()
    except Exception:
        pass

def discover_network_shares():
    """Discover network hosts and probe them for Samba, NFS, and SSHFS."""
    discovered = []
    ips = set()
    
    # 1. Parse active IP neighbors
    try:
        res = subprocess.run(["ip", "neighbor", "show"], capture_output=True, text=True, timeout=2.0)
        for line in res.stdout.splitlines():
            parts = line.split()
            if len(parts) >= 1:
                ip = parts[0]
                if re.match(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$', ip):
                    ips.add(ip)
    except Exception:
        pass
        
    # 2. Parse /etc/hosts for known local hosts
    try:
        if os.path.exists("/etc/hosts"):
            with open("/etc/hosts", "r") as f:
                for line in f:
                    line = line.strip()
                    if line and not line.startswith("#"):
                        parts = line.split()
                        if parts and re.match(r'^\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}$', parts[0]):
                            ips.add(parts[0])
    except Exception:
        pass
        
    # Fallback to localhost if no neighbors found
    ips.add("127.0.0.1")
    
    # Remove gateway or specific interface broadcasts if needed, but keeping it simple is robust.
    # Quick multithreaded port scan for 445 (Samba), 2049 (NFS), 22 (SSH)
    threads = []
    port_results = []
    ports = {
        445: "samba",
        2049: "nfs",
        22: "sshfs"
    }
    
    for ip in ips:
        for port, proto in ports.items():
            t = threading.Thread(target=check_port, args=(ip, port, port_results, proto))
            threads.append(t)
            t.start()
            
    for t in threads:
        t.join(timeout=0.6)
        
    # Query details for found hosts
    for r in port_results:
        ip = r["host"]
        if r["type"] == "samba":
            # Probe Samba shares via smbclient
            try:
                cmd = ["smbclient", "-L", ip, "-N", "-g"]
                res = subprocess.run(cmd, capture_output=True, text=True, timeout=1.5)
                shares_found = False
                for line in res.stdout.splitlines():
                    if line.startswith("Disk|"):
                        parts = line.split("|")
                        if len(parts) >= 2:
                            shares_found = True
                            discovered.append({
                                "host": ip,
                                "type": "samba",
                                "name": f"//{ip}/{parts[1]}",
                                "description": parts[2] if len(parts) > 2 and parts[2] else "Samba Disk Share"
                            })
                if not shares_found:
                    discovered.append({
                        "host": ip,
                        "type": "samba",
                        "name": f"//{ip}/share",
                        "description": "Samba Host (Shares hidden or login required)"
                    })
            except Exception:
                discovered.append({
                    "host": ip,
                    "type": "samba",
                    "name": f"//{ip}/share",
                    "description": "Samba Network Server"
                })
        elif r["type"] == "nfs":
            # For NFS, try to fetch export list using showmount if possible
            # But since showmount isn't available, we suggest a default path
            discovered.append({
                "host": ip,
                "type": "nfs",
                "name": f"{ip}:/srv/nfs",
                "description": "NFS Shared Directory"
            })
        elif r["type"] == "sshfs":
            discovered.append({
                "host": ip,
                "type": "sshfs",
                "name": f"sekkei@{ip}:/home/sekkei",
                "description": "SSH/SFTP Secure Access"
            })
            
    return discovered

def add_share(source, mountpoint, fstype, username=None, password=None, options=None, write_mode="fstab"):
    """Write network share setup securely to fstab or systemd."""
    if os.getuid() != 0:
        return {"success": False, "error": "Root privileges (pkexec) required to write configuration files."}
        
    if not is_safe_path(mountpoint):
        return {"success": False, "error": f"Invalid or unsafe mount point path: '{mountpoint}'"}
        
    # 1. Create mountpoint directory if not exists
    try:
        os.makedirs(mountpoint, exist_ok=True)
    except Exception as e:
        return {"success": False, "error": f"Failed to create mount point directory: {str(e)}"}
        
    # Clean source format based on type
    if fstype == "samba" and not source.startswith("//"):
        source = "//" + source.replace(":", "/")
    elif fstype == "nfs" and source.startswith("//"):
        source = source.replace("//", "").replace("/", ":", 1)
        
    # Map filesystem type
    fs_type_str = "cifs" if fstype == "samba" else ("nfs" if fstype == "nfs" else "fuse.sshfs")
    
    # 2. Build options
    opt_list = []
    if options:
        opt_list.append(options)
    else:
        # sensical robust defaults
        if fstype == "samba":
            if username or password:
                # Setup credentials file securely
                escaped_mp = mountpoint.replace("/", "_").strip("_")
                creds_dir = "/etc/samba"
                creds_path = os.path.join(creds_dir, f"credentials-{escaped_mp}")
                try:
                    os.makedirs(creds_dir, exist_ok=True)
                    with open(creds_path, "w") as cf:
                        cf.write(f"username={username or 'guest'}\n")
                        if password:
                            cf.write(f"password={password}\n")
                    os.chmod(creds_path, 0o600)
                    opt_list.append(f"credentials={creds_path}")
                except Exception as ce:
                    return {"success": False, "error": f"Failed to write credentials file: {str(ce)}"}
            else:
                opt_list.append("guest")
            opt_list.extend(["uid=1000", "gid=1000", "iocharset=utf8", "x-systemd.automount", "_netdev", "nofail"])
        elif fstype == "nfs":
            opt_list.extend(["defaults", "_netdev", "x-systemd.automount", "nofail"])
        elif fstype == "sshfs":
            opt_list.extend(["defaults", "_netdev", "allow_other", "reconnect", "x-systemd.automount", "nofail", "IdentityFile=/home/sekkei/.ssh/id_rsa"])
            
    opt_str = ",".join(opt_list)
    
    if write_mode == "fstab":
        try:
            # Check if mountpoint already exists in fstab
            lines = []
            fstab_path = "/etc/fstab"
            if os.path.exists(fstab_path):
                with open(fstab_path, "r") as f:
                    for line in f:
                        parts = line.strip().split()
                        if len(parts) >= 2 and parts[1] == mountpoint:
                            # Skip/replace old config for same mountpoint
                            continue
                        lines.append(line)
                        
            # Append new mount rule
            fstab_line = f"{source}\t{mountpoint}\t{fs_type_str}\t{opt_str}\t0\t0\n"
            lines.append(fstab_line)
            
            with open(fstab_path, "w") as f:
                f.writelines(lines)
                
            # Trigger systemd generator refresh
            subprocess.run(["systemctl", "daemon-reload"])
            return {"success": True}
        except Exception as e:
            return {"success": False, "error": f"Failed to write to /etc/fstab: {str(e)}"}
            
    elif write_mode == "systemd":
        try:
            # Escape path for systemd filename
            res = subprocess.run(["systemd-escape", "--suffix=mount", "-p", mountpoint], capture_output=True, text=True, check=True)
            unit_name = res.stdout.strip()
            unit_path = os.path.join("/etc/systemd/system", unit_name)
            
            # Write .mount unit
            unit_content = f"""[Unit]
Description=Quickshell Mount for {mountpoint}
After=network-online.target
Wants=network-online.target

[Mount]
What={source}
Where={mountpoint}
Type={fs_type_str}
Options={opt_str}

[Install]
WantedBy=multi-user.target
"""
            with open(unit_path, "w") as uf:
                uf.write(unit_content)
                
            # Create matching .automount unit for premium on-demand mounting experience
            automount_name = unit_name.replace(".mount", ".automount")
            automount_path = os.path.join("/etc/systemd/system", automount_name)
            automount_content = f"""[Unit]
Description=Quickshell Automount for {mountpoint}

[Automount]
Where={mountpoint}

[Install]
WantedBy=multi-user.target
"""
            with open(automount_path, "w") as af:
                af.write(automount_content)
                
            # Reload, enable and start automount
            subprocess.run(["systemctl", "daemon-reload"])
            subprocess.run(["systemctl", "enable", automount_name])
            subprocess.run(["systemctl", "start", automount_name])
            
            return {"success": True}
        except Exception as e:
            return {"success": False, "error": f"Failed to create systemd mount unit: {str(e)}"}
            
    return {"success": False, "error": f"Unknown write mode: '{write_mode}'"}

def remove_share(mountpoint):
    """Remove share configuration from fstab or systemd and clean up."""
    if os.getuid() != 0:
        return {"success": False, "error": "Root privileges (pkexec) required to remove configuration."}
        
    if not is_safe_path(mountpoint):
        return {"success": False, "error": f"Invalid or unsafe mount point path: '{mountpoint}'"}
        
    # Unmount first
    subprocess.run(["umount", "-l", mountpoint])
    
    errors = []
    
    # 1. Try removing from fstab
    fstab_path = "/etc/fstab"
    fstab_updated = False
    try:
        if os.path.exists(fstab_path):
            lines = []
            with open(fstab_path, "r") as f:
                for line in f:
                    parts = line.strip().split()
                    if len(parts) >= 2 and parts[1] == mountpoint:
                        fstab_updated = True
                        continue
                    lines.append(line)
            if fstab_updated:
                with open(fstab_path, "w") as f:
                    f.writelines(lines)
    except Exception as e:
        errors.append(f"fstab removal error: {str(e)}")
        
    # 2. Try removing systemd mount files
    try:
        res = subprocess.run(["systemd-escape", "--suffix=mount", "-p", mountpoint], capture_output=True, text=True)
        if res.returncode == 0:
            unit_name = res.stdout.strip()
            unit_path = os.path.join("/etc/systemd/system", unit_name)
            automount_name = unit_name.replace(".mount", ".automount")
            automount_path = os.path.join("/etc/systemd/system", automount_name)
            
            if os.path.exists(automount_path):
                subprocess.run(["systemctl", "stop", automount_name])
                subprocess.run(["systemctl", "disable", automount_name])
                os.remove(automount_path)
                
            if os.path.exists(unit_path):
                subprocess.run(["systemctl", "stop", unit_name])
                subprocess.run(["systemctl", "disable", unit_name])
                os.remove(unit_path)
    except Exception as e:
        errors.append(f"systemd removal error: {str(e)}")
        
    # 3. Delete matching credentials file if it exists
    try:
        escaped_mp = mountpoint.replace("/", "_").strip("_")
        creds_path = f"/etc/samba/credentials-{escaped_mp}"
        if os.path.exists(creds_path):
            os.remove(creds_path)
    except Exception as e:
        errors.append(f"Credentials cleanup error: {str(e)}")
        
    # 4. Try removing empty mountpoint directory
    try:
        if os.path.exists(mountpoint) and not os.listdir(mountpoint):
            os.rmdir(mountpoint)
    except Exception:
        pass # Not critical if it fails because it's not empty or locked
        
    subprocess.run(["systemctl", "daemon-reload"])
    
    if errors:
        return {"success": False, "error": "; ".join(errors)}
    return {"success": True}

def mount_share(mountpoint):
    """Mount a share by path or systemd unit."""
    if not is_safe_path(mountpoint):
        return {"success": False, "error": "Invalid mount point."}
        
    # Check if systemd unit exists
    try:
        res = subprocess.run(["systemd-escape", "--suffix=mount", "-p", mountpoint], capture_output=True, text=True)
        unit_name = res.stdout.strip()
        unit_path = os.path.join("/etc/systemd/system", unit_name)
        if os.path.exists(unit_path):
            # Mount via systemd
            cmd = ["systemctl", "start", unit_name]
        else:
            # Mount via general mount command
            cmd = ["mount", mountpoint]
            
        m_res = subprocess.run(cmd, capture_output=True, text=True)
        if m_res.returncode == 0:
            return {"success": True}
        else:
            err = m_res.stderr.strip() or m_res.stdout.strip() or f"mount exited with {m_res.returncode}"
            return {"success": False, "error": err}
    except Exception as e:
        return {"success": False, "error": str(e)}

def unmount_share(mountpoint):
    """Unmount a share using lazy unmount to prevent hangs."""
    if not is_safe_path(mountpoint):
        return {"success": False, "error": "Invalid mount point."}
        
    try:
        # Check systemd automount status if applicable
        res = subprocess.run(["systemd-escape", "--suffix=mount", "-p", mountpoint], capture_output=True, text=True)
        unit_name = res.stdout.strip()
        unit_path = os.path.join("/etc/systemd/system", unit_name)
        
        # We always run a lazy unmount which is safer against offline shares
        cmd = ["umount", "-l", mountpoint]
        m_res = subprocess.run(cmd, capture_output=True, text=True)
        
        if os.path.exists(unit_path):
            subprocess.run(["systemctl", "stop", unit_name])
            
        if m_res.returncode == 0:
            return {"success": True}
        else:
            err = m_res.stderr.strip() or m_res.stdout.strip() or f"umount exited with {m_res.returncode}"
            return {"success": False, "error": err}
    except Exception as e:
        return {"success": False, "error": str(e)}

def main():
    parser = argparse.ArgumentParser(description="Manage Network Shares & Mounts securely")
    subparsers = parser.add_subparsers(dest="command")
    
    # Read/List sub-command
    subparsers.add_parser("read")
    
    # Add sub-command
    add_p = subparsers.add_parser("add")
    add_p.add_argument("--source", required=True, help="Network share remote path")
    add_p.add_argument("--mountpoint", required=True, help="Local mount directory")
    add_p.add_argument("--type", required=True, choices=["samba", "nfs", "sshfs"], help="Filesystem type")
    add_p.add_argument("--write-mode", default="fstab", choices=["fstab", "systemd"], help="Storage strategy")
    add_p.add_argument("--username", help="Samba credential user")
    add_p.add_argument("--password", help="Samba credential secret")
    add_p.add_argument("--options", help="Custom mount options override")
    
    # Remove sub-command
    rem_p = subparsers.add_parser("remove")
    rem_p.add_argument("--mountpoint", required=True, help="Local mount directory to clear")
    
    # Mount/Unmount commands
    mnt_p = subparsers.add_parser("mount")
    mnt_p.add_argument("--mountpoint", required=True)
    
    umnt_p = subparsers.add_parser("unmount")
    umnt_p.add_argument("--mountpoint", required=True)
    
    args = parser.parse_args()
    
    if args.command == "read":
        mounts = get_mounts()
        configured_fstab = get_configured_fstab()
        configured_systemd = get_configured_systemd()
        
        # Merge configured lists
        configured = {c["mountpoint"]: c for c in configured_fstab}
        for c in configured_systemd:
            configured[c["mountpoint"]] = c
            
        # Cross reference active mounts to mark configured items active
        active_mp = {m["mountpoint"]: m for m in mounts}
        for mp, c in configured.items():
            if mp in active_mp:
                c["active"] = True
                
        # Also find configured items not in active mounts list to append to mounts as inactive
        # Or keep them separate for QML display. We'll return them structured.
        discovered = discover_network_shares()
        
        print(json.dumps({
            "mounts": mounts,
            "configured": list(configured.values()),
            "discovered": discovered
        }))
        
    elif args.command == "add":
        res = add_share(
            source=args.source,
            mountpoint=args.mountpoint,
            fstype=args.type,
            username=args.username,
            password=args.password,
            options=args.options,
            write_mode=args.write_mode
        )
        print(json.dumps(res))
        if not res["success"]:
            sys.exit(1)
            
    elif args.command == "remove":
        res = remove_share(args.mountpoint)
        print(json.dumps(res))
        if not res["success"]:
            sys.exit(1)
            
    elif args.command == "mount":
        res = mount_share(args.mountpoint)
        print(json.dumps(res))
        if not res["success"]:
            sys.exit(1)
            
    elif args.command == "unmount":
        res = unmount_share(args.mountpoint)
        print(json.dumps(res))
        if not res["success"]:
            sys.exit(1)
            
    else:
        parser.print_help()
        sys.exit(1)

if __name__ == "__main__":
    main()
