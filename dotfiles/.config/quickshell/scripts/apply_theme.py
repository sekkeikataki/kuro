#!/usr/bin/env python3
"""Unified OS-wide theme engine for Quickshell, Hyprland, Alacritty, Hyprlock, GTK, Qt, and Rofi."""

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

HOME = Path.home()
THEME_JSON = HOME / ".config/quickshell/theme.json"
HYPR_THEME = HOME / ".config/hypr/theme.conf"
HYPR_THEME_LUA = HOME / ".config/hypr/theme.lua"
HYPRLOCK_CONF = HOME / ".config/hypr/hyprlock.conf"
ALACRITTY_COLORS = HOME / ".config/alacritty/colors.toml"
GTK3_CSS = HOME / ".config/gtk-3.0/colors.css"
GTK4_CSS = HOME / ".config/gtk-4.0/colors.css"
GTK3_INI = HOME / ".config/gtk-3.0/settings.ini"
GTK4_INI = HOME / ".config/gtk-4.0/settings.ini"
QT5CT_DIR = HOME / ".config/qt5ct"
QT6CT_DIR = HOME / ".config/qt6ct"
ROFI_COLORS = HOME / ".config/rofi/colors-rofi.rasi"
WALLUST_CACHE = HOME / ".cache/wallust"

PRESETS = {
    "elite-crimson": {
        "accent": "#ff3333", "bg": "#0a0a0c", "bgSecondary": "#121216",
        "bgTertiary": "#1a1a20", "border": "#26262e", "fg": "#f4f4f6",
        "fgMuted": "#8e8e98", "fgDark": "#52525c", "green": "#98c379", "yellow": "#e5c07b",
    },
    "cyber-violet": {
        "accent": "#a855f7", "bg": "#0b0912", "bgSecondary": "#131020",
        "bgTertiary": "#1c172e", "border": "#2d2546", "fg": "#f3f0ff",
        "fgMuted": "#988eb8", "fgDark": "#5b527a", "green": "#34d399", "yellow": "#fbbf24",
    },
    "catppuccin-mocha": {
        "accent": "#cba6f7", "bg": "#11111b", "bgSecondary": "#181825",
        "bgTertiary": "#1e1e2e", "border": "#313244", "fg": "#cdd6f4",
        "fgMuted": "#a6adc8", "fgDark": "#6c7086", "green": "#a6e3a1", "yellow": "#f9e2af",
    },
    "nord-frost": {
        "accent": "#88c0d0", "bg": "#191e26", "bgSecondary": "#212733",
        "bgTertiary": "#2a3140", "border": "#3b4252", "fg": "#eceff4",
        "fgMuted": "#9aa7b8", "fgDark": "#616e88", "green": "#a3be8c", "yellow": "#ebcb8b",
    },
    "emerald-matrix": {
        "accent": "#10b981", "bg": "#070d0a", "bgSecondary": "#0d1712",
        "bgTertiary": "#14221b", "border": "#1f352a", "fg": "#ecfdf5",
        "fgMuted": "#86a897", "fgDark": "#4b6b5c", "green": "#34d399", "yellow": "#fbbf24",
    },
    "amber-forge": {
        "accent": "#f59e0b", "bg": "#0d0a08", "bgSecondary": "#16110d",
        "bgTertiary": "#211913", "border": "#34271d", "fg": "#fef3c7",
        "fgMuted": "#a89882", "fgDark": "#6b5d4d", "green": "#84cc16", "yellow": "#facc15",
    },
    "oled-mono": {
        "accent": "#e5e5e5", "bg": "#050505", "bgSecondary": "#0e0e0e",
        "bgTertiary": "#181818", "border": "#2a2a2a", "fg": "#fafafa",
        "fgMuted": "#888888", "fgDark": "#525252", "green": "#4ade80", "yellow": "#facc15",
    },
}

