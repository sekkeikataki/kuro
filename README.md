# Kuro

**A frosted-glass Wayland desktop environment** built on **Hyprland 0.57 (Lua)** and **Quickshell 0.3**, engineered for both high-refresh multi-monitor desktops and 2-in-1 laptops.

*Current Release: **Kuro v1.0 — Crimson Glass***

![Kuro Desktop](assets/v1/desktop.jpg)

### Feature Showcase

| Command Palette (`SUPER + D`) | Theme & Shell Studio (`SUPER + I`) |
| :---: | :---: |
| ![Command Palette](assets/v1/closeups/launcher.jpg) | ![Settings Control Center](assets/v1/closeups/settings.jpg) |

| Live Theme Switching (`SUPER + Shift + T`) | Control Center (`SUPER + C`) |
| :---: | :---: |
| ![Cyber Violet Preset](assets/v1/closeups/theme-cyber.jpg) | ![Control Center](assets/v1/closeups/control-center.jpg) |

| Wallpaper Carousel (`SUPER + W`) | System Monitor |
| :---: | :---: |
| ![Wallpaper Carousel](assets/v1/closeups/wallpaper-picker.jpg) | ![System Monitor](assets/v1/closeups/system-monitor.jpg) |

| Native PipeWire / IPC MediaOSD | Auto-Hide Glass Dock |
| :---: | :---: |
| ![Media OSD](assets/v1/closeups/media-osd.jpg) | ![Glass Dock](assets/v1/closeups/dock.jpg) |

| Power & Session Menu (`SUPER + X`) | Bundled 4K Wallpaper (`assets/v1/kuro-crimson-glass-4k.jpg`) |
| :---: | :---: |
| ![Session Menu](assets/v1/closeups/session-menu.jpg) | ![Kuro 4K Wallpaper](assets/v1/kuro-crimson-glass-4k.jpg) |

---

## Highlights (Version 1.0)

- **Live Reactive Theme Engine**: `Modules/Theme.qml` watches `theme.json` via `FileView` for sub-frame updates with zero restart. `apply_theme.py` propagates presets, custom accents, glass opacity, bar layout, and Wallust wallpaper palettes atomically across **Quickshell, Hyprland (`theme.lua`), Alacritty, Hyprlock, GTK3/4, Qt5/6 (`qt5ct`/`qt6ct`), and Rofi**.
- **7 Built-in Presets + Dynamic Wallust**: `elite-crimson`, `cyber-violet`, `catppuccin-mocha`, `nord-frost`, `emerald-matrix`, `amber-forge`, `oled-mono`, plus live wallpaper color extraction (`Super+Shift+T` cycles presets instantly).
- **Frosted-Glass Floating / Docked Bar**: Per-monitor scaling, top/bottom positioning, spring-animated workspace pills with wheel switching, native **MPRIS** media pill with centered mirrored **CAVA** 8-bar audio visualizer, native **PipeWire** scroll-volume, CPU/RAM/temp stats, tray, notifications, and clock.
- **Raycast-Style Command Palette (`Super+D`)**: Real Freedesktop app icons (`Quickshell.iconPath`), smart prefix/word ranking, clickable mode pills (`Tab` to cycle), `= ` math calculator, `@ ` live `cliphist` clipboard search, `: ` instant Settings jump, `theme ` live preset switcher, and `> ` command runner.
- **Native Quickshell Overlays**:
  - **Control Center (`Super+C`)**: Native PipeWire master + **per-app audio stream mixer**, MPRIS album-art card, quick toggles (DND, Night Light, Caffeine, Theme, Wallpaper, Power), plus auto-detected laptop **Battery** and **Brightness** controls.
  - **Wallpaper Carousel (`Super+W`)**: Visual thumbnail strip over `awww-daemon` with keyboard/wheel browsing and 1-click Wallust palette sync.
  - **Workspace & Window Overview (`Super+Tab`)**: Workspace-grouped frosted glass grid with real app icons (left-click focus, middle-click close).
  - **Auto-Hide Glass Dock**: Bottom-edge hover dock with pinned apps, running indicator dots, and toggles in Settings.
  - **Native MediaOSD & Notification Center (`Super+N`)**: Zero-spam PipeWire volume OSD + frosted glass notification toasts with app icons and timeout progress bars.
  - **Session Menu (`Super+X`)**: Frosted glass power overlay with single-key shortcuts (`L` Lock, `S` Suspend, `H` Hibernate, `R` Reboot, `P` Power Off, `E` Logout).
  - **50-Page Settings Control Center (`Super+I`)**: Frosted glass window with Back/Forward history (`Alt+Left`/`Alt+Right`), `Ctrl+K` instant search, Quick Access strip, and a live **Theme & Shell Studio**.
