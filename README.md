# Elite Black/Red Hyprland Configuration

A premium, sleek Hyprland configuration with a "Deep Black and Red" aesthetic, inspired by modern minimal designs.

## Features
- **Interactive Installer**: Easy-to-use `setup.sh` that handles dependencies and backups.
- **Window Manager**: Hyprland (JaKooLit style layout)
- **Bar**: Waybar (Customized module layout with network, battery, and media status)
- **Launcher**: Rofi (Carbon theme with application and window search)
- **Notifications**: SwayNC (Clean, themed notification center)
- **Logout Menu**: wlogout (Integrated with custom icons)
- **Aesthetics**: Premium dark mode with vibrant red accents and smooth animations.
- **Tools**: Clipboard management (cliphist), screenshots (grim/slurp), and battery monitoring.

## Key Bindings (SUPER = Win key)

### General
- `SUPER + Return` : Open Alacritty Terminal
- `SUPER + Q` : Close active window
- `SUPER + SHIFT + Q` : Open Logout Menu (wlogout)
- `SUPER + D` or `SUPER + Space` : Application Launcher (Rofi)
- `SUPER + Tab` : Window Switcher
- `SUPER + F` : Toggle Fullscreen
- `SUPER + SHIFT + F` : Toggle Fullscreen (Global)

### Tools & Scripts
- `SUPER + W` : Wallpaper Selector
- `SUPER + V` : Clipboard History (cliphist)
- `SUPER + S` : Screenshot (Full Screen)
- `SUPER + SHIFT + S` : Screenshot (Area Select)
- `SUPER + H` : Show Keybind Hints Popup
- `SUPER + SHIFT + K` : Full Keybind Search Menu

### Media & System
- `Volume Up/Down/Mute` : Media keys with themed OSD
- `Brightness Up/Down` : Brightness keys with themed OSD
- `SUPER + Arrow Keys` : Change focus (Left, Right, Up, Down)
- `SUPER + [1-0]` : Switch to Workspace 1-10
- `SUPER + SHIFT + [1-0]` : Move Window to Workspace 1-10

## Prerequisites
- Arch Linux (or Arch-based distro)
- An AUR helper (`yay` or `paru`)

## Installation
1. Clone this repository:
   ```bash
   git clone https://github.com/sekkeikataki/hyprland-config-release.git
   cd hyprland-config-release
   ```
2. Run the interactive installer:
   ```bash
   ./setup.sh
   ```
3. Follow the on-screen prompts to install packages and deploy dotfiles.

## Post-Installation
- **Monitors**: Open `~/.config/hypr/hyprland.conf` and adjust the `monitor` lines to match your hardware.
- **Keybinds**: Press `SUPER + H` to view basic hints or `SUPER + SHIFT + K` to search all keybinds.

## Automated Updates
This repository is managed by **Antigravity**. Any changes made to the system configurations during our conversations can be automatically synced and pushed here.
- To push latest changes: Simply say **"push"**.
- Antigravity will sanitize all files and check for security leaks before every push.

## Credits
- Based on JaKooLit's Hyprland Dots architecture.
- Themes and scripts optimized by Antigravity AI.