DEFAULT_THEME = {
    "preset": "elite-crimson",
    **PRESETS["elite-crimson"],
    "surfaceOpacity": 0.78,
    "radius": 12,
    "radiusSmall": 8,
    "borderWidth": 1,
    "accentLine": True,
    "fontFamily": "Inter",
    "monoFont": "JetBrainsMono Nerd Font",
    "bar": {
        "style": "floating",
        "position": "top",
        "height": 42,
        "margin": 4,
        "showTitle": True,
        "showMedia": True,
        "showVisualizer": True,
        "showStats": True,
        "showTray": True,
        "showClock": True,
        "showSeconds": False,
        "monitorScales": {"HDMI-A-1": 0.88},
    },
    "dock": {
        "enabled": True,
        "autoHide": True,
    },
    "hyprland": {
        "gapsIn": 5,
        "gapsOut": 10,
        "rounding": 12,
        "borderSize": 2,
        "blurEnabled": True,
        "blurSize": 8,
        "blurPasses": 3,
        "dimInactive": True,
        "dimStrength": 0.15,
    },
    "scheduler": {"enabled": False, "lightTime": "07:00", "darkTime": "19:00"},
    "wallustColors": [
        "#1a1a1f", "#ff3333", "#98c379", "#e5c07b", "#61afef", "#c678dd", "#56b6c2", "#d5d6da",
        "#55555e", "#ff5555", "#a8d389", "#f0cc8b", "#75beff", "#d88ae8", "#66c6d2", "#ffffff",
    ],
}


def deep_merge(base: dict, override: dict) -> dict:
    out = dict(base)
    for k, v in override.items():
        if isinstance(v, dict) and isinstance(out.get(k), dict):
            out[k] = deep_merge(out[k], v)
        else:
            out[k] = v
    return out


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def hex_no_hash(h: str) -> str:
    return h.lstrip("#").lower()


def load_theme() -> dict:
    if THEME_JSON.exists():
        try:
            data = json.loads(THEME_JSON.read_text())
            return deep_merge(DEFAULT_THEME, data)
        except Exception:
            pass
    return deep_merge(DEFAULT_THEME, {})


def save_theme(theme: dict) -> None:
    THEME_JSON.parent.mkdir(parents=True, exist_ok=True)
    tmp = THEME_JSON.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(theme, indent=2) + "\n")
    tmp.replace(THEME_JSON)


