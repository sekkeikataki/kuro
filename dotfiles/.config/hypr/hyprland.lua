-- ==============================================================================
-- File: hyprland.lua
-- Architecture: Elite Black/Red Theme
-- Description: Main configuration for Hyprland (0.57+ Lua config format).
-- Migrated from hyprland.conf + theme.conf + local.conf, since hyprlang .conf
-- support was removed in Hyprland 0.57. Reloads automatically on save.
-- ==============================================================================

------------------
---- MONITORS ----
------------------
-- Machine-specific monitor layout. The block between the markers is rewritten
-- automatically by Quickshell's Display Configuration Manager
-- (Settings/scripts/display_config_manager.py) — edit it there, not by hand.
-- __MONITORS_BEGIN__
-- Machine-specific monitor rules. Generated/Updated by Quickshell
-- Display Configuration Manager. Do not edit between the markers.
hl.monitor({ output = "DP-3", mode = "2560x1440@165", position = "0x0", scale = 1 })
hl.monitor({ output = "HDMI-A-1", mode = "1920x1080@144", position = "2560x0", scale = 1 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
-- __MONITORS_END__

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------
-- These ensure that apps know they are running in a Wayland/Hyprland session.
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Run Qt, Firefox, and Electron apps natively on Wayland (sharper rendering, no XWayland blur)
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
-- GTK/Clutter apps prefer Wayland but fall back to X11; fixes blank Java windows.
hl.env("GDK_BACKEND", "wayland,x11")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")

-- Cursor theme (Bibata >= 2.0 ships hyprcursor variants)
hl.env("XCURSOR_THEME", "Bibata-Modern-Amber")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Amber")
hl.env("HYPRCURSOR_SIZE", "24")

-------------------
---- AUTOSTART ----
-------------------
-- Runs once per Hyprland session (equivalent of the old exec-once).
hl.on("hyprland.start", function()
    hl.exec_cmd("systemctl --user start hyprpolkitagent")          -- Polkit agent (GUI auth prompts)
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP") -- Required for screen sharing in apps (portals)
    hl.exec_cmd("awww-daemon")                                     -- Wallpaper daemon
    hl.exec_cmd("~/.config/hypr/scripts/wallpaper.sh init")        -- Restore last/default wallpaper on login
    hl.exec_cmd("quickshell")                                      -- Status bar & desktop shell (handles notifications)
    -- hl.exec_cmd("waybar")                                       -- Legacy status bar (shell_toggle.sh manages this)
    -- hl.exec_cmd("swaync")                                       -- Legacy notification daemon (shell_toggle.sh manages this)
    hl.exec_cmd("blueman-applet")                                  -- Bluetooth tray + pairing agent
    hl.exec_cmd("wl-paste --type text --watch cliphist store")     -- Store text in clipboard history
    hl.exec_cmd("wl-paste --type image --watch cliphist store")    -- Store images in clipboard history
    hl.exec_cmd("~/.config/hypr/scripts/battery_monitor.sh &")     -- Monitor battery levels
    hl.exec_cmd("nm-applet --indicator")                           -- Network tray applet
    hl.exec_cmd("~/.config/hypr/scripts/session_services.sh")      -- Idle management (laptop or desktop profile)
    hl.exec_cmd("~/.config/hypr/scripts/restore-session.sh")       -- Reopen last session's apps on their workspaces
    hl.exec_cmd("gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'")   -- GTK apps follow the dark theme
    hl.exec_cmd("gsettings set org.gnome.desktop.interface gtk-theme 'Adwaita-dark'")     -- ...including GTK3 apps that ignore color-scheme
end)

-----------------------
---- LOOK AND FEEL ----
-----------------------
-- Aesthetics: Black and Red, Smart Gaps (previously theme.conf)

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(ff3333ff)", "rgba(00000000)" }, angle = 45 }, -- Ghost Red
            inactive_border = "rgba(333333aa)",                                                -- Dark Grey
        },
        layout = "dwindle",
    },
})

hl.config({
    decoration = {
        rounding       = 12,
        dim_inactive   = true,
        dim_strength   = 0.2,

        blur = {
            enabled          = true,
            size             = 8,
            passes           = 2,      -- 2 passes look nearly identical to 3 at this size, but cost ~33% less GPU
            new_optimizations = true,
            ignore_opacity   = true,
            noise            = 0.02,
        },

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = "rgba(1a1a1aee)",
        },
    },
})

hl.config({
    animations = {
        enabled = true,
    },
})

-- Curves: a gentle overshoot for windows, a smooth ease-out for the rest.
hl.curve("overshot",     { type = "bezier", points = { {0.05, 0.9},  {0.1, 1.1}   } })
hl.curve("cubic",        { type = "bezier", points = { {0.54, 0.22}, {0.07, 0.99} } })
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })

