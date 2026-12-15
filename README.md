# Elite Black/Red Hyprland Configuration

A premium, sleek Hyprland configuration with a "Deep Black and Red" aesthetic, inspired by modern minimal designs. This setup is built for performance, aesthetics, and ease of use.

---

## ✨ Premium Features
- **Interactive Installer**: A checklist menu where you pick exactly the components you want — installs `yay` for you if needed and only sets up what you selected.
- **One-Command Updates**: `./setup.sh --update` upgrades an existing install in place — per-file config merging with backups, and a live session reload.
- **Quickshell Desktop Shell**: A custom QML shell powers the status bar, app launcher, notification center + OSD, control center, session menu, and an AI sidebar — one cohesive Elite-themed package replacing Waybar/SwayNC (see [Quickshell](#-quickshell-desktop-shell)).
- **Live System Bar**: Now-playing media, CPU, RAM, network throughput, and battery — all glanceable, with click-to-act controls.
- **Screen Recording & Caffeine**: One-key screen capture to `.mp4` (with audio when available) and a keep-awake toggle for videos and long reads.
- **Screen Color Picker**: Grab any pixel's hex code straight to your clipboard (`SUPER+SHIFT+C`).
- **Smooth on High-Refresh**: Adaptive sync (VRR) plus variable-frame-rate rendering keeps motion tear-free and the GPU quiet when idle.
- **Movie-Proof Idle**: Fullscreen apps (video, games) automatically inhibit dimming, locking, and sleep — no more lock screen mid-film.
- **Coherent Dark Look**: GTK apps follow the dark theme automatically, the Bibata cursor is installed (not just configured), and XWayland apps stay sharp on scaled displays.
- **Persistent Wallpaper**: Your last-chosen wallpaper is restored automatically on login — no more blank desktop at startup.
- **Intelligent Backups**: Every installation automatically creates date-stamped backups of your existing `~/.config/` files.
- **Dynamic Theming**: Pre-configured "Elite Carbon" themes for Rofi, quickshell, and Alacritty, with wallpaper-driven accent colors via wallust.
- **Bandwidth Control**: Integrated `trickle` support for launching apps with data-saving limits.
- **Optimized Workflow**: Searchable clipboard, searchable keybinds, and quick-access network management.
- **Security-Focused**: Built-in scripts for secure, sanitized updates.

---

## 🚀 Quick Installation

### Prerequisites
- **Arch Linux** (or any Arch-based distribution). That's it — the installer offers to install `yay` for you if no AUR helper is present.

### 🛠️ Installation

1.  **Clone the Repository**:
    ```bash
    git clone https://github.com/sekkeikataki/hyprland-config-release.git
    cd hyprland-config-release
    ```

2.  **Run the Interactive Installer**:
    ```bash
    chmod +x setup.sh
    ./setup.sh
    ```

3.  **Pick your components** in the checklist menu (`SPACE` to toggle, `ENTER` to confirm). Only what you tick gets installed and set up — unticked features stay completely dormant:

    | Component | What You Get | Default |
    | :--- | :--- | :---: |
    | **Core Desktop** | Hyprland, Quickshell, Rofi, wlogout, Alacritty, portals, dotfiles | Always |
    | **Media** | Screenshots (grim/slurp/swappy), volume/brightness OSD, media keys | ✅ |
    | **Bluetooth** | Blueman applet + manager | ✅ |
    | **Theming** | Dynamic UI colors from your wallpaper (wallust) | ✅ |
    | **Laptop** | Tablet mode, auto-rotation, night light, power modes, battery care | ✅ |
    | **Network** | Multi-PC interconnect: SSH, `.local` discovery, VNC over SSH | ✅ |
    | **Streaming** | Parsec-style desktop streaming (Sunshine + Moonlight) | ✅ |
    | **Extras** | Bandwidth-limited app launcher (trickle) | ✅ |
    | **GRUB Theme** | Elite boot theme (needs sudo) | ⬜ |

    The installer backs up any existing configs with date-stamped copies, preserves your per-machine `local.conf` on redeploys, and only enables the services (SSH, avahi, Sunshine) belonging to components you selected.

### 🔄 Updating an Existing Install

Already running this setup? Upgrade in place — no reinstall, no logout:

```bash
cd hyprland-config-release
./setup.sh --update
```

Update mode:
- **Pulls the latest repo** and remembers the components you picked at install time (no menu to re-answer).
- **Installs only packages newly added** to your components (`--needed` skips everything you already have).
- **Merges configs per-file**: untouched files are skipped, changed files are updated with your previous version kept next to them as `.bak_<date>`, and new files are simply added.
- **Never touches `hypr/local.conf`** — keep your monitor layout and personal tweaks there and updates will never overwrite them.
- **Live-reloads** Hyprland, Quickshell, and Rofi so changes apply immediately.

### 🖥️ Per-Machine Configuration

Monitor layout and other machine-specific settings live in `~/.config/hypr/local.conf`, so the same dotfiles run on a desktop and a laptop without edits to the shared config. Adjust it per machine (run `hyprctl monitors` for your monitor names) — `setup.sh` preserves your existing `local.conf` when redeploying.

---

## 🛠️ Components & Architecture

| Component | Tool | Rationale & Feature |
| :--- | :--- | :--- |
| **Window Manager** | **Hyprland** | Dynamic tiling with GPU-accelerated animations and smart gaps. |
| **Desktop Shell** | **Quickshell** | Custom QML shell: status bar (Network, CPU, RAM, Battery, Media), app launcher, notification center + OSD, control center, session menu, and AI sidebar. |
| **App Launcher** | **Quickshell** + **Rofi** | Quickshell launcher on `SUPER+D`; Rofi carbon-themed drun/window/script menus on `SUPER+Space` / `SUPER+Tab`. |
| **Notifications** | **Quickshell** | High-contrast red notifications + OSD, a full control center (now-playing media, volume slider, quick actions), and a tray bell with unread count and Do-Not-Disturb. |
| **Power Menu** | **wlogout** | Elegant full-screen overlay for session management. |
| **Terminal** | **Alacritty** | Blazing fast terminal with JetBrains Mono Nerd Font integration. |
| **Wallpapers** | **swww** | Hardware-accelerated wallpaper daemon with smooth fade transitions. |
| **Clipboard** | **cliphist** | Persistent clipboard that handles both text and images. |

---

## 🐚 Quickshell Desktop Shell

The bar, launcher, notifications, control center, session menu, and AI sidebar are all one custom QML shell built with [Quickshell](https://quickshell.outfoxxed.me/). It lives in `dotfiles/.config/quickshell/` and is started automatically by Hyprland (`exec-once = quickshell`).

**Keybindings** (all call `quickshell ipc call shell ...`):

| Shortcut | Opens |
| :--- | :--- |
| `SUPER + D` | App Launcher |
| `SUPER + N` | Notification Center |
| `SUPER + C` | Control Center (media, volume, quick toggles) |
| `SUPER + X` | Session / Logout Menu |
| `SUPER + A` | AI Sidebar (local + cloud chat) |
| `SUPER + Escape` | Close all open overlays |

**Notes**
- Runtime state (`theme.json`, `dnd_enabled`, `*_config.json`) is git-ignored and recreated with built-in defaults on first run — no setup needed.
- The AI sidebar's Python helpers need `python-requests` (installed automatically with the core group).
- Waybar and SwayNC configs still ship in the repo but stay dormant; Quickshell is the active shell.

---


- **Colors**: Deep Black (`#000000`) background with Vibrant Red (`#FF0000`) accents.
- **Typography**: `JetBrains Mono Nerd Font` for consistent, readable iconography and text.
- **Opacity**: Active windows are 100% opaque, while inactive windows and UI elements use a subtle 80-90% transparency with background blur.
- **Animations**: Snap-to-position windows and smooth workspace cross-fades.

---

## 📜 Custom Scripts & Automation

This configuration includes a suite of custom scripts located in `~/.config/hypr/scripts/` and `~/.config/rofi/scripts/`:

### Hyprland Utilities
- **`battery_monitor.sh`**: Background daemon that sends urgent notifications when battery levels drop below 15% or reach 100%.
- **`media_osd.sh`**: A custom On-Screen Display widget for volume and brightness controls, providing visual feedback without a heavy status bar update.
- **`screenshot_tool.sh`**: Automated screen capture. Fullscreen (`SUPER+S`) or region selection (`SUPER+SHIFT+S`). Images are saved to `~/Pictures/Screenshots/`.
- **`screen_record.sh`**: One-key screen recording with `wf-recorder` — focused monitor (`SUPER+ALT+R`) or a selected region (`SUPER+ALT+SHIFT+R`), with audio when a sink is available. A blinking indicator in the bar shows while recording; videos land in `~/Videos/Recordings/`.
- **`idle_inhibitor.sh`**: "Caffeine" toggle (`SUPER+SHIFT+I` or click the bar's coffee icon) that pauses idle dimming, locking, and sleep — then restores the correct laptop/desktop profile when you turn it off.
- **`wallpaper.sh`**: Restores your last-used wallpaper on login and remembers new choices, so the desktop is never blank at startup.
- **`hints_popup.sh`**: A quick-start popup of essential shortcuts, generated live from `hyprland.conf` so it never goes stale.

### Rofi Menus
- **`wallpaper_select.sh`**: A visual menu to browse and apply wallpapers from your library.
- **`network_manager.sh`**: A complete Rofi interface for `nmcli` to connect to Wi-Fi and toggle Ethernet.
- **`keybinds.sh`**: A searchable database of every shortcut defined in your `hyprland.conf`.
- **`throttled_launcher.sh`**: A specialized launcher that uses `trickle` to limit the bandwidth of specific applications on startup.

---

## ⌨️ Key Bindings (SUPER = Win key)

| Shortcut | Action |
| :--- | :--- |
| `SUPER + Return` | Open Terminal (Alacritty) |
| `SUPER + Q` | Close Active Window |
| `SUPER + SHIFT + Q` | Power/Session Menu (wlogout) |
| `SUPER + D` | Application Launcher (Quickshell) |
| `SUPER + Space` | Application Launcher (Rofi, alternative) |
| `SUPER + Tab` | Active Window Switcher |
| `SUPER + C` | Control Center (Quickshell) |
| `SUPER + Escape` | Close All Quickshell Overlays |
| `SUPER + F` | Toggle Fullscreen |
| `SUPER + W` | Change Wallpaper |
| `SUPER + V` | Clipboard History Manager |
| `SUPER + SHIFT + V` | Delete an Entry from Clipboard History |
| `SUPER + S` | Screenshot (Fullscreen) |
| `SUPER + SHIFT + S` | Screenshot (Select Area) |
| `SUPER + ALT + R` | Screen Record — Fullscreen (Toggle) |
| `SUPER + ALT + SHIFT + R` | Screen Record — Select Area (Toggle) |
| `SUPER + SHIFT + C` | Color Picker (hex → clipboard) |
| `SUPER + SHIFT + I` | Caffeine — Keep Screen Awake (Toggle) |
| `SUPER + A` | AI Sidebar (Quickshell) |
| `SUPER + H` | Keybind Hints |
| `SUPER + SHIFT + K` | Search All Keybinds |
| `SUPER + R` | Remote PC Menu (SSH / View Screen) |
| `SUPER + SHIFT + R` | Share My Screen on LAN (Toggle) |
| `SUPER + SHIFT + M` | Streaming Host Toggle (Sunshine) |
| `SUPER + N` | Notification Center (Quickshell) |
| `SUPER + SHIFT + N` | Night Light Toggle |
| `SUPER + SHIFT + P` | Cycle Power Modes |
| `SUPER + SHIFT + B` | Battery Conservation Toggle (Lenovo) |
| `SUPER + SHIFT + O` | On-Screen Keyboard Toggle |
| `SUPER + T` | Toggle Floating Mode |
| `SUPER + P` | Toggle Pseudotile |
| `SUPER + E` | Toggle Split Direction |
| `SUPER + Arrow Keys` | Move Focus |
| `SUPER + SHIFT + Arrow Keys` | Swap Window with Neighbor |
| `SUPER + CTRL + Arrow Keys` | Resize Active Window |
| `SUPER + [0-9]` | Switch Workspaces |
| `SUPER + Mouse Wheel` | Cycle Workspaces |
| `SUPER + , / .` | Cycle Workspaces (Keyboard) |
| `SUPER + X` | Session/Logout Menu (Quickshell) |
| `SUPER + SHIFT + X` | Jump Back to Last Workspace |
| `SUPER + `` ` `` | Toggle Scratchpad Workspace |
| `Print` / `SHIFT + Print` | Screenshot (Fullscreen / Area) |

---

## 💻 Laptop & 2-in-1 Features (Lenovo Yoga)

The same config runs on both a desktop and a convertible laptop. Every laptop feature below is **hardware-gated**: it detects the required hardware at runtime and stays completely inert on a desktop, so nothing changes on machines without a battery, lid, or tablet-mode switch.

| Windows Feature | Linux Equivalent Here | How It Activates |
| :--- | :--- | :--- |
| Tablet Mode | `tablet_mode.sh` | Automatically when the screen is flipped past 360° |
| Touch Keyboard | `wvkbd` | Auto in tablet mode, or `SUPER + SHIFT + O` |
| Auto-Rotation | `auto_rotate.sh` (iio-sensor-proxy) | Automatically in tablet mode; rotates touch input too |
| Night Light | `night_light.sh` (hyprsunset) | `SUPER + N` |
| Power Mode Slider | `power_profile.sh` (power-profiles-daemon) | `SUPER + SHIFT + P` |
| Lenovo Vantage Battery Care | `battery_conservation.sh` (caps charge ~80%) | `SUPER + SHIFT + B` |
| Screen & Sleep Timeouts | `hypridle.conf` (dim → lock → screen off → suspend) | Auto-started; desktops get a gentler profile (lock + screen off only, no suspend) |
| Docked Lid Behavior | `clamshell.sh` | Lid close with external monitor = keep working; alone = lock |
| Precision Touchpad Gestures | Hyprland gestures | 3-finger swipe switches workspaces |

> **Note**: If tablet mode doesn't trigger on your convertible, run `hyprctl devices` and adjust the switch name in `hyprland.conf` to match your machine.

---

## 🌐 Multi-PC Interconnect & Screen Sharing

Run these dotfiles on all your machines and they can find and use each other over your home network:

- **Discovery**: machines advertise themselves via mDNS, so they're reachable as `<hostname>.local` — no IP addresses to remember. Enabled by the optional interconnect step in `setup.sh`.
- **Remote PC menu** (`SUPER + R`): a Rofi menu that lists your other machines and offers:
  - **Open Terminal (SSH)** — a full shell on the other PC.
  - **Stream Desktop (Moonlight)** — Parsec-style low-latency streaming via [Sunshine](https://app.lizardbyte.dev/Sunshine/): hardware-encoded H.264/HEVC at 60+ fps with audio and gamepad support. Smooth enough for video and gaming. First time per machine: pair Moonlight with the host (PIN entered at `https://<host>:47990`).
  - **View Screen (VNC over SSH)** — starts `wayvnc` on the remote machine and views/controls its desktop through an SSH tunnel. Higher latency than Moonlight and no audio, but zero pairing and nothing exposed on the network — the right tool for quick admin work. Requires SSH keys (`ssh-copy-id user@other-pc.local`, one time).
- **Share my screen** (`SUPER + SHIFT + R`): quick unauthenticated VNC share on port 5900 for another viewer on your LAN. A persistent warning is shown while it's on — use the SSH-tunneled option above when possible, and only use this on networks you trust.
- **Streaming host toggle** (`SUPER + SHIFT + M`): starts/stops the Sunshine host on this machine so other PCs can stream from it with Moonlight. `setup.sh` can also enable it permanently as a user service.
- **AI on the other computer**: once SSH keys are exchanged, an AI assistant (e.g. Claude Code) running on one machine can operate the other one — `ssh yoga.local 'command'` works passwordlessly, so you can ask it to build, fix, or fetch things on the second PC.
- **App screen sharing fixed**: `xdg-desktop-portal-hyprland` is now installed and the portal environment is set at startup, so sharing your screen in Discord, browser calls, and OBS works.

---

## 🖼️ Dynamic Theming (Wallust)

Picking a wallpaper (`SUPER + W`) regenerates the SwayNC and Rofi color files from the image via [wallust](https://codeberg.org/explosion-mental/wallust) — the config and templates ship in `dotfiles/.config/wallust/`. quickshell's Elite palette lives in `Modules/Theme.qml`. The Hyprland border/base theme stays Elite Black/Red by design.

---

## 🥾 Boot & Login Themes

- **GRUB**: `setup.sh` offers to install the Elite GRUB theme (copies it to `/boot/grub/themes/elite` and sets `GRUB_THEME` in your existing `/etc/default/grub`). The file `system/grub/config` is a **reference only** — it contains machine-specific kernel parameters.
- **SDDM**: copy `system/sddm/theme.conf` into your SDDM theme's folder (e.g. `/usr/share/sddm/themes/<name>/`) and `system/sddm/elite_v2.png` into its `backgrounds/` directory.

---

*Enjoy your premium Hyprland experience.*
