# Elite Black/Red Hyprland Configuration

A premium, sleek Hyprland configuration with a "Deep Black and Red" aesthetic, inspired by modern minimal designs. This setup is built for performance, aesthetics, and ease of use.

---

## ✨ Premium Features
- **Smart Installer**: Detects your AUR helper (`yay`/`paru`) and handles all dependencies automatically.
- **Intelligent Backups**: Every installation automatically creates date-stamped backups of your existing `~/.config/` files.
- **Dynamic Theming**: Pre-configured "Elite Carbon" themes for Rofi, Waybar, and Alacritty.
- **Bandwidth Control**: Integrated `trickle` support for launching apps with data-saving limits.
- **Optimized Workflow**: Searchable clipboard, searchable keybinds, and quick-access network management.
- **Security-Focused**: Built-in scripts for secure, sanitized updates.

---

## 🚀 Quick Installation

### Prerequisites
- **Arch Linux** (or any Arch-based distribution).
- **AUR Helper**: `yay` or `paru` must be installed.

### 🛠️ Installation

1.  **Clone the Repository**:
    ```bash
    git clone https://github.com/sekkeikataki/hyprland-config-release.git
    cd hyprland-config-release
    ```

2.  **Run the Setup Script**:
    ```bash
    chmod +x setup.sh
    ./setup.sh
    ```
    *The script will guide you through package installation and configuration deployment.*

---

## 🛠️ Components & Architecture

| Component | Tool | Rationale & Feature |
| :--- | :--- | :--- |
| **Window Manager** | **Hyprland** | Dynamic tiling with GPU-accelerated animations and smart gaps. |
| **Status Bar** | **Waybar** | Features custom modules for Network, CPU, RAM, Battery, and Media. |
| **App Launcher** | **Rofi** | Custom carbon-themed drun, window, and script menus. |
| **Notifications** | **SwayNC** | High-contrast red notifications with an integrated action center. |
| **Power Menu** | **wlogout** | Elegant full-screen overlay for session management. |
| **Terminal** | **Alacritty** | Blazing fast terminal with JetBrains Mono Nerd Font integration. |
| **Wallpapers** | **swww** | Hardware-accelerated wallpaper daemon with smooth fade transitions. |
| **Clipboard** | **cliphist** | Persistent clipboard that handles both text and images. |

---

## 🎨 Design Philosophy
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
- **`hints_popup.sh`**: A quick-start guide that displays essential shortcuts in a themed popup.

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
| `SUPER + Space` | Application Launcher (Rofi) |
| `SUPER + Tab` | Active Window Switcher |
| `SUPER + F` | Toggle Fullscreen |
| `SUPER + W` | Change Wallpaper |
| `SUPER + V` | Clipboard History Manager |
| `SUPER + S` | Screenshot (Fullscreen) |
| `SUPER + SHIFT + S` | Screenshot (Select Area) |
| `SUPER + H` | Keybind Hints |
| `SUPER + SHIFT + K` | Search All Keybinds |
| `SUPER + T` | Toggle Floating Mode |
| `SUPER + P` | Toggle Pseudotile |
| `SUPER + E` | Toggle Split Direction |
| `SUPER + Arrow Keys` | Move Focus |
| `SUPER + SHIFT + Arrow Keys` | Swap Window with Neighbor |
| `SUPER + CTRL + Arrow Keys` | Resize Active Window |
| `SUPER + [0-9]` | Switch Workspaces |
| `SUPER + Mouse Wheel` | Cycle Workspaces |
| `SUPER + `` ` `` | Toggle Scratchpad Workspace |
| `Print` / `SHIFT + Print` | Screenshot (Fullscreen / Area) |

---

---

*Enjoy your premium Hyprland experience.*