hl.animation({ leaf = "windows",          enabled = true, speed = 3, bezier = "overshot",     style = "slide" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 3, bezier = "cubic",        style = "popin 80%" })
hl.animation({ leaf = "border",           enabled = true, speed = 4, bezier = "default" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4, bezier = "easeOutQuint", style = "slide" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3, bezier = "easeOutQuint", style = "fade" })          -- Rofi, notifications and OSD popups fade in/out
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "cubic",        style = "slidevert" })     -- Scratchpad slides up from the bottom

hl.config({
    dwindle = {
        preserve_split = true,
    },
    master = {
        new_status = "master",
    },
    -- XWayland apps render at scale 1 and let Hyprland do nothing to them -
    -- on a scaled monitor (e.g. the laptop at 1.25) this avoids blurry text.
    xwayland = {
        force_zero_scaling = true,
    },
    misc = {
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        vrr = 0,                          -- Disabled: VA-panel FreeSync flicker in fullscreen. Re-enable with 2 (fullscreen-only) or 1 (always) if desired.
        focus_on_activate       = true,   -- Focus windows that request attention
        mouse_move_enables_dpms = true,   -- A mouse move wakes the screen after it has been turned off by idle
        key_press_enables_dpms  = true,   -- ...and so does a key press
    },
    group = {
        col = {
            border_active   = { colors = { "rgba(ff3333ff)", "rgba(00000000)" }, angle = 45 },
            border_inactive = "rgba(333333aa)",
        },
        groupbar = {
            font_size  = 10,
            gradients  = true,
            col = {
                active   = "rgba(ff3333ff)",
                inactive = "rgba(333333aa)",
            },
        },
    },
})

---------------
---- INPUT ----
---------------

hl.config({
    input = {
        kb_layout    = "us",          -- Keyboard layout
        follow_mouse = 1,             -- Focus follows mouse movement
        sensitivity  = 0,             -- Mouse sensitivity (-1.0 to 1.0)
        touchpad = {
            natural_scroll = false,   -- Change to 'true' for inverted scrolling
        },
    },
})

-- Touchpad/touch gestures (like Windows Precision Touchpad gestures).
-- 3-finger horizontal swipe switches workspaces. Harmless on desktops
-- without a touchpad or touchscreen.
hl.gesture({
    fingers     = 3,
    direction   = "horizontal",
    action      = "workspace",
})

--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- Layout Rules: 'Smart Gaps' (No gaps when only one window is open)
hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })

-- Window Rules: Define specific behaviors for certain applications.
hl.window_rule({ name = "float-network-manager", match = { title = "^(Network Manager)$" },                    float = true, center = true, size = { 700, 450 } })   -- Floating, centered Network menu
hl.window_rule({ name = "float-quickshell-settings", match = { title = "^(Quickshell Settings)$" },            float = true, center = true, size = { 1200, 760 } }) -- Keep Settings centered instead of tiling it
hl.window_rule({ name = "wlogout-fullscreen", match = { class = "^(wlogout)$" },                               float = true, fullscreen = true })                  -- wlogout covers the screen
hl.window_rule({ name = "float-pavucontrol", match = { class = "^(org.pulseaudio.pavucontrol|pavucontrol)$" }, float = true, center = true, size = { 800, 500 } })   -- Floating volume mixer
hl.window_rule({ name = "float-nm-editor", match = { class = "^(nm-connection-editor)$" },                     float = true, center = true })                      -- Floating connection editor
hl.window_rule({ name = "float-blueman", match = { class = "^(blueman-manager)$" },                            float = true, center = true })                      -- Floating Bluetooth manager
hl.window_rule({ name = "pip-pin", match = { title = "^(Picture-in-Picture)$" },                               float = true, pin = true, size = { 640, 360 } })     -- Keep PiP video floating and pinned across workspaces
hl.window_rule({ name = "idle-inhibit-fullscreen", match = { class = ".*" },                                   idle_inhibit = "fullscreen" })                      -- Never dim/lock/sleep while any app is fullscreen (movies, games)

