#!/usr/bin/env python3
import sys
import json
import os
import re
import glob
import pwd
import shutil
import argparse
import subprocess
import configparser

def get_active_dm():
    """Detects which display manager is currently active via systemd."""
    dm_services = ["sddm", "gdm", "lightdm"]
    active_dm = "unknown"
    dm_status = {}
    
    for dm in dm_services:
        try:
            res = subprocess.run(["systemctl", "is-active", f"{dm}.service"], capture_output=True, text=True)
            status = res.stdout.strip()
            dm_status[dm] = status
            if status == "active":
                active_dm = dm
        except Exception:
            dm_status[dm] = "not-found"
            
    # Fallback: check /etc/systemd/system/display-manager.service symlink
    if active_dm == "unknown" and os.path.exists("/etc/systemd/system/display-manager.service"):
        try:
            target = os.path.realpath("/etc/systemd/system/display-manager.service")
            for dm in dm_services:
                if f"{dm}.service" in target:
                    active_dm = dm
                    dm_status[dm] = "enabled"
        except Exception:
            pass
            
    return active_dm, dm_status

def get_sddm_themes():
    """Scans /usr/share/sddm/themes/ for available themes and identifies the active one."""
    themes = []
    active_theme = "breeze"
    
    # Read active theme from SDDM configurations
    theme_files = []
    if os.path.exists("/etc/sddm.conf"):
        theme_files.append("/etc/sddm.conf")
    if os.path.exists("/etc/sddm.conf.d"):
        for f in sorted(os.listdir("/etc/sddm.conf.d")):
            if f.endswith(".conf"):
                theme_files.append(os.path.join("/etc/sddm.conf.d", f))
                
    for path in theme_files:
        try:
            with open(path, "r") as f:
                content = f.read()
            match = re.search(r"^\s*Current\s*=\s*(.+)$", content, re.MULTILINE)
            if match:
                active_theme = match.group(1).strip().strip('"').strip("'")
        except Exception:
            pass
            
    themes_dir = "/usr/share/sddm/themes"
    if os.path.exists(themes_dir):
        for item in sorted(os.listdir(themes_dir)):
            theme_path = os.path.join(themes_dir, item)
            if os.path.isdir(theme_path):
                theme_name = item
                # Check for metadata in theme.conf
                conf_path = os.path.join(theme_path, "theme.conf")
                metadata = {}
                if os.path.exists(conf_path):
                    try:
                        with open(conf_path, "r") as f:
                            conf_content = f.read()
                        # Extract description if available
                        desc_match = re.search(r"^\s*Description\s*=\s*(.+)$", conf_content, re.MULTILINE | re.IGNORECASE)
                        if desc_match:
                            metadata["description"] = desc_match.group(1).strip().strip('"').strip("'")
                    except Exception:
                        pass
                
                themes.append({
                    "id": item,
                    "name": theme_name,
                    "active": item == active_theme,
                    "path": theme_path,
                    "description": metadata.get("description", "SDDM Graphical Theme")
                })
    return themes, active_theme

def get_users():
    """Retrieves all standard user accounts (UID >= 1000)."""
    users = []
    try:
        for p in pwd.getpwall():
            if p.pw_uid >= 1000 and p.pw_uid < 60000 and p.pw_name != "nobody":
                users.append({
                    "username": p.pw_name,
                    "uid": p.pw_uid,
                    "realname": p.pw_gecos.split(',')[0] or p.pw_name
                })
    except Exception as e:
        # Fallback parsing /etc/passwd if pwd fails
        if os.path.exists("/etc/passwd"):
            try:
                with open("/etc/passwd", "r") as f:
                    for line in f:
                        parts = line.strip().split(":")
                        if len(parts) >= 5:
                            uid = int(parts[2])
                            if uid >= 1000 and uid < 60000 and parts[0] != "nobody":
                                users.append({
                                    "username": parts[0],
                                    "uid": uid,
                                    "realname": parts[4].split(',')[0] or parts[0]
                                })
            except Exception:
                pass
    return sorted(users, key=lambda x: x["username"])