def write_hypr_theme(t: dict) -> None:
    h = t["hyprland"]
    accent = hex_no_hash(t["accent"])
    border_inactive = hex_no_hash(t["border"])
    blur_enabled = "true" if h["blurEnabled"] else "false"
    dim_inactive = "true" if h["dimInactive"] else "false"

    content = f"""# ==============================================================================
# File: theme.conf (Managed by Quickshell apply_theme.py — preset: {t["preset"]})
# ==============================================================================

env = XCURSOR_THEME,Bibata-Modern-Amber
env = XCURSOR_SIZE,24
env = HYPRCURSOR_THEME,Bibata-Modern-Amber
env = HYPRCURSOR_SIZE,24
env = QT_QPA_PLATFORMTHEME,qt6ct

general {{
    gaps_in = {int(h["gapsIn"])}
    gaps_out = {int(h["gapsOut"])}
    border_size = {int(h["borderSize"])}
    col.active_border = rgba({accent}ff) rgba({accent}33) 45deg
    col.inactive_border = rgba({border_inactive}aa)
    layout = dwindle
}}

decoration {{
    rounding = {int(h["rounding"])}
    dim_inactive = {dim_inactive}
    dim_strength = {float(h["dimStrength"]):.2f}
    blur {{
        enabled = {blur_enabled}
        size = {int(h["blurSize"])}
        passes = {int(h["blurPasses"])}
        new_optimizations = true
        ignore_opacity = true
        noise = 0.015
        contrast = 1.05
        vibrancy = 0.22
    }}
    shadow {{
        enabled = true
        range = 14
        render_power = 3
        color = rgba(00000088)
    }}
}}

animations {{
    enabled = yes
    bezier = overshot, 0.05, 0.9, 0.1, 1.08
    bezier = smoothOut, 0.22, 1, 0.36, 1
    bezier = quick, 0.15, 0, 0.1, 1

    animation = windows, 1, 3.5, overshot, slide
    animation = windowsOut, 1, 2.8, smoothOut, popin 85%
    animation = border, 1, 4, default
    animation = fade, 1, 2.5, smoothOut
    animation = workspaces, 1, 3.8, smoothOut, slide
    animation = layers, 1, 2.8, smoothOut, popin 92%
    animation = specialWorkspace, 1, 3.5, smoothOut, slidevert
}}

# --- Modern Hyprland 0.57 Layer Rules for Quickshell Glassmorphism ---
layerrule = blur on, match:namespace ^(quickshell.*)$
layerrule = ignore_alpha 0.2, match:namespace ^(quickshell.*)$
layerrule = animation slide, match:namespace ^(quickshell-bar)$
layerrule = animation popin 90%, match:namespace ^(quickshell-launcher|quickshell-session|quickshell-osd)$
layerrule = animation slide right, match:namespace ^(quickshell-cc|quickshell-notif|quickshell-sysmon)$
layerrule = blur on, match:namespace ^(rofi)$
layerrule = ignore_alpha 0.2, match:namespace ^(rofi)$

dwindle {{
    preserve_split = yes
}}

master {{
    new_status = master
}}

xwayland {{
    force_zero_scaling = true
}}

misc {{
    disable_hyprland_logo = true
    disable_splash_rendering = true
    force_default_wallpaper = 0
    vrr = 0
    focus_on_activate = true
    mouse_move_enables_dpms = true
    key_press_enables_dpms = true
}}
"""
    HYPR_THEME.write_text(content)

    lua_content = f"""-- Managed by Quickshell apply_theme.py (preset: {t["preset"]})
hl.config({{
    general = {{
        gaps_in = {int(h["gapsIn"])},
        gaps_out = {int(h["gapsOut"])},
        border_size = {int(h["borderSize"])},
        col = {{
            active_border   = {{ colors = {{ "rgba({accent}ff)", "rgba({accent}33)" }}, angle = 45 }},
            inactive_border = "rgba({border_inactive}aa)",
        }},
    }},
    decoration = {{
        rounding     = {int(h["rounding"])},
        dim_inactive = {dim_inactive},
        dim_strength = {float(h["dimStrength"]):.2f},
        blur = {{
            enabled           = {blur_enabled},
            size              = {int(h["blurSize"])},
            passes            = {int(h["blurPasses"])},
            new_optimizations = true,
            ignore_opacity    = true,
            noise             = 0.015,
            contrast          = 1.05,
            vibrancy          = 0.22,
        }},
        shadow = {{
            enabled      = true,
            range        = 14,
            render_power = 3,
            color        = "rgba(00000088)",
        }},
    }},
    group = {{
        col = {{
            border_active   = {{ colors = {{ "rgba({accent}ff)", "rgba({accent}33)" }}, angle = 45 }},
            border_inactive = "rgba({border_inactive}aa)",
        }},
        groupbar = {{
            col = {{
                active   = "rgba({accent}ff)",
                inactive = "rgba({border_inactive}aa)",
            }},
        }},
    }},
}})

hl.layer_rule({{
    name = "quickshell-glass-blur",
    match = {{ namespace = "^(quickshell.*)$" }},
    blur = true,
    ignore_alpha = 0.2,
}})

hl.layer_rule({{
    name = "rofi-glass-blur",
    match = {{ namespace = "^(rofi)$" }},
    blur = true,
    ignore_alpha = 0.2,
}})
"""
    HYPR_THEME_LUA.write_text(lua_content)


def write_alacritty_colors(t: dict) -> None:
    ALACRITTY_COLORS.parent.mkdir(parents=True, exist_ok=True)
    r, g, b = hex_to_rgb(t["accent"])
    sel_bg = f"#{int(r*0.35):02x}{int(g*0.35):02x}{int(b*0.35):02x}"
    content = f"""# Managed by Quickshell apply_theme.py (preset: {t["preset"]})
[colors.primary]
background = "{t["bg"]}"
foreground = "{t["fg"]}"

[colors.cursor]
text = "{t["bg"]}"
cursor = "{t["accent"]}"

[colors.selection]
text = "#ffffff"
background = "{sel_bg}"
"""
    ALACRITTY_COLORS.write_text(content)


