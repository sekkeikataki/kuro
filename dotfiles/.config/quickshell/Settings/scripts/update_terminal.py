#!/usr/bin/env python3
import sys
import argparse
import subprocess
import json
import os
import re

def validate_name(name):
    if not name or len(name) > 32:
        return False
    return bool(re.match(r'^[a-zA-Z0-9_-]+$', name))

def check_user_exists(username):
    try:
        with open("/etc/passwd", "r") as f:
            for line in f:
                parts = line.split(":")
                if parts[0] == username:
                    return True
    except Exception:
        pass
    return False

def get_user_shell(username):
    try:
        import pwd
        return pwd.getpwnam(username).pw_shell
    except Exception:
        try:
            with open("/etc/passwd", "r") as f:
                for line in f:
                    parts = line.split(":")
                    if parts[0] == username:
                        return parts[6].strip()
        except Exception:
            pass
        return os.environ.get("SHELL", "/bin/bash")

def get_installed_shells():
    by_name = {}
    skip = {"nologin", "false", "git-shell", "systemd-home-fallback-shell"}
    if os.path.exists("/etc/shells"):
        with open("/etc/shells", "r") as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#") and os.path.exists(line):
                    name = os.path.basename(line)
                    if name in skip:
                        continue
                    # Prefer /usr/bin/* over /bin/* (symlink on Arch)
                    if name not in by_name or line.startswith("/usr/bin/"):
                        by_name[name] = line
    for s in ["/usr/bin/bash", "/usr/bin/zsh", "/usr/bin/fish"]:
        if os.path.exists(s):
            name = os.path.basename(s)
            if name not in by_name:
                by_name[name] = s
    return [by_name[k] for k in sorted(by_name.keys())]

def change_user_shell(username, shell_path):
    if not username:
        return {"success": False, "error": "Username not provided"}
    if not check_user_exists(username):
        return {"success": False, "error": f"User '{username}' does not exist"}
    if not os.path.exists(shell_path):
        return {"success": False, "error": f"Shell path '{shell_path}' does not exist"}
        
    # We must use usermod or chsh. Since it might be run via pkexec, usermod is safer.
    cmd = ["usermod", "-s", shell_path, username]
    try:
        res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        if res.returncode == 0:
            return {"success": True}
        else:
            err = res.stderr.strip() or res.stdout.strip() or f"usermod exit code {res.returncode}"
            return {"success": False, "error": err}
    except Exception as e:
        return {"success": False, "error": str(e)}

# Prompt Engines Checking & Toggling
def check_starship_active(filepath, init_cmd):
    if not os.path.exists(filepath):
        return False
    with open(filepath, "r") as f:
        content = f.read()
    for line in content.splitlines():
        line_strip = line.strip()
        if init_cmd in line_strip:
            if not line_strip.startswith("#"):
                return True
    return False

def toggle_starship(filepath, init_cmd, enable):
    if not os.path.exists(filepath):
        if not enable:
            return
        os.makedirs(os.path.dirname(filepath), exist_ok=True)
        with open(filepath, "w") as f:
            f.write("")
            
    with open(filepath, "r") as f:
        content = f.read()
        
    lines = content.splitlines()
    found = False
    new_lines = []
    for line in lines:
        line_strip = line.strip()
        if init_cmd in line_strip:
            found = True
            if enable:
                if line_strip.startswith("#"):
                    new_lines.append(line.replace("#", "", 1).lstrip())
                else:
                    new_lines.append(line)
            else:
                if not line_strip.startswith("#"):
                    new_lines.append(f"# {line}")
                else:
                    new_lines.append(line)
        else:
            new_lines.append(line)
            
    if not found and enable:
        new_lines.append(f"\n{init_cmd}\n")
        
    with open(filepath, "w") as f:
        f.write("\n".join(new_lines) + "\n")

def check_omz_active(filepath):
    if not os.path.exists(filepath):
        return False
    with open(filepath, "r") as f:
        content = f.read()
    for line in content.splitlines():
        line_strip = line.strip()
        if "oh-my-zsh.sh" in line_strip:
            if not line_strip.startswith("#"):
                return True
    return False

