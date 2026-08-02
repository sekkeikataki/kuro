import sys
import os

# sys.argv[1]: dispatcher
# sys.argv[2]: arg
# sys.argv[3]: old_key
# sys.argv[4]: new_mods (comma-separated list of modifiers, e.g. "SUPER,SHIFT")
# sys.argv[5]: new_key

if len(sys.argv) < 6:
    print("Error: Missing arguments")
    sys.exit(1)

dispatcher = sys.argv[1].strip()
arg = sys.argv[2].strip()
old_key = sys.argv[3].strip()
new_mods_list = [m.strip().upper() for m in sys.argv[4].split(",") if m.strip()]
new_key = sys.argv[5].strip()

config_path = os.path.expanduser("~/.config/hypr/hyprland.conf")
if not os.path.exists(config_path):
    print(f"Error: Config not found at {config_path}")
    sys.exit(1)

with open(config_path, "r", encoding="utf-8") as f:
    lines = f.readlines()

updated = False

for i, line in enumerate(lines):
    stripped = line.strip()
    if not stripped.startswith("bind") or "=" not in stripped:
        continue
    
    # We match the line based on the dispatcher and argument
    if dispatcher.lower() in line.lower() and arg.lower() in line.lower():
        # Split line by '=' to separate bind definition from values
        parts_eq = line.split("=", 1)
        bind_prefix = parts_eq[0].strip()
        rest = parts_eq[1].strip()
        
        # Split rest by ','
        # We must ignore commas inside arguments by splitting up to 3 times (since it is: MODS, KEY, DISPATCHER, ARG)
        parts_comma = [p.strip() for p in rest.split(",", 3)]
        if len(parts_comma) >= 4:
            line_mods = parts_comma[0]
            line_key = parts_comma[1]
            line_disp = parts_comma[2]
            line_arg = parts_comma[3].split("#")[0].strip() # remove trailing comments
            
            # Verify if this is the exact keybind we want to edit
            if (line_disp.lower() == dispatcher.lower() and 
                line_key.lower() == old_key.lower() and 
                line_arg.lower() == arg.lower()):
                
                # We found it! Let's reconstruct the modifiers
                # Check if the original line used $mainMod
                uses_main_mod = "$mainmod" in line_mods.lower()
                
                final_mods = []
                for mod in new_mods_list:
                    if mod == "SUPER" and uses_main_mod:
                        final_mods.append("$mainMod")
                    elif mod == "CTRL":
                        # Match if original used CONTROL or CTRL
                        if "control" in line_mods.lower():
                            final_mods.append("CONTROL")
                        else:
                            final_mods.append("CTRL")
                    else:
                        final_mods.append(mod)
                
                mods_str = " ".join(final_mods)
                
                # Reconstruct the line
                new_line = f"{bind_prefix} = {mods_str}, {new_key}, {dispatcher}, {arg}"
                
                # Append comment if existed
                comment_split = line.split("#", 1)
                if len(comment_split) > 1:
                    new_line += " #" + comment_split[1]
                else:
                    new_line += "\n"
                
                lines[i] = new_line
                updated = True
                print(f"Success: Updated line {i+1} to {new_line.strip()}")
                break

if updated:
    with open(config_path, "w", encoding="utf-8") as f:
        f.writelines(lines)
    sys.exit(0)
else:
    print(f"Error: Could not find matching keybind in hyprland.conf for key '{old_key}' and arg '{arg}'")
    sys.exit(1)