def write_hyprlock_accent(t: dict) -> None:
    if not HYPRLOCK_CONF.exists():
        return
    r, g, b = hex_to_rgb(t["accent"])
    br, bg_, bb = hex_to_rgb(t["bg"])
    text = HYPRLOCK_CONF.read_text()
    text = re.sub(r"outer_color = rgba\([^\)]+\)", f"outer_color = rgba({r}, {g}, {b}, 1.0)", text)
    text = re.sub(r"inner_color = rgba\([^\)]+\)", f"inner_color = rgba({br}, {bg_}, {bb}, 0.85)", text)
    # Update the big $TIME label color
    text = re.sub(
        r"(text = \$TIME\s+color = )rgba\([^\)]+\)",
        rf"\1rgba({r}, {g}, {b}, 1.0)",
        text,
    )
    HYPRLOCK_CONF.write_text(text)


def write_gtk_and_qt(t: dict) -> None:
    css = f"""/* Managed by Quickshell apply_theme.py (preset: {t["preset"]}) */
@define-color accent_color {t["accent"]};
@define-color accent_bg_color {t["accent"]};
@define-color accent_fg_color {t["bg"]};
@define-color window_bg_color {t["bg"]};
@define-color window_fg_color {t["fg"]};
@define-color view_bg_color {t["bgSecondary"]};
@define-color view_fg_color {t["fg"]};
@define-color headerbar_bg_color {t["bgSecondary"]};
@define-color headerbar_fg_color {t["fg"]};
@define-color card_bg_color {t["bgTertiary"]};
@define-color card_fg_color {t["fg"]};
@define-color popover_bg_color {t["bgTertiary"]};
@define-color popover_fg_color {t["fg"]};
"""
    for p in (GTK3_CSS, GTK4_CSS):
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(css)
        gtk_css = p.parent / "gtk.css"
        if not gtk_css.exists() or "@import 'colors.css';" not in gtk_css.read_text():
            gtk_css.write_text("@import 'colors.css';\n")

    ini = f"""[Settings]
gtk-application-prefer-dark-theme=true
gtk-cursor-theme-name=Bibata-Modern-Amber
gtk-cursor-theme-size=24
gtk-enable-animations=true
gtk-font-name={t["fontFamily"]}, 10
gtk-icon-theme-name=breeze-dark
gtk-theme-name=Adwaita-dark
"""
    GTK3_INI.write_text(ini)
    GTK4_INI.write_text(ini)

    # Qt5ct & Qt6ct unified dark palette
    palette = f"""[ColorScheme]
active_colors=#ff{hex_no_hash(t["fg"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["bgSecondary"])}, #ff050505, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["fg"])}, #ffffffff, #ff{hex_no_hash(t["fg"])}, #ff{hex_no_hash(t["bgSecondary"])}, #ff{hex_no_hash(t["bg"])}, #ff000000, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["bg"])}, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["bg"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["fg"])}, #80{hex_no_hash(t["fgMuted"])}
disabled_colors=#ff{hex_no_hash(t["fgDark"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["bgSecondary"])}, #ff050505, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["fgDark"])}, #ffffffff, #ff{hex_no_hash(t["fgDark"])}, #ff{hex_no_hash(t["bgSecondary"])}, #ff{hex_no_hash(t["bg"])}, #ff000000, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["fgDark"])}, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["bg"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["fg"])}, #80{hex_no_hash(t["fgDark"])}
inactive_colors=#ff{hex_no_hash(t["fg"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["bgSecondary"])}, #ff050505, #ff{hex_no_hash(t["border"])}, #ff{hex_no_hash(t["fg"])}, #ffffffff, #ff{hex_no_hash(t["fg"])}, #ff{hex_no_hash(t["bgSecondary"])}, #ff{hex_no_hash(t["bg"])}, #ff000000, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["bg"])}, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["accent"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["bg"])}, #ff{hex_no_hash(t["bgTertiary"])}, #ff{hex_no_hash(t["fg"])}, #80{hex_no_hash(t["fgMuted"])}
"""
    for qdir, qname in ((QT5CT_DIR, "qt5ct.conf"), (QT6CT_DIR, "qt6ct.conf")):
        (qdir / "colors").mkdir(parents=True, exist_ok=True)
        scheme_path = qdir / "colors/quickshell-sync.conf"
        scheme_path.write_text(palette)
        (qdir / qname).write_text(f"""[Appearance]
color_scheme_path={scheme_path}
custom_palette=true
icon_theme=breeze-dark
standard_dialogs=default
style=Fusion

[Fonts]
fixed="{t["monoFont"]},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
general="{t["fontFamily"]},10,-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
""")