def toggle_omz(filepath, enable):
    if not os.path.exists(filepath):
        if not enable:
            return
        os.makedirs(os.path.dirname(filepath), exist_ok=True)
        with open(filepath, "w") as f:
            f.write("")
            
    with open(filepath, "r") as f:
        content = f.read()
        
    lines = content.splitlines()
    found = False
    new_lines = []
    for line in lines:
        line_strip = line.strip()
        if "oh-my-zsh.sh" in line_strip:
            found = True
            if enable:
                if line_strip.startswith("#"):
                    new_lines.append(line.replace("#", "", 1).lstrip())
                else:
                    new_lines.append(line)
            else:
                if not line_strip.startswith("#"):
                    new_lines.append(f"# {line}")
                else:
                    new_lines.append(line)
        else:
            new_lines.append(line)
            
    if not found and enable:
        new_lines.append('\nexport ZSH="$HOME/.oh-my-zsh"')
        new_lines.append('source $ZSH/oh-my-zsh.sh\n')
        
    with open(filepath, "w") as f:
        f.write("\n".join(new_lines) + "\n")

def check_omf_active():
    omf_path = os.path.expanduser("~/.config/fish/conf.d/omf.fish")
    return os.path.exists(omf_path)

def toggle_omf(enable):
    omf_path = os.path.expanduser("~/.config/fish/conf.d/omf.fish")
    disabled_path = os.path.expanduser("~/.config/fish/conf.d/omf.fish.disabled")
    
    if enable:
        if os.path.exists(disabled_path):
            os.rename(disabled_path, omf_path)
        elif not os.path.exists(omf_path):
            os.makedirs(os.path.dirname(omf_path), exist_ok=True)
            with open(omf_path, "w") as f:
                f.write("# Oh-My-Fish initialization\n")
                f.write("if not set -q OMF_PATH\n")
                f.write("    set -q XDG_DATA_HOME\n")
                f.write("    and set -g OMF_PATH $XDG_DATA_HOME/omf\n")
                f.write("    or set -g OMF_PATH $HOME/.local/share/omf\n")
                f.write("end\n")
                f.write("source $OMF_PATH/init.fish\n")
    else:
        if os.path.exists(omf_path):
            os.rename(omf_path, disabled_path)

def install_omz():
    omz_path = os.path.expanduser("~/.oh-my-zsh")
    if os.path.exists(omz_path):
        return {"success": True, "message": "Oh-My-Zsh is already installed."}
    cmd = ["git", "clone", "--depth=1", "https://github.com/ohmyzsh/ohmyzsh.git", omz_path]
    res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    if res.returncode == 0:
        zshrc = os.path.expanduser("~/.zshrc")
        if not os.path.exists(zshrc):
            with open(zshrc, "w") as f:
                f.write('export ZSH="$HOME/.oh-my-zsh"\n')
                f.write('ZSH_THEME="robbyrussell"\n')
                f.write('source $ZSH/oh-my-zsh.sh\n')
        else:
            toggle_omz(zshrc, True)
        return {"success": True, "message": "Oh-My-Zsh installed successfully."}
    else:
        return {"success": False, "error": res.stderr.strip() or res.stdout.strip()}

