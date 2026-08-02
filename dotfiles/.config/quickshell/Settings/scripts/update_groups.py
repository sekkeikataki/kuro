#!/usr/bin/env python3
import sys
import argparse
import subprocess
import json
import re

def validate_name(name):
    # Linux username/group rules: alphanumeric, underscores, hyphens, up to 32 chars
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

def check_group_exists(groupname):
    try:
        with open("/etc/group", "r") as f:
            for line in f:
                parts = line.split(":")
                if parts[0] == groupname:
                    return True
    except Exception:
        pass
    return False

def modify_group_membership(username, groupname, action):
    if not validate_name(username):
        return {"success": False, "error": f"Invalid username: '{username}'"}
    if not validate_name(groupname):
        return {"success": False, "error": f"Invalid group name: '{groupname}'"}
        
    if not check_user_exists(username):
        return {"success": False, "error": f"User '{username}' does not exist on the system"}
    if not check_group_exists(groupname):
        return {"success": False, "error": f"Group '{groupname}' does not exist on the system"}

    if action == "add":
        cmd = ["gpasswd", "-a", username, groupname]
    elif action == "remove":
        cmd = ["gpasswd", "-d", username, groupname]
    else:
        return {"success": False, "error": f"Invalid action: '{action}'"}

    try:
        res = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        if res.returncode == 0:
            return {"success": True}
        else:
            err = res.stderr.strip() or res.stdout.strip() or f"gpasswd exit code {res.returncode}"
            return {"success": False, "error": err}
    except Exception as e:
        return {"success": False, "error": str(e)}

def main():
    parser = argparse.ArgumentParser(description="Modify system group memberships securely")
    parser.add_argument("--user", required=True, help="Target username")
    parser.add_argument("--group", required=True, help="Target group name")
    parser.add_argument("--action", required=True, choices=["add", "remove"], help="Action to perform")
    
    args = parser.parse_args()
    
    result = modify_group_membership(args.user, args.group, args.action)
    print(json.dumps(result))
    if not result["success"]:
        sys.exit(1)

if __name__ == "__main__":
    main()