def write_rofi_colors(t: dict) -> None:
    ROFI_COLORS.parent.mkdir(parents=True, exist_ok=True)
    ROFI_COLORS.write_text(f"""* {{
    background:     {t["bg"]}e6;
    background-alt: {t["bgTertiary"]}f0;
    foreground:     {t["fg"]}ff;
    accent:         {t["accent"]}ff;
    selected:       {t["accent"]}cc;
    active:         {t["green"]}ff;
    urgent:         {t["accent"]}ff;
}}
""")


def extract_wallust(theme: dict, image_path: str | None) -> dict:
    if not image_path:
        link = HOME / ".cache/hypr/current_wallpaper"
        if link.exists():
            image_path = str(link.resolve())
    if not image_path or not Path(image_path).exists():
        raise SystemExit("No valid wallpaper image for wallust")

    subprocess.run(["wallust", "run", "-s", image_path], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    # Read generated wallust json template output
    wallust_json = HOME / ".cache/wallust/quickshell-palette.json"
    if wallust_json.exists():
        data = json.loads(wallust_json.read_text())
        cols = data.get("colors", [])
        if len(cols) >= 16:
            theme["wallustColors"] = cols
            theme["preset"] = "wallust-dynamic"
            theme["accent"] = cols[9] if cols[9] else cols[1]
            # Keep deep OLED-friendly darkened tint of wallpaper background
            r, g, b = hex_to_rgb(cols[0])
            theme["bg"] = f"#{int(r*0.28):02x}{int(g*0.28):02x}{int(b*0.28):02x}"
            theme["bgSecondary"] = f"#{int(r*0.42):02x}{int(g*0.42):02x}{int(b*0.42):02x}"
            theme["bgTertiary"] = f"#{int(r*0.58):02x}{int(g*0.58):02x}{int(b*0.58):02x}"
            theme["border"] = f"#{min(255, int(r*0.85)+18):02x}{min(255, int(g*0.85)+18):02x}{min(255, int(b*0.85)+18):02x}"
    return theme


def set_nested(d: dict, dotted: str, raw_val: str) -> None:
    keys = dotted.split(".")
    cur = d
    for k in keys[:-1]:
        if k not in cur or not isinstance(cur[k], dict):
            cur[k] = {}
        cur = cur[k]
    val: object = raw_val
    if raw_val.lower() in ("true", "false"):
        val = raw_val.lower() == "true"
    else:
        try:
            val = int(raw_val) if "." not in raw_val else float(raw_val)
        except ValueError:
            val = raw_val
    cur[keys[-1]] = val


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--preset", choices=list(PRESETS.keys()))
    ap.add_argument("--cycle", action="store_true")
    ap.add_argument("--from-wallust", nargs="?", const="", default=None)
    ap.add_argument("--set", dest="sets", action="append", default=[])
    ap.add_argument("--sync", action="store_true")
    ap.add_argument("--no-hypr-reload", action="store_true")
    args = ap.parse_args()

    theme = load_theme()

    if args.cycle:
        names = list(PRESETS.keys())
        cur = theme.get("preset", names[0])
        nxt = names[(names.index(cur) + 1) % len(names)] if cur in names else names[0]
        theme["preset"] = nxt
        theme.update(PRESETS[nxt])
    elif args.preset:
        theme["preset"] = args.preset
        theme.update(PRESETS[args.preset])

    if args.from_wallust is not None:
        theme = extract_wallust(theme, args.from_wallust or None)

    for item in args.sets:
        if "=" in item:
            k, v = item.split("=", 1)
            set_nested(theme, k.strip(), v.strip())
            if k.strip() == "accent":
                theme["preset"] = "custom"

    save_theme(theme)
    write_hypr_theme(theme)
    write_alacritty_colors(theme)
    write_hyprlock_accent(theme)
    write_gtk_and_qt(theme)
    write_rofi_colors(theme)

    if not args.no_hypr_reload:
        subprocess.run(["hyprctl", "reload"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    print(json.dumps({"ok": True, "preset": theme["preset"], "accent": theme["accent"]}))


if __name__ == "__main__":
    main()
