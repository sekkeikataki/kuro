import sys
import os
import re

# sys.argv[1]: dispatcher (as shown by `hyprctl binds`, e.g. "HL.Dispatcher(exec_cmd)")
# sys.argv[2]: old modifiers (comma-separated, e.g. "SUPER,SHIFT"; empty string for none)
# sys.argv[3]: old_key (e.g. "V")
# sys.argv[4]: new_mods (comma-separated list of modifiers, e.g. "SUPER,SHIFT")
# sys.argv[5]: new_key

if len(sys.argv) < 6:
    print("Error: Missing arguments")
    sys.exit(1)

dispatcher = sys.argv[1].strip()
old_mods = {m.strip().upper() for m in sys.argv[2].split(",") if m.strip()}
old_key = sys.argv[3].strip().upper()
new_mods_list = [m.strip().upper() for m in sys.argv[4].split(",") if m.strip()]
new_key = sys.argv[5].strip()

config_path = os.path.expanduser("~/.config/hypr/hyprland.lua")
if not os.path.exists(config_path):
    print(f"Error: Config not found at {config_path}")
    sys.exit(1)

with open(config_path, "r", encoding="utf-8") as f:
    lines = f.readlines()

BIND_RE = re.compile(r"^(\s*)hl\.bind\(\s*(.*?)\s*,(.*)$")


def normalize_dispatcher(d: str) -> str:
    d = d.strip().lower()
    m = re.match(r"hl\.dispatcher\((.+?)\)", d)
    if m:
        d = m.group(1)
    return d


def keyexpr_info(expr: str):
    """Parse a Lua key expression: mainMod .. " + SHIFT + V"  or  "SHIFT + Print"."""
    mainmod = "mainmod" in expr.lower()
    strs = re.findall(r'"([^"]*)"', expr)
    combo = " ".join(strs).strip()
    parts = [p.strip() for p in combo.split("+") if p.strip()]
    mods = {p.upper() for p in parts[:-1]}
    key = parts[-1].upper() if parts else ""
    if mainmod:
        mods.add("SUPER")  # mainMod == SUPER
    return mods, key, mainmod


def dispatcher_of(rest: str) -> str:
    m = re.search(r"hl\.dsp\.(?:window\.|workspace\.|group\.)?(\w+)", rest)
    return m.group(1).lower() if m else ""


updated = False

for i, line in enumerate(lines):
    if line.lstrip().startswith("--"):
        continue  # skip commented-out binds

    m = BIND_RE.match(line.rstrip("\n"))
    if not m:
        continue

    indent, keyexpr, rest = m.groups()

    # Verify this is the exact keybind we want to edit
    if dispatcher_of(rest) != normalize_dispatcher(dispatcher):
        continue

    mods, key, mainmod = keyexpr_info(keyexpr)
    if key != old_key or mods != old_mods:
        continue

    # Found it! Rebuild the key expression, keeping the original style.
    if mainmod and "SUPER" in new_mods_list:
        remaining = [m for m in new_mods_list if m != "SUPER"]
        combo = " + ".join(remaining + [new_key])
        new_expr = f'mainMod .. " + {combo}"'
    else:
        combo = " + ".join(new_mods_list + [new_key])
        new_expr = f'"{combo}"'

    lines[i] = f"{indent}hl.bind({new_expr},{rest}\n"
    updated = True
    print(f"Success: Updated line {i+1} to {lines[i].strip()}")
    break

if updated:
    with open(config_path, "w", encoding="utf-8") as f:
        f.writelines(lines)
    sys.exit(0)
else:
    print(f"Error: Could not find matching keybind in hyprland.lua for mods '{sorted(old_mods)}' + key '{old_key}' + dispatcher '{dispatcher}'")
    sys.exit(1)