def install_omf():
    omf_dir = os.path.expanduser("~/.local/share/omf")
    if os.path.exists(omf_dir):
        return {"success": True, "message": "Oh-My-Fish is already installed."}
    cmd = ["git", "clone", "https://github.com/oh-my-fish/oh-my-fish.git", "/tmp/omf-installer"]
    subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    install_cmd = ["fish", "/tmp/omf-installer/bin/install", "--non-interactive"]
    res = subprocess.run(install_cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    subprocess.run(["rm", "-rf", "/tmp/omf-installer"])
    if os.path.exists(omf_dir) or os.path.exists(os.path.expanduser("~/.config/fish/conf.d/omf.fish")):
        return {"success": True, "message": "Oh-My-Fish installed successfully."}
    else:
        return {"success": False, "error": res.stderr.strip() or res.stdout.strip() or "OMF installation failed"}

# Alias Parsing & Management
def parse_aliases_from_file(filepath, shell_name):
    if not os.path.exists(filepath):
        return []
    
    aliases = []
    with open(filepath, "r") as f:
        lines = f.readlines()
        
    in_managed_block = False
    for line in lines:
        line_strip = line.strip()
        if line_strip == "# >>> quickshell aliases >>>":
            in_managed_block = True
            continue
        elif line_strip == "# <<< quickshell aliases <<<":
            in_managed_block = False
            continue
            
        if line_strip.startswith("alias "):
            m = re.match(r'^alias\s+([a-zA-Z0-9_-]+)=[\'"](.*)[\'"]$', line_strip)
            if m:
                aliases.append({
                    "shell": shell_name,
                    "name": m.group(1),
                    "command": m.group(2),
                    "managed": in_managed_block
                })
            else:
                m2 = re.match(r'^alias\s+([a-zA-Z0-9_-]+)\s+[\'"](.*)[\'"]$', line_strip)
                if m2:
                    aliases.append({
                        "shell": shell_name,
                        "name": m2.group(1),
                        "command": m2.group(2),
                        "managed": in_managed_block
                    })
                else:
                    m3 = re.match(r'^alias\s+([a-zA-Z0-9_-]+)=(.*)$', line_strip)
                    if m3:
                        aliases.append({
                            "shell": shell_name,
                            "name": m3.group(1),
                            "command": m3.group(2).strip("'\""),
                            "managed": in_managed_block
                        })
    return aliases

def write_aliases_block(filepath, aliases):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    
    content = ""
    if os.path.exists(filepath):
        with open(filepath, "r") as f:
            content = f.read()
            
    block_lines = ["# >>> quickshell aliases >>>"]
    for a in aliases:
        block_lines.append(f"alias {a['name']}=\"{a['command']}\"")
    block_lines.append("# <<< quickshell aliases <<<")
    block_str = "\n".join(block_lines)
    
    pattern = r"# >>> quickshell aliases >>>\n.*?\n# <<< quickshell aliases <<<"
    if re.search(pattern, content, re.DOTALL):
        new_content = re.sub(pattern, block_str, content, flags=re.DOTALL)
    else:
        if content and not content.endswith("\n"):
            content += "\n"
        new_content = content + block_str + "\n"
        
    with open(filepath, "w") as f:
        f.write(new_content)

def save_managed_aliases(filepath, target_name, target_command, action):
    managed_aliases = []
    if os.path.exists(filepath):
        with open(filepath, "r") as f:
            content = f.read()
        pattern = r"# >>> quickshell aliases >>>\n(.*?)\n# <<< quickshell aliases <<<"
        match = re.search(pattern, content, re.DOTALL)
        if match:
            lines = match.group(1).splitlines()
            for line in lines:
                line_strip = line.strip()
                if line_strip.startswith("alias "):
                    m = re.match(r'^alias\s+([a-zA-Z0-9_-]+)=[\'"](.*)[\'"]$', line_strip)
                    if m:
                        managed_aliases.append({"name": m.group(1), "command": m.group(2)})
                    else:
                        m2 = re.match(r'^alias\s+([a-zA-Z0-9_-]+)\s+[\'"](.*)[\'"]$', line_strip)
                        if m2:
                            managed_aliases.append({"name": m2.group(1), "command": m2.group(2)})
                            
    found = False
    new_managed = []
    for a in managed_aliases:
        if a["name"] == target_name:
            found = True
            if action == "edit" or action == "add":
                new_managed.append({"name": target_name, "command": target_command})
        else:
            new_managed.append(a)
            
    if not found and (action == "add" or action == "edit"):
        new_managed.append({"name": target_name, "command": target_command})
        
    write_aliases_block(filepath, new_managed)

def get_status_report(username):
    # Current Shell & Installed Shells
    current_shell = get_user_shell(username)
    installed_shells = get_installed_shells()
    
    # Prompt Engine Status
    starship_installed = subprocess.run(["which", "starship"], stdout=subprocess.PIPE, stderr=subprocess.PIPE).returncode == 0
    omz_installed = os.path.exists(os.path.expanduser("~/.oh-my-zsh"))
    omf_installed = os.path.exists(os.path.expanduser("~/.local/share/omf")) or os.path.exists(os.path.expanduser("~/.config/fish/conf.d/omf.fish"))
    
    status = {
        "user": username,
        "current_shell": current_shell,
        "installed_shells": [{"path": s, "name": s.split("/")[-1]} for s in installed_shells],
        "prompt_engines": {
            "starship": {
                "installed": starship_installed,
                "active_bash": check_starship_active(os.path.expanduser("~/.bashrc"), 'eval "$(starship init bash)"'),
                "active_zsh": check_starship_active(os.path.expanduser("~/.zshrc"), 'eval "$(starship init zsh)"'),
                "active_fish": check_starship_active(os.path.expanduser("~/.config/fish/config.fish"), 'starship init fish | source')
            },
            "oh_my_zsh": {
                "installed": omz_installed,
                "active": check_omz_active(os.path.expanduser("~/.zshrc"))
            },
            "oh_my_fish": {
                "installed": omf_installed,
                "active": check_omf_active()
            }
        },
        "aliases": []
    }
    
    # Aliases
    status["aliases"].extend(parse_aliases_from_file(os.path.expanduser("~/.bashrc"), "bash"))
    status["aliases"].extend(parse_aliases_from_file(os.path.expanduser("~/.zshrc"), "zsh"))
    status["aliases"].extend(parse_aliases_from_file(os.path.expanduser("~/.config/fish/config.fish"), "fish"))
    
    return status

def main():
    parser = argparse.ArgumentParser(description="Terminal & Shell Customizer Helper")
    parser.add_argument("--get-status", action="store_true", help="Get terminal settings status")
    parser.add_argument("--change-shell", help="Change default user shell")
    parser.add_argument("--user", help="Username")
    parser.add_argument("--toggle-prompt", action="store_true", help="Toggle a prompt engine")
    parser.add_argument("--engine", choices=["starship", "oh_my_zsh", "oh_my_fish"], help="Prompt engine to toggle")
    parser.add_argument("--shell", choices=["bash", "zsh", "fish"], help="Shell context")
    parser.add_argument("--enable", choices=["true", "false"], help="Enable or disable")
    parser.add_argument("--install-engine", choices=["oh_my_zsh", "oh_my_fish"], help="Install prompt engine")
    parser.add_argument("--manage-alias", action="store_true", help="Manage user aliases")
    parser.add_argument("--action", choices=["add", "edit", "remove"], help="Alias action")
    parser.add_argument("--name", help="Alias name")
    parser.add_argument("--command", help="Alias command value")

    args = parser.parse_args()
    
    username = args.user or os.environ.get("USER") or "sekkei"
    
    if args.get_status:
        report = get_status_report(username)
        print(json.dumps(report, indent=2))
        return
        
    if args.change_shell:
        result = change_user_shell(username, args.change_shell)
        print(json.dumps(result))
        sys.exit(0 if result["success"] else 1)
        
    if args.install_engine:
        if args.install_engine == "oh_my_zsh":
            res = install_omz()
        elif args.install_engine == "oh_my_fish":
            res = install_omf()
        print(json.dumps(res))
        sys.exit(0 if res["success"] else 1)
        
    if args.toggle_prompt:
        if not args.engine or not args.enable:
            print(json.dumps({"success": False, "error": "Missing engine or enable parameter"}))
            sys.exit(1)
            
        enable = args.enable == "true"
        
        try:
            if args.engine == "starship":
                if not args.shell:
                    print(json.dumps({"success": False, "error": "Shell parameter required for starship toggle"}))
                    sys.exit(1)
                if args.shell == "bash":
                    toggle_starship(os.path.expanduser("~/.bashrc"), 'eval "$(starship init bash)"', enable)
                elif args.shell == "zsh":
                    toggle_starship(os.path.expanduser("~/.zshrc"), 'eval "$(starship init zsh)"', enable)
                elif args.shell == "fish":
                    toggle_starship(os.path.expanduser("~/.config/fish/config.fish"), 'starship init fish | source', enable)
            elif args.engine == "oh_my_zsh":
                toggle_omz(os.path.expanduser("~/.zshrc"), enable)
            elif args.engine == "oh_my_fish":
                toggle_omf(enable)
            print(json.dumps({"success": True}))
        except Exception as e:
            print(json.dumps({"success": False, "error": str(e)}))
            sys.exit(1)
        return

    if args.manage_alias:
        if not args.action or not args.name or not args.shell:
            print(json.dumps({"success": False, "error": "Missing action, name, or shell"}))
            sys.exit(1)
            
        if not validate_name(args.name):
            print(json.dumps({"success": False, "error": "Invalid alias name. Must be alphanumeric with underscores/hyphens"}))
            sys.exit(1)
            
        shell_files = {
            "bash": os.path.expanduser("~/.bashrc"),
            "zsh": os.path.expanduser("~/.zshrc"),
            "fish": os.path.expanduser("~/.config/fish/config.fish")
        }
        
        if args.shell not in shell_files:
            print(json.dumps({"success": False, "error": f"Invalid shell: '{args.shell}'"}))
            sys.exit(1)
            
        target_file = shell_files[args.shell]
        
        try:
            save_managed_aliases(target_file, args.name, args.command or "", args.action)
            print(json.dumps({"success": True}))
        except Exception as e:
            print(json.dumps({"success": False, "error": str(e)}))
            sys.exit(1)
        return

if __name__ == "__main__":
    main()