def get_sessions():
    """Scans system desktop session configurations for Wayland and X11."""
    sessions = []
    
    # Wayland Sessions
    wayland_dir = "/usr/share/wayland-sessions"
    if os.path.exists(wayland_dir):
        for path in glob.glob(os.path.join(wayland_dir, "*.desktop")):
            id_ = os.path.splitext(os.path.basename(path))[0]
            name = id_.capitalize()
            try:
                cp = configparser.ConfigParser(interpolation=None)
                cp.read(path)
                if "Desktop Entry" in cp:
                    name = cp["Desktop Entry"].get("Name", name)
            except Exception:
                pass
            sessions.append({"id": id_, "name": name, "type": "wayland"})
            
    # X11 Sessions
    x11_dir = "/usr/share/xsessions"
    if os.path.exists(x11_dir):
        for path in glob.glob(os.path.join(x11_dir, "*.desktop")):
            id_ = os.path.splitext(os.path.basename(path))[0]
            name = id_.capitalize()
            try:
                cp = configparser.ConfigParser(interpolation=None)
                cp.read(path)
                if "Desktop Entry" in cp:
                    name = cp["Desktop Entry"].get("Name", name)
            except Exception:
                pass
            sessions.append({"id": id_, "name": name, "type": "x11"})
            
    return sessions

def read_autologin(active_dm):
    """Parses autologin settings depending on the active display manager."""
    enabled = False
    user = ""
    session = ""
    
    if active_dm == "sddm":
        theme_files = []
        if os.path.exists("/etc/sddm.conf"):
            theme_files.append("/etc/sddm.conf")
        if os.path.exists("/etc/sddm.conf.d"):
            for f in sorted(os.listdir("/etc/sddm.conf.d")):
                if f.endswith(".conf"):
                    theme_files.append(os.path.join("/etc/sddm.conf.d", f))
                    
        for path in theme_files:
            try:
                with open(path, "r") as f:
                    content = f.read()
                # Parse [Autologin] section using regex
                sections = re.split(r"^\[(.+)\]", content, flags=re.MULTILINE)
                for i in range(1, len(sections), 2):
                    secname = sections[i].strip()
                    seccontent = sections[i+1]
                    if secname == "Autologin":
                        u_match = re.search(r"^\s*User\s*=\s*(.+)$", seccontent, re.MULTILINE)
                        s_match = re.search(r"^\s*Session\s*=\s*(.+)$", seccontent, re.MULTILINE)
                        if u_match:
                            user = u_match.group(1).strip().strip('"').strip("'")
                        if s_match:
                            session = s_match.group(1).strip().strip('"').strip("'")
                            if session.endswith(".desktop"):
                                session = session[:-8]
            except Exception:
                pass
        if user:
            enabled = True
            
    elif active_dm == "gdm":
        path = "/etc/gdm/custom.conf" if os.path.exists("/etc/gdm/custom.conf") else "/etc/gdm3/custom.conf"
        if os.path.exists(path):
            try:
                with open(path, "r") as f:
                    content = f.read()
                auto_enabled = re.search(r"^\s*AutomaticLoginEnable\s*=\s*(true|false|1|0)$", content, re.MULTILINE | re.IGNORECASE)
                auto_user = re.search(r"^\s*AutomaticLogin\s*=\s*(.+)$", content, re.MULTILINE)
                if auto_enabled and auto_enabled.group(1).lower() in ["true", "1"] and auto_user:
                    enabled = True
                    user = auto_user.group(1).strip()
            except Exception:
                pass
                
    elif active_dm == "lightdm":
        if os.path.exists("/etc/lightdm/lightdm.conf"):
            try:
                with open("/etc/lightdm/lightdm.conf", "r") as f:
                    content = f.read()
                u_match = re.search(r"^\s*autologin-user\s*=\s*(.+)$", content, re.MULTILINE)
                s_match = re.search(r"^\s*autologin-session\s*=\s*(.+)$", content, re.MULTILINE)
                if u_match:
                    user = u_match.group(1).strip()
                    enabled = True
                if s_match:
                    session = s_match.group(1).strip()
            except Exception:
                pass
                
    return {"enabled": enabled, "user": user, "session": session}