---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- System Actions
hl.bind(mainMod .. " + Return",  hl.dsp.exec_cmd("alacritty"))                                                                    -- Open Terminal
hl.bind(mainMod .. " + Q",       hl.dsp.window.close())                                                                           -- Close active window
hl.bind(mainMod .. " + L",       hl.dsp.exec_cmd("hyprlock"))                                                                     -- Lock Screen
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("wlogout -b 6 -l ~/.config/wlogout/layout -C ~/.config/wlogout/style.css"))    -- Logout Menu
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("~/.config/hypr/scripts/wake.sh"))                                              -- Wake (restore monitors, lights, fans)
hl.bind(mainMod .. " + D",       hl.dsp.exec_cmd("quickshell ipc call shell toggleLauncher"))                                     -- App Launcher (Quickshell)
hl.bind(mainMod .. " + SHIFT + D", hl.dsp.exec_cmd("~/.config/rofi/scripts/throttled_launcher.sh"))                               -- Throttled App Launcher
hl.bind(mainMod .. " + C",       hl.dsp.exec_cmd("quickshell ipc call shell toggleControlCenter"))                                -- Control Center (Quickshell)
hl.bind(mainMod .. " + I",       hl.dsp.exec_cmd("quickshell ipc call shell toggleSettings"))                                     -- System Settings (Quickshell)
hl.bind(mainMod .. " + SHIFT + T", hl.dsp.exec_cmd("python3 ~/.config/quickshell/scripts/apply_theme.py --cycle"))               -- Cycle Theme Preset Live
hl.bind(mainMod .. " + Escape",  hl.dsp.exec_cmd("quickshell ipc call shell closeAll"))                                           -- Close all Quickshell overlays
hl.bind(mainMod .. " + Space",   hl.dsp.exec_cmd("rofi -show drun -theme ~/.config/rofi/config.rasi"))                            -- App Launcher (Alternative)
hl.bind(mainMod .. " + Tab",     hl.dsp.exec_cmd("quickshell ipc call shell toggleWindowOverview"))                               -- Workspace & Window Overview (Quickshell)

-- Window Management
hl.bind(mainMod .. " + F",         hl.dsp.window.fullscreen())                                                     -- Toggle Fullscreen
hl.bind(mainMod .. " + SHIFT + F", hl.dsp.window.fullscreen({ action = "toggle", mode = "fullscreen" }))           -- Toggle Global Fullscreen
hl.bind(mainMod .. " + T",         hl.dsp.window.float({ action = "toggle" }))                                     -- Toggle Floating Mode
hl.bind(mainMod .. " + P",         hl.dsp.window.pseudo({ action = "toggle" }))                                    -- Toggle Pseudotile (Dwindle)
hl.bind(mainMod .. " + E",         hl.dsp.layout("togglesplit"))                                                   -- Toggle Split Direction (Dwindle)

