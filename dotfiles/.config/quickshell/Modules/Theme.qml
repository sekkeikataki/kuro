pragma Singleton
import QtQuick

QtObject {
    // Wallust raw colors
    readonly property color color0: "#453E3D"
    readonly property color color1: "#54443F"
    readonly property color color2: "#67605C"
    readonly property color color3: "#95766B"
    readonly property color color4: "#7F8288"
    readonly property color color5: "#A28676"
    readonly property color color6: "#8C8E94"
    readonly property color color7: "#D5D6DA"
    readonly property color color8: "#959598"
    readonly property color color9: "#5D4741"
    readonly property color color10: "#766E67"
    readonly property color color11: "#A77766"
    readonly property color color12: "#7F848D"
    readonly property color color13: "#D8B29D"
    readonly property color color14: "#BBBDC5"
    readonly property color color15: "#D5D6DA"
    
    // OLED Dark theme override & Crimson accents
    readonly property color bg: "#0a0a0a"         // Deep pitch black
    readonly property color bgSecondary: "#121212" // Slightly lighter black for containers
    readonly property color bgTertiary: "#1a1a1a"  // Accent dark containers
    readonly property color border: "#222222"      // Subtle border line
    readonly property color borderActive: "#ff3333" // Bold crimson active border
    
    readonly property color fg: "#ffffff"          // Bright white text
    readonly property color fgMuted: "#888888"     // Muted text
    readonly property color fgDark: "#555555"      // Darker text
    
    readonly property color red: "#ff3333"         // Primary crimson red
    readonly property color redMuted: "#b32424"    // Muted crimson
    readonly property color redBg: "#2d0a0a"       // Very dark red for container highlights

    // Status colors (used across settings pages for success/warning indicators)
    readonly property color green: "#98c379"       // Success / active status
    readonly property color yellow: "#e5c07b"      // Warning / paused status
    
    // Dynamic fallback bindings
    readonly property color dynamicAccent: color1
    readonly property color dynamicBg: color0
}