def get_active_visuals():
    """Queries current desktop visual parameters (wallpaper, cursors)."""
    wallpaper = ""
    cursor_theme = "default"
    cursor_size = 24
    
    # 1. Query wallpaper via awww query
    try:
        res = subprocess.run(["awww", "query"], capture_output=True, text=True)
        # awww query wraps lines at 80 characters; clean newlines first
        cleaned = res.stdout.replace("\n", "")
        match = re.search(r"currently displaying:\s*image:\s*(.+?)(?::|$)", cleaned)
        if match:
            wallpaper = match.group(1).strip()
    except Exception:
        pass
        
    # Fallback to search /home/sekkei/Pictures/Wallpapers for elite_black_red_ai.png or any active wallpaper
    if not wallpaper:
        wp_fallback = "/home/sekkei/Pictures/Wallpapers/elite_black_red_ai.png"
        if os.path.exists(wp_fallback):
            wallpaper = wp_fallback
        else:
            # find first png/jpg in Pictures/Wallpapers
            paths = glob.glob("/home/sekkei/Pictures/Wallpapers/*.png") + glob.glob("/home/sekkei/Pictures/Wallpapers/*.jpg")
            if paths:
                wallpaper = paths[0]
                
    # 2. Query active cursor theme
    try:
        res = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", "cursor-theme"], capture_output=True, text=True)
        out = res.stdout.strip()
        if out and out != "no such schema" and not out.startswith("Error"):
            cursor_theme = out.strip("'").strip('"')
    except Exception:
        pass
        
    # 3. Query active cursor size
    try:
        res = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", "cursor-size"], capture_output=True, text=True)
        out = res.stdout.strip()
        if out and not out.startswith("Error"):
            cursor_size = int(out)
    except Exception:
        pass
        
    return {
        "active_wallpaper": wallpaper.strip().replace("\n", ""),
        "active_cursor_theme": cursor_theme.strip().replace("\n", ""),
        "active_cursor_size": cursor_size
    }

def update_sddm_theme(theme_name):
    """Updates active SDDM theme in configuration."""
    os.makedirs("/etc/sddm.conf.d", exist_ok=True)
    theme_conf_path = "/etc/sddm.conf.d/theme.conf"
    
    cp = configparser.ConfigParser(interpolation=None)
    if os.path.exists(theme_conf_path):
        try:
            cp.read(theme_conf_path)
        except Exception:
            pass
            
    if not cp.has_section("Theme"):
        cp.add_section("Theme")
        
    cp.set("Theme", "Current", theme_name)
    
    try:
        with open(theme_conf_path, "w") as f:
            cp.write(f)
        return {"success": True}
    except Exception as e:
        return {"success": False, "error": f"Failed to update theme: {str(e)}"}

def update_autologin(active_dm, enabled, user, session):
    """Saves autologin options for the active display manager."""
    if active_dm == "sddm":
        os.makedirs("/etc/sddm.conf.d", exist_ok=True)
        autologin_path = "/etc/sddm.conf.d/autologin.conf"
        
        if not enabled:
            if os.path.exists(autologin_path):
                try:
                    os.remove(autologin_path)
                    return {"success": True, "message": "Autologin disabled (config removed)"}
                except Exception as e:
                    return {"success": False, "error": f"Failed to disable autologin: {str(e)}"}
            return {"success": True, "message": "Autologin already disabled"}
            
        cp = configparser.ConfigParser(interpolation=None)
        if os.path.exists(autologin_path):
            try:
                cp.read(autologin_path)
            except Exception:
                pass
                
        if not cp.has_section("Autologin"):
            cp.add_section("Autologin")
            
        cp.set("Autologin", "User", user)
        if session:
            cp.set("Autologin", "Session", session if session.endswith(".desktop") else session + ".desktop")
        cp.set("Autologin", "Relogin", "false")
        
        try:
            with open(autologin_path, "w") as f:
                cp.write(f)
            return {"success": True, "message": "Autologin configured successfully"}
        except Exception as e:
            return {"success": False, "error": f"Failed to write autologin configuration: {str(e)}"}
            
    elif active_dm == "gdm":
        path = "/etc/gdm/custom.conf" if os.path.exists("/etc/gdm/custom.conf") else "/etc/gdm3/custom.conf"
        if not os.path.exists(path):
            return {"success": False, "error": f"GDM configuration file {path} not found"}
            
        try:
            cp = configparser.ConfigParser(allow_no_value=True, interpolation=None)
            cp.read(path)
            
            if not cp.has_section("daemon"):
                cp.add_section("daemon")
                
            if enabled:
                cp.set("daemon", "AutomaticLoginEnable", "true")
                cp.set("daemon", "AutomaticLogin", user)
            else:
                cp.set("daemon", "AutomaticLoginEnable", "false")
                if cp.has_option("daemon", "AutomaticLogin"):
                    cp.remove_option("daemon", "AutomaticLogin")
                    
            with open(path, "w") as f:
                cp.write(f)
            return {"success": True, "message": "GDM autologin updated successfully"}
        except Exception as e:
            return {"success": False, "error": f"Failed to write GDM configuration: {str(e)}"}
            
    elif active_dm == "lightdm":
        path = "/etc/lightdm/lightdm.conf"
        if not os.path.exists(path):
            return {"success": False, "error": "LightDM configuration file /etc/lightdm/lightdm.conf not found"}
            
        try:
            cp = configparser.ConfigParser(interpolation=None)
            cp.read(path)
            
            section = "Seat:*"
            if not cp.has_section(section):
                if cp.has_section("SeatDefaults"):
                    section = "SeatDefaults"
                else:
                    cp.add_section(section)
                    
            if enabled:
                cp.set(section, "autologin-user", user)
                if session:
                    cp.set(section, "autologin-session", session)
            else:
                if cp.has_option(section, "autologin-user"):
                    cp.remove_option(section, "autologin-user")
                if cp.has_option(section, "autologin-session"):
                    cp.remove_option(section, "autologin-session")
                    
            with open(path, "w") as f:
                cp.write(f)
            return {"success": True, "message": "LightDM autologin updated successfully"}
        except Exception as e:
            return {"success": False, "error": f"Failed to write LightDM configuration: {str(e)}"}
            
    return {"success": False, "error": f"Unsupported display manager for autologin: {active_dm}"}

