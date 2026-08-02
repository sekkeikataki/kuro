#!/usr/bin/env python3
import sys
import os
import json
import re

def parse_pacman_conf():
    with open('/etc/pacman.conf', 'r') as f:
        lines = f.readlines()
    return lines

def get_status():
    try:
        lines = parse_pacman_conf()
    except Exception as e:
        print(json.dumps({"error": f"Failed to read pacman.conf: {e}"}))
        return

    repos = []
    current_repo = None

    for line in lines:
        stripped = line.strip()
        m_enabled = re.match(r'^\[([^\]]+)\]', stripped)
        m_disabled = re.match(r'^#\s*\[([^\]]+)\]', stripped)

        if m_enabled or m_disabled:
            name = m_enabled.group(1) if m_enabled else m_disabled.group(1)
            if name != 'options':
                current_repo = {
                    'name': name,
                    'enabled': bool(m_enabled),
                    'type': 'standard' if name in ['core', 'extra', 'multilib', 'core-testing', 'extra-testing', 'multilib-testing'] else 'custom',
                    'server': ''
                }
                repos.append(current_repo)
            else:
                current_repo = None
        elif current_repo:
            m_server = re.match(r'^#?\s*Server\s*=\s*(.+)', stripped)
            m_include = re.match(r'^#?\s*Include\s*=\s*(.+)', stripped)
            if m_server:
                current_repo['server'] = m_server.group(1).strip()
            elif m_include and not current_repo['server']:
                current_repo['server'] = m_include.group(1).strip()

    # Detect AUR helpers
    yay_installed = os.path.exists('/usr/bin/yay')
    paru_installed = os.path.exists('/usr/bin/paru')

    aur_info = {
        'helper': 'none',
        'clean_build': False,
        'search_provider': 'name-desc'
    }

    if yay_installed:
        aur_info['helper'] = 'yay'
        yay_conf_path = '/home/sekkei/.config/yay/config.json'
        if os.path.exists(yay_conf_path):
            try:
                with open(yay_conf_path, 'r') as f:
                    yay_data = json.load(f)
                aur_info['clean_build'] = yay_data.get('cleanmenu', False)
                aur_info['search_provider'] = yay_data.get('searchby', 'name-desc')
            except Exception:
                pass
    elif paru_installed:
        aur_info['helper'] = 'paru'
        paru_conf_path = '/home/sekkei/.config/paru/paru.conf'
        if os.path.exists(paru_conf_path):
            try:
                with open(paru_conf_path, 'r') as f:
                    p_content = f.read()
                aur_info['clean_build'] = 'CleanAfter' in p_content and not '#CleanAfter' in p_content
            except Exception:
                pass

    print(json.dumps({
        'pacman_repos': repos,
        'aur': aur_info
    }, indent=2))

def toggle_repo(repo_name, enable):
    try:
        with open('/etc/pacman.conf', 'r') as f:
            lines = f.readlines()
    except Exception as e:
        print(f"Error reading /etc/pacman.conf: {e}", file=sys.stderr)
        sys.exit(1)

    new_lines = []
    in_target_section = False

    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()

        header_match = re.match(r'^#?\s*\[(' + re.escape(repo_name) + r')\]', stripped)
        if header_match:
            in_target_section = True
            if enable:
                new_lines.append(f"[{repo_name}]\n")
            else:
                new_lines.append(f"#[{repo_name}]\n")
            i += 1
            continue

        if in_target_section:
            if re.match(r'^#?\s*\[', stripped):
                in_target_section = False
            else:
                if enable:
                    if stripped.startswith('#') and ('Include' in stripped or 'Server' in stripped or 'SigLevel' in stripped):
                        uncommented = re.sub(r'^#\s*', '', line)
                        new_lines.append(uncommented)
                    else:
                        new_lines.append(line)
                else:
                    if ('Include' in stripped or 'Server' in stripped or 'SigLevel' in stripped) and not stripped.startswith('#'):
                        new_lines.append(f"#{line}")
                    else:
                        new_lines.append(line)
                i += 1
                continue

        new_lines.append(line)
        i += 1

    try:
        with open('/etc/pacman.conf', 'w') as f:
            f.writelines(new_lines)
        print("Success")
    except Exception as e:
        print(f"Error writing /etc/pacman.conf: {e}", file=sys.stderr)
        sys.exit(1)