-- Tools & Scripts
hl.bind(mainMod .. " + W",           hl.dsp.exec_cmd("quickshell ipc call shell toggleWallpaperPicker"))                               -- Visual Wallpaper Carousel (Quickshell)
hl.bind(mainMod .. " + V",           hl.dsp.exec_cmd("cliphist list | rofi -dmenu -p 'Clipboard' | cliphist decode | wl-copy"))         -- Clipboard Manager
hl.bind(mainMod .. " + SHIFT + V",   hl.dsp.exec_cmd("cliphist list | rofi -dmenu -p 'Delete from clipboard' | cliphist delete"))      -- Remove an entry from clipboard history
hl.bind(mainMod .. " + S",           hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot_tool.sh screen"))                              -- Screenshot Fullscreen
hl.bind(mainMod .. " + SHIFT + S",   hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot_tool.sh area"))                                -- Screenshot Area
hl.bind(mainMod .. " + H",           hl.dsp.exec_cmd("~/.config/hypr/scripts/hints_popup.sh"))                                         -- Keybind Hints
hl.bind(mainMod .. " + SHIFT + K",   hl.dsp.exec_cmd("~/.config/rofi/scripts/keybinds.sh"))                                            -- Searchable Keybinds
hl.bind(mainMod .. " + SHIFT + C",   hl.dsp.exec_cmd("hyprpicker -a"))                                                               -- Color Picker (copies hex to clipboard)
hl.bind(mainMod .. " + SHIFT + I",   hl.dsp.exec_cmd("~/.config/hypr/scripts/idle_inhibitor.sh toggle"))                               -- Caffeine - Keep Screen Awake Toggle
hl.bind(mainMod .. " + ALT + R",     hl.dsp.exec_cmd("~/.config/hypr/scripts/screen_record.sh screen"))                                -- Screen Record Fullscreen (Toggle)
hl.bind(mainMod .. " + ALT + SHIFT + R", hl.dsp.exec_cmd("~/.config/hypr/scripts/screen_record.sh area"))                            -- Screen Record Area (Toggle)

-- Laptop & Comfort Features (all show a notice if unsupported on this machine)
hl.bind(mainMod .. " + N",           hl.dsp.exec_cmd("quickshell ipc call shell toggleNotificationCenter"))                          -- Notification Center (Quickshell)
hl.bind(mainMod .. " + SHIFT + P",   hl.dsp.exec_cmd("~/.config/hypr/scripts/power_profile.sh"))                                     -- Cycle Power Modes
hl.bind(mainMod .. " + SHIFT + B",   hl.dsp.exec_cmd("~/.config/hypr/scripts/battery_conservation.sh"))                              -- Battery Conservation Toggle
hl.bind(mainMod .. " + SHIFT + O",   hl.dsp.exec_cmd("pkill -x wvkbd-mobintl || wvkbd-mobintl -L 260"))                               -- On-Screen Keyboard Toggle

-- Multi-PC Interconnect (SSH + screen sharing between your machines)
hl.bind(mainMod .. " + R",           hl.dsp.exec_cmd("~/.config/rofi/scripts/remote_connect.sh"))                                    -- Remote PC Menu (SSH / View Screen)
hl.bind(mainMod .. " + SHIFT + R",   hl.dsp.exec_cmd("~/.config/hypr/scripts/remote_share.sh toggle"))                               -- Share My Screen on LAN (Toggle)
hl.bind(mainMod .. " + SHIFT + M",   hl.dsp.exec_cmd("~/.config/hypr/scripts/remote_share.sh stream"))                               -- Streaming Host Toggle (Sunshine)

-- Movement: Focus navigation using arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Movement: Swap the active window with its neighbor
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.move({ direction = "down" }))

-- Resize: Grow/shrink the active window (repeats while held)
hl.bind(mainMod .. " + CTRL + left",  hl.dsp.window.resize({ x = -40, y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.window.resize({ x = 40,  y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + up",    hl.dsp.window.resize({ x = 0, y = -40, relative = true }), { repeating = true })
hl.bind(mainMod .. " + CTRL + down",  hl.dsp.window.resize({ x = 0, y = 40,  relative = true }), { repeating = true })

-- Workspaces: Switch to specific workspace (1-10)
-- Workspaces: Move active window to a workspace (1-10)
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Workspaces: Cycle with the mouse wheel while holding SUPER
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Workspaces: keyboard cycling and back-and-forth
hl.bind(mainMod .. " + period", hl.dsp.focus({ workspace = "e+1" }))                       -- Next occupied workspace
hl.bind(mainMod .. " + comma",  hl.dsp.focus({ workspace = "e-1" }))                       -- Previous occupied workspace

hl.bind(mainMod .. " + X", hl.dsp.exec_cmd("quickshell ipc call shell toggleSessionMenu")) -- Session/Logout Menu (Quickshell)

-- Scratchpad: A hidden workspace for quick-access windows
hl.bind(mainMod .. " + grave",       hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + grave", hl.dsp.window.move({ workspace = "special:magic" }))

-- Media Controls (Volume & Brightness)
-- 'repeating' means the action repeats while the key is held down.
hl.bind("XF86AudioRaiseVolume",   hl.dsp.exec_cmd("~/.config/hypr/scripts/media_osd.sh volume_up"),   { repeating = true })
hl.bind("XF86AudioLowerVolume",   hl.dsp.exec_cmd("~/.config/hypr/scripts/media_osd.sh volume_down"), { repeating = true })
hl.bind("XF86AudioMute",          hl.dsp.exec_cmd("~/.config/hypr/scripts/media_osd.sh volume_mute"))
hl.bind("XF86MonBrightnessUp",    hl.dsp.exec_cmd("~/.config/hypr/scripts/media_osd.sh bright_up"),   { repeating = true })
hl.bind("XF86MonBrightnessDown",  hl.dsp.exec_cmd("~/.config/hypr/scripts/media_osd.sh bright_down"), { repeating = true })

-- Media Player Controls (Play/Pause/Skip via playerctl)
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"))
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"))

-- Screenshots via the dedicated Print key (mirrors SUPER+S / SUPER+SHIFT+S)
hl.bind("Print",       hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot_tool.sh screen"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot_tool.sh area"))

-- Mouse Bindings: Super + Left Click to move, Super + Right Click to resize
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Group Bindings
hl.bind(mainMod .. " + G", hl.dsp.group.toggle())
hl.bind(mainMod .. " + J", hl.dsp.group.next())
hl.bind(mainMod .. " + K", hl.dsp.group.prev())

-- 2-in-1 Hardware Switches
-- These binds only fire on hardware that HAS these switches (like the
-- Yoga 7). Desktops have neither, so they are completely inert there.
-- If tablet mode doesn't trigger, run 'hyprctl devices' and adjust the
-- switch name below to match your machine.
hl.bind("switch:on:Lenovo Yoga Tablet Mode Control switch",  hl.dsp.exec_cmd("~/.config/hypr/scripts/tablet_mode.sh on"),  { locked = true })
hl.bind("switch:off:Lenovo Yoga Tablet Mode Control switch", hl.dsp.exec_cmd("~/.config/hypr/scripts/tablet_mode.sh off"), { locked = true })
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("~/.config/hypr/scripts/clamshell.sh close"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("~/.config/hypr/scripts/clamshell.sh open"),  { locked = true })

-- Dynamic theme overrides & Quickshell glass blur rules (managed by apply_theme.py)
pcall(dofile, os.getenv("HOME") .. "/.config/hypr/theme.lua")