def sync_visuals_to_sddm(active_wallpaper, cursor_theme, cursor_size):
    """Copies current wallpaper and cursor parameters to sddm theme paths for seamless synchrony."""
    themes, active_theme = get_sddm_themes()
    theme_dir = f"/usr/share/sddm/themes/{active_theme}"
    
    results = {}
    
    # 1. Sync Wallpaper
    if active_wallpaper and os.path.exists(active_wallpaper):
        if os.path.exists(theme_dir):
            ext = os.path.splitext(active_wallpaper)[1] or ".png"
            target_wp_name = f"active_wallpaper{ext}"
            target_wp_path = os.path.join(theme_dir, target_wp_name)
            
            try:
                # Copy wallpaper securely and set readable permissions
                shutil.copy2(active_wallpaper, target_wp_path)
                os.chmod(target_wp_path, 0o644)
                
                # Check active SDDM theme theme.conf parameters
                theme_conf_path = os.path.join(theme_dir, "theme.conf")
                if os.path.exists(theme_conf_path):
                    with open(theme_conf_path, "r") as f:
                        theme_conf_content = f.read()
                        
                    # Locate and replace active wallpaper property
                    updated = False
                    for key in ["BgSource", "background", "Background", "bg"]:
                        pattern = r"^(\s*" + key + r"\s*=\s*)(.*)$"
                        if re.search(pattern, theme_conf_content, re.MULTILINE):
                            # Replace existing key with target_wp_name
                            theme_conf_content = re.sub(pattern, rf'\g<1>"{target_wp_name}"', theme_conf_content, flags=re.MULTILINE)
                            updated = True
                            break
                            
                    if not updated:
                        # Append key to [General]
                        if "[General]" in theme_conf_content:
                            theme_conf_content = theme_conf_content.replace("[General]", f"[General]\nbackground=\"{target_wp_name}\"")
                        else:
                            theme_conf_content = f"[General]\nbackground=\"{target_wp_name}\"\n\n" + theme_conf_content
                            
                    with open(theme_conf_path, "w") as f:
                        f.write(theme_conf_content)
                    results["wallpaper"] = f"Copied wallpaper and updated theme.conf parameter under {active_theme}"
                else:
                    results["wallpaper"] = f"Copied wallpaper to theme folder, but theme.conf was not found"
            except Exception as e:
                results["wallpaper_error"] = f"Failed to sync wallpaper: {str(e)}"
        else:
            results["wallpaper_error"] = f"SDDM active theme folder {theme_dir} does not exist"
    else:
        results["wallpaper"] = "No active wallpaper detected/provided to sync"
        
    # 2. Sync Cursor
    if cursor_theme:
        os.makedirs("/etc/sddm.conf.d", exist_ok=True)
        theme_conf_path = "/etc/sddm.conf.d/theme.conf"
        
        try:
            cp = configparser.ConfigParser(interpolation=None)
            if os.path.exists(theme_conf_path):
                cp.read(theme_conf_path)
                
            if not cp.has_section("Theme"):
                cp.add_section("Theme")
                
            cp.set("Theme", "CursorTheme", cursor_theme)
            cp.set("Theme", "CursorSize", str(cursor_size))
            
            with open(theme_conf_path, "w") as f:
                cp.write(f)
            results["cursor"] = f"Updated CursorTheme={cursor_theme} and CursorSize={cursor_size} in sddm configuration"
        except Exception as e:
            results["cursor_error"] = f"Failed to sync cursor configurations: {str(e)}"
            
    return results