def add_custom_repo(name, server_url):
    remove_custom_repo(name, silent=True)

    try:
        with open('/etc/pacman.conf', 'r') as f:
            content = f.read()
    except Exception as e:
        print(f"Error reading /etc/pacman.conf: {e}", file=sys.stderr)
        sys.exit(1)

    if not content.endswith('\n'):
        content += '\n'

    block = f"\n[{name}]\nSigLevel = Optional TrustAll\nServer = {server_url}\n"
    content += block

    try:
        with open('/etc/pacman.conf', 'w') as f:
            f.write(content)
        print("Success")
    except Exception as e:
        print(f"Error writing /etc/pacman.conf: {e}", file=sys.stderr)
        sys.exit(1)

def remove_custom_repo(name, silent=False):
    try:
        with open('/etc/pacman.conf', 'r') as f:
            lines = f.readlines()
    except Exception as e:
        if not silent:
            print(f"Error reading /etc/pacman.conf: {e}", file=sys.stderr)
        sys.exit(1)

    new_lines = []
    in_target_section = False

    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()

        if re.match(r'^#?\s*\[(' + re.escape(name) + r')\]', stripped):
            in_target_section = True
            i += 1
            continue

        if in_target_section:
            if re.match(r'^#?\s*\[', stripped):
                in_target_section = False
            else:
                i += 1
                continue

        new_lines.append(line)
        i += 1

    try:
        with open('/etc/pacman.conf', 'w') as f:
            f.writelines(new_lines)
        if not silent:
            print("Success")
    except Exception as e:
        if not silent:
            print(f"Error writing /etc/pacman.conf: {e}", file=sys.stderr)
        sys.exit(1)

def configure_aur(key, value):
    yay_conf_path = '/home/sekkei/.config/yay/config.json'
    if os.path.exists(yay_conf_path):
        try:
            with open(yay_conf_path, 'r') as f:
                data = json.load(f)

            if key == 'clean_build':
                val_bool = (value.lower() == 'true')
                data['cleanmenu'] = val_bool
            elif key == 'search_provider':
                data['searchby'] = value

            with open(yay_conf_path, 'w') as f:
                json.dump(data, f, indent=4)
            print("Success")
        except Exception as e:
            print(f"Error configuring yay: {e}", file=sys.stderr)
            sys.exit(1)
    else:
        print("yay config not found", file=sys.stderr)
        sys.exit(1)

def main():
    if len(sys.argv) < 2:
        print("Usage: update_pacman.py <get|toggle|add-custom|remove-custom|configure-aur> [args...]")
        sys.exit(1)

    cmd = sys.argv[1]
    if cmd == 'get' or cmd == 'status':
        get_status()
    elif cmd == 'toggle':
        if len(sys.argv) < 4:
            print("Usage: update_pacman.py toggle <repo_name> <enable|disable>")
            sys.exit(1)
        repo = sys.argv[2]
        enable = sys.argv[3].lower() == 'enable'
        toggle_repo(repo, enable)
    elif cmd == 'add-custom':
        if len(sys.argv) < 4:
            print("Usage: update_pacman.py add-custom <name> <server_url>")
            sys.exit(1)
        name = sys.argv[2]
        url = sys.argv[3]
        add_custom_repo(name, url)
    elif cmd == 'remove-custom':
        if len(sys.argv) < 3:
            print("Usage: update_pacman.py remove-custom <name>")
            sys.exit(1)
        name = sys.argv[2]
        remove_custom_repo(name)
    elif cmd == 'configure-aur':
        if len(sys.argv) < 4:
            print("Usage: update_pacman.py configure-aur <key> <value>")
            sys.exit(1)
        key = sys.argv[2]
        value = sys.argv[3]
        configure_aur(key, value)
    else:
        print(f"Unknown command: {cmd}")
        sys.exit(1)

if __name__ == '__main__':
    main()
