#!/usr/bin/env python3
import sys
import json
import argparse

def parse_hosts():
    entries = []
    try:
        with open("/etc/hosts", "r") as f:
            lines = f.readlines()
    except Exception as e:
        print(json.dumps({"error": str(e)}))
        sys.exit(1)
        
    for line in lines:
        stripped = line.strip()
        if not stripped:
            continue
        # Skip comment lines
        if stripped.startswith("#"):
            continue
            
        comment = ""
        if "#" in line:
            parts_hash = line.split("#", 1)
            content = parts_hash[0].strip()
            comment = parts_hash[1].strip()
        else:
            content = stripped
            
        if not content:
            continue
            
        words = content.split()
        if len(words) >= 2:
            ip = words[0]
            domains = words[1:]
            entries.append({
                "ip": ip,
                "domains": " ".join(domains),
                "comment": comment
            })
    return entries

def add_entry(ip, domains, comment):
    line_to_add = f"{ip}\t{domains}"
    if comment:
        line_to_add += f" # {comment}"
    line_to_add += "\n"
    
    with open("/etc/hosts", "a") as f:
        f.write(line_to_add)

def delete_entry(ip, domains):
    with open("/etc/hosts", "r") as f:
        lines = f.readlines()
        
    new_lines = []
    target_domains_set = set(domains.split())
    deleted = False
    
    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            new_lines.append(line)
            continue
            
        # Parse IP and domains
        content = line.split("#", 1)[0].strip()
        words = content.split()
        if len(words) >= 2:
            line_ip = words[0]
            line_domains_set = set(words[1:])
            if line_ip == ip and line_domains_set == target_domains_set:
                deleted = True
                continue # skip this line
        new_lines.append(line)
        
    if deleted:
        with open("/etc/hosts", "w") as f:
            f.writelines(new_lines)
        return True
    return False

def edit_entry(old_ip, old_domains, new_ip, new_domains, new_comment):
    with open("/etc/hosts", "r") as f:
        lines = f.readlines()
        
    new_lines = []
    target_domains_set = set(old_domains.split())
    edited = False
    
    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            new_lines.append(line)
            continue
            
        # Parse IP and domains
        content = line.split("#", 1)[0].strip()
        words = content.split()
        if len(words) >= 2:
            line_ip = words[0]
            line_domains_set = set(words[1:])
            if line_ip == old_ip and line_domains_set == target_domains_set:
                new_line = f"{new_ip}\t{new_domains}"
                if new_comment:
                    new_line += f" # {new_comment}"
                new_line += "\n"
                new_lines.append(new_line)
                edited = True
                continue
        new_lines.append(line)
        
    if edited:
        with open("/etc/hosts", "w") as f:
            f.writelines(new_lines)
        return True
    return False

def main():
    parser = argparse.ArgumentParser(description="Manage /etc/hosts entries securely")
    subparsers = parser.add_subparsers(dest="command")
    
    # Read command
    subparsers.add_parser("read")
    
    # Add command
    add_p = subparsers.add_parser("add")
    add_p.add_argument("--ip", required=True)
    add_p.add_argument("--domains", required=True)
    add_p.add_argument("--comment", default="")
    
    # Delete command
    del_p = subparsers.add_parser("delete")
    del_p.add_argument("--ip", required=True)
    del_p.add_argument("--domains", required=True)
    
    # Edit command
    edit_p = subparsers.add_parser("edit")
    edit_p.add_argument("--old-ip", required=True)
    edit_p.add_argument("--old-domains", required=True)
    edit_p.add_argument("--new-ip", required=True)
    edit_p.add_argument("--new-domains", required=True)
    edit_p.add_argument("--comment", default="")
    
    args = parser.parse_args()
    
    if args.command == "read":
        entries = parse_hosts()
        print(json.dumps(entries))
    elif args.command == "add":
        add_entry(args.ip, args.domains, args.comment)
        print(json.dumps({"success": True}))
    elif args.command == "delete":
        success = delete_entry(args.ip, args.domains)
        print(json.dumps({"success": success}))
    elif args.command == "edit":
        success = edit_entry(args.old_ip, args.old_domains, args.new_ip, args.new_domains, args.comment)
        print(json.dumps({"success": success}))
    else:
        parser.print_help()
        sys.exit(1)

if __name__ == "__main__":
    main()