def change_active_dm(new_dm):
    """Changes the active display manager using systemctl operations."""
    active_dm, _ = get_active_dm()
    if active_dm == new_dm:
        return {"success": True, "message": f"{new_dm} is already active"}
        
    # Disable old DM
    if active_dm != "unknown":
        try:
            subprocess.run(["systemctl", "disable", f"{active_dm}.service"], check=True)
        except Exception as e:
            return {"success": False, "error": f"Failed to disable {active_dm}: {str(e)}"}
            
    # Enable new DM
    try:
        # We use --now to start it immediately? No, starting a DM immediately will kill the current user session.
        # So we only enable it, telling the user to reboot.
        subprocess.run(["systemctl", "enable", f"{new_dm}.service"], check=True)
        return {"success": True, "message": f"Successfully switched display manager to {new_dm}. Please reboot your system."}
    except Exception as e:
        return {"success": False, "error": f"Failed to enable {new_dm}: {str(e)}"}

def main():
    parser = argparse.ArgumentParser(description="Secure Display Manager config tool for Quickshell Settings")
    subparsers = parser.add_subparsers(dest="command")
    
    # Read Command
    subparsers.add_parser("read")
    
    # Update Command
    update_p = subparsers.add_parser("update")
    update_p.add_argument("--json", required=True, help="JSON configuration overrides")
    
    args = parser.parse_args()
    
    if args.command == "read":
        active_dm, dm_status = get_active_dm()
        sddm_themes, active_theme = get_sddm_themes()
        users = get_users()
        sessions = get_sessions()
        autologin = read_autologin(active_dm)
        visuals = get_active_visuals()
        
        print(json.dumps({
            "active_dm": active_dm,
            "dm_status": dm_status,
            "sddm_themes": sddm_themes,
            "active_sddm_theme": active_theme,
            "users": users,
            "sessions": sessions,
            "autologin": autologin,
            "visuals": visuals
        }, indent=2))
        
    elif args.command == "update":
        try:
            overrides = json.loads(args.json)
        except Exception as e:
            print(json.dumps({"error": f"Invalid JSON parameters: {str(e)}"}))
            sys.exit(1)
            
        results = {}
        success = True
        
        # 1. Display Manager switch
        if "active_dm" in overrides:
            dm_res = change_active_dm(overrides["active_dm"])
            results["active_dm"] = dm_res
            if not dm_res.get("success"):
                success = False
                
        # 2. SDDM Theme setting
        if "sddm_theme" in overrides:
            theme_res = update_sddm_theme(overrides["sddm_theme"])
            results["sddm_theme"] = theme_res
            if not theme_res.get("success"):
                success = False
                
        # 3. Autologin updates
        if "autologin" in overrides:
            auto_opts = overrides["autologin"]
            active_dm, _ = get_active_dm()
            auto_res = update_autologin(
                active_dm,
                auto_opts.get("enabled", False),
                auto_opts.get("user", ""),
                auto_opts.get("session", "")
            )
            results["autologin"] = auto_res
            if not auto_res.get("success"):
                success = False
                
        # 4. Login Visual Sync
        if overrides.get("visuals_sync", False):
            visuals = get_active_visuals()
            sync_res = sync_visuals_to_sddm(
                visuals["active_wallpaper"],
                visuals["active_cursor_theme"],
                visuals["active_cursor_size"]
            )
            results["visuals_sync"] = sync_res
            if "wallpaper_error" in sync_res or "cursor_error" in sync_res:
                success = False
                results["error"] = "One or more visual sync steps failed"
                
        print(json.dumps({
            "success": success,
            "results": results
        }))
        
    else:
        parser.print_help()
        sys.exit(1)

if __name__ == "__main__":
    main()