- **Portable Desktop + 2-in-1 Laptop Support**: Auto-detects battery, display backlight, dual-GPU VRAM (prefers discrete GPU, falls back to iGPU), tablet mode switches, clamshell lid handling, and preserves per-machine `~/.config/hypr/local.conf`.

---

## Installation & Updates

### Fresh Install (Arch Linux / Arch-based)

```bash
git clone https://github.com/sekkeikataki/kuro.git
cd kuro
chmod +x setup.sh
./setup.sh
```

### Update an Existing Install In-Place

```bash
cd kuro
git pull
./setup.sh --update
```

`setup.sh --update` installs newly added packages (`cava`, `qt5ct`, `qt6ct`, etc.), backs up modified configs with date-stamped `.bak_*` copies, preserves `~/.config/hypr/local.conf`, runs `apply_theme.py --sync`, and live-reloads Hyprland and Quickshell.

---

## Keybindings

| Shortcut | Action |
| :--- | :--- |
| `SUPER + Return` | Open Terminal (Alacritty) |
| `SUPER + D` | Quickshell Command Palette (`=calc`, `@clip`, `:settings`, `theme`, `>run`) |
| `SUPER + Tab` | Quickshell Workspace & Window Overview |
| `SUPER + W` | Quickshell Visual Wallpaper Carousel (`awww` + Wallust) |
| `SUPER + I` | Quickshell Settings Control Center (`Theme & Shell Studio`) |
| `SUPER + C` | Quickshell Control Center (Mixer, Media, Quick Toggles) |
| `SUPER + N` | Quickshell Notification Center |
| `SUPER + X` | Quickshell Power & Session Menu |
| `SUPER + Shift + T` | Cycle Desktop Theme Preset Live |
| `SUPER + Escape` | Close All Quickshell Overlays |
| `SUPER + L` | Lock Screen (`hyprlock` frosted glass + live MPRIS) |
| `SUPER + Q` | Close Active Window |
| `SUPER + F` / `SUPER + T` | Fullscreen / Toggle Floating |
| `SUPER + 1..0` | Switch Workspace (multi-monitor aware via `workspace_router.py`) |
| `SUPER + S` / `SUPER + Shift + S` | Screenshot Fullscreen / Area |
| `SUPER + Shift + C` | Color Picker (`hyprpicker -a`) |
| `SUPER + Shift + I` | Caffeine (Idle Inhibitor Toggle) |
| `SUPER + Alt + R` | Screen Record Toggle |
| `SUPER + V` | Rofi Clipboard Manager |
| `SUPER + Space` | Rofi App Launcher (Fallback) |

---

## Architecture

| Layer | Component | Notes |
| :--- | :--- | :--- |
| **Compositor** | Hyprland 0.57 (`hyprland.lua` + `theme.lua`) | Native Lua config, frosted glass `hl.layer_rule` blur, smart gaps |
| **Desktop Shell** | Quickshell 0.3 (`dotfiles/.config/quickshell/`) | Native `Pipewire`, `Mpris`, `FileView`, `SystemTray`, `Notifications` |
| **Theme Engine** | `scripts/apply_theme.py` + `wallust` | Single source of truth in `theme.json`, propagates to all toolkits |
| **Wallpapers** | `awww-daemon` + `hypr/scripts/wallpaper.sh` | Multi-monitor transitions + `~/.cache/hypr/current_wallpaper` for Hyprlock |
| **Audio Visualizer** | `cava` + `Services/AudioVisualizer.qml` | PipeWire backend, only runs when media is playing (zero idle CPU) |
| **GTK / Qt** | `gtk-3.0`, `gtk-4.0`, `qt5ct`, `qt6ct` | Unified dark palette + `Bibata-Modern-Amber` cursor |
| **Terminal** | Alacritty (`alacritty.toml` + `colors.toml`) | Live-reloads palette on theme/wallpaper change |

---

## Security & Portability

- All secrets, API keys, credentials, runtime state (`session-restore.json`, `dnd_enabled`, `updates_last_check`), backups (`*.bak*`), and per-machine monitor layouts (`local.conf`, `workspace-monitors.json`) are excluded via `.gitignore`.
- CI runs `shellcheck -S warning`, `bash -n`, and JSON validation on every push.
