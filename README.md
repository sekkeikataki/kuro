# Elite Black/Red Hyprland Configuration

A premium, sleek Hyprland configuration with a "Deep Black and Red" aesthetic, inspired by modern minimal designs.

## 🚀 Quick Installation

### Prerequisites
- **Arch Linux** (or any Arch-based distribution).
- **AUR Helper**: `yay` or `paru` must be installed.

### Setup
1. **Clone the repository**:
   ```bash
   git clone https://github.com/sekkeikataki/hyprland-config-release.git
   cd hyprland-config-release
   ```
2. **Run the interactive installer**:
   ```bash
   ./setup.sh
   ```
3. **Follow the prompts**: The script will install dependencies and deploy configurations safely (with backups).

### Post-Installation
- **Monitors**: Open `~/.config/hypr/hyprland.conf` and adjust the `monitor` lines to match your specific hardware.
- **Keybinds**: Press `SUPER + H` to view basic hints or `SUPER + SHIFT + K` for a full searchable keybind list.

---

## 🛠️ Components & Why They're Used

| Component | Tool | Purpose & Rationale |
| :--- | :--- | :--- |
| **Window Manager** | **Hyprland** | A dynamic tiling Wayland compositor that provides smooth animations and highly customizable window rules. |
| **Status Bar** | **Waybar** | Chosen for its extreme flexibility and low resource usage. It provides real-time system monitoring (CPU, RAM, Battery, Network). |
| **App Launcher** | **Rofi** | A themed application and window switcher. We use the `rofi-wayland` fork for native Wayland support and custom carbon-red aesthetics. |
| **Notifications** | **SwayNC** | A notification daemon with a built-in control center, allowing you to manage "Do Not Disturb" and clear notifications with a modern UI. |
| **Power Menu** | **wlogout** | Provides a visually appealing, full-screen logout/shutdown menu with custom red-accented icons. |
| **Terminal** | **Alacritty** | A cross-platform, GPU-accelerated terminal emulator focused on performance and simplicity. |
| **Wallpapers** | **swww** | A specialized Wayland wallpaper daemon that supports smooth transition effects and animated GIF wallpapers. |
| **Clipboard** | **cliphist** | Used to maintain a persistent clipboard history that is searchable via Rofi (`SUPER + V`). |
| **Screenshots** | **Grim/Slurp** | The industry standard for Wayland; `Grim` captures the pixels while `Slurp` allows you to select specific areas of the screen. |

---

## ⌨️ Key Bindings (SUPER = Win key)

### System Controls
- `SUPER + Return` : Open Alacritty Terminal
- `SUPER + Q` : Close active window
- `SUPER + SHIFT + Q` : Open Logout Menu (wlogout)
- `SUPER + D` or `SUPER + Space` : Application Launcher (Rofi)
- `SUPER + Tab` : Window Switcher
- `SUPER + F` : Toggle Fullscreen
- `SUPER + SHIFT + F` : Toggle Fullscreen (Global)

### Productivity & Tools
- `SUPER + W` : Wallpaper Selector (Themed menu)
- `SUPER + V` : Clipboard History (Searchable via Rofi)
- `SUPER + S` : Screenshot (Full Screen)
- `SUPER + SHIFT + S` : Screenshot (Area Select)
- `SUPER + H` : Show Keybind Hints Popup
- `SUPER + SHIFT + K` : Full Keybind Search Menu

### Navigation & Workspaces
- `SUPER + Arrow Keys` : Change focus (Left, Right, Up, Down)
- `SUPER + [1-0]` : Switch to Workspace 1-10
- `SUPER + SHIFT + [1-0]` : Move Window to Workspace 1-10

---

## 🤖 Automated Updates
This repository is managed by **Antigravity AI**.
- To push latest changes: Simply say **"push"**.
- Antigravity will automatically sanitize all files and check for security leaks before every update.

## Credits
- Based on JaKooLit's Hyprland Dots architecture.
- Themes and scripts optimized by Antigravity AI.
