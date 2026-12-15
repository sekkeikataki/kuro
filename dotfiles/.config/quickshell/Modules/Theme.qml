pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    // Active preset & raw config
    property string preset: "elite-crimson"
    property var config: ({})

    // Wallust / 16-color palette
    property color color0: "#1a1a1f"
    property color color1: "#ff3333"
    property color color2: "#98c379"
    property color color3: "#e5c07b"
    property color color4: "#61afef"
    property color color5: "#c678dd"
    property color color6: "#56b6c2"
    property color color7: "#d5d6da"
    property color color8: "#55555e"
    property color color9: "#ff5555"
    property color color10: "#a8d389"
    property color color11: "#f0cc8b"
    property color color12: "#75beff"
    property color color13: "#d88ae8"
    property color color14: "#66c6d2"
    property color color15: "#ffffff"

    // Core UI Palette (mutable, live-synced from theme.json)
    property color bg: "#0a0a0c"
    property color bgSecondary: "#121216"
    property color bgTertiary: "#1a1a20"
    property color border: "#24242c"
    property color borderActive: red

    property color fg: "#f4f4f6"
    property color fgMuted: "#8e8e98"
    property color fgDark: "#52525c"

    property color red: "#ff3333"
    property color redMuted: Qt.darker(red, 1.4)
    property color redBg: Qt.rgba(red.r, red.g, red.b, 0.16)

    property color green: "#98c379"
    property color yellow: "#e5c07b"

    property color dynamicAccent: red
    property color dynamicBg: bg

    // Glassmorphism & Surface Tokens
    property real surfaceOpacity: 0.78
    property int radius: 12
    property int radiusSmall: 8
    property int borderWidth: 1
    property bool accentLine: true

    readonly property color surfaceBg: Qt.rgba(bg.r, bg.g, bg.b, surfaceOpacity)
    readonly property color surfaceSecondary: Qt.rgba(bgSecondary.r, bgSecondary.g, bgSecondary.b, Math.min(0.96, surfaceOpacity + 0.08))
    readonly property color surfaceTertiary: Qt.rgba(bgTertiary.r, bgTertiary.g, bgTertiary.b, Math.min(0.98, surfaceOpacity + 0.12))
    readonly property color glassBorder: Qt.rgba(fg.r, fg.g, fg.b, 0.10)
    readonly property color accentGlow: Qt.rgba(red.r, red.g, red.b, 0.35)

    // Typography Tokens (real installed fonts!)
    property string fontFamily: "Inter"
    property string monoFont: "JetBrainsMono Nerd Font"

    // Bar Customization Tokens
    property string barStyle: "floating"      // "floating" | "docked"
    property string barPosition: "top"        // "top" | "bottom"
    property int barHeight: 42
    property int barMargin: 8
    property bool barShowTitle: true
    property bool barShowMedia: true
    property bool barShowVisualizer: true
    property bool barShowStats: true
    property bool barShowTray: true
    property bool barShowClock: true
    property bool barShowSeconds: false
    property var barMonitorScales: ({ "HDMI-A-1": 0.88 })

    // Dock Tokens
    property bool dockEnabled: true
    property bool dockAutoHide: true

    // Hyprland Mirror Tokens (for live UI controls)
    property int hyprGapsIn: 5
    property int hyprGapsOut: 10
    property int hyprRounding: 12
    property int hyprBorderSize: 2
    property bool hyprBlurEnabled: true
    property int hyprBlurSize: 8
    property int hyprBlurPasses: 3
    property bool hyprDimInactive: true
    property real hyprDimStrength: 0.15

    // Scheduler mirror
    property var scheduler: ({ enabled: false, lightTime: "07:00", darkTime: "19:00" })

    function alpha(col, a) {
        var c = Qt.color(col)
        return Qt.rgba(c.r, c.g, c.b, a)
    }

    function monitorScale(screenName) {
        if (barMonitorScales && barMonitorScales[screenName] !== undefined) {
            return Number(barMonitorScales[screenName]) || 1.0
        }
        return 1.0
    }

    function applyJson(rawText) {
        if (!rawText || rawText.trim() === "") return
        try {
            var d = JSON.parse(rawText)
            root.config = d
            if (d.preset) root.preset = d.preset
            if (d.accent) root.red = d.accent
            if (d.bg) root.bg = d.bg
            if (d.bgSecondary) root.bgSecondary = d.bgSecondary
            if (d.bgTertiary) root.bgTertiary = d.bgTertiary
            if (d.border) root.border = d.border
            if (d.fg) root.fg = d.fg
            if (d.fgMuted) root.fgMuted = d.fgMuted
            if (d.fgDark) root.fgDark = d.fgDark
            if (d.green) root.green = d.green
            if (d.yellow) root.yellow = d.yellow

            if (d.surfaceOpacity !== undefined) root.surfaceOpacity = Number(d.surfaceOpacity)
            if (d.radius !== undefined) root.radius = Number(d.radius)
            if (d.radiusSmall !== undefined) root.radiusSmall = Number(d.radiusSmall)
            if (d.borderWidth !== undefined) root.borderWidth = Number(d.borderWidth)
            if (d.accentLine !== undefined) root.accentLine = !!d.accentLine

            if (d.fontFamily) root.fontFamily = d.fontFamily
            if (d.monoFont) root.monoFont = d.monoFont

            if (d.bar) {
                if (d.bar.style) root.barStyle = d.bar.style
                if (d.bar.position) root.barPosition = d.bar.position
                if (d.bar.height !== undefined) root.barHeight = Number(d.bar.height)
                if (d.bar.margin !== undefined) root.barMargin = Number(d.bar.margin)
                if (d.bar.showTitle !== undefined) root.barShowTitle = !!d.bar.showTitle
                if (d.bar.showMedia !== undefined) root.barShowMedia = !!d.bar.showMedia
                if (d.bar.showVisualizer !== undefined) root.barShowVisualizer = !!d.bar.showVisualizer
                if (d.bar.showStats !== undefined) root.barShowStats = !!d.bar.showStats
                if (d.bar.showTray !== undefined) root.barShowTray = !!d.bar.showTray
                if (d.bar.showClock !== undefined) root.barShowClock = !!d.bar.showClock
                if (d.bar.showSeconds !== undefined) root.barShowSeconds = !!d.bar.showSeconds
                if (d.bar.monitorScales) root.barMonitorScales = d.bar.monitorScales
            }

            if (d.dock) {
                if (d.dock.enabled !== undefined) root.dockEnabled = !!d.dock.enabled
                if (d.dock.autoHide !== undefined) root.dockAutoHide = !!d.dock.autoHide
            }

            if (d.hyprland) {
                if (d.hyprland.gapsIn !== undefined) root.hyprGapsIn = Number(d.hyprland.gapsIn)
                if (d.hyprland.gapsOut !== undefined) root.hyprGapsOut = Number(d.hyprland.gapsOut)
                if (d.hyprland.rounding !== undefined) root.hyprRounding = Number(d.hyprland.rounding)
                if (d.hyprland.borderSize !== undefined) root.hyprBorderSize = Number(d.hyprland.borderSize)
                if (d.hyprland.blurEnabled !== undefined) root.hyprBlurEnabled = !!d.hyprland.blurEnabled
                if (d.hyprland.blurSize !== undefined) root.hyprBlurSize = Number(d.hyprland.blurSize)
                if (d.hyprland.blurPasses !== undefined) root.hyprBlurPasses = Number(d.hyprland.blurPasses)
                if (d.hyprland.dimInactive !== undefined) root.hyprDimInactive = !!d.hyprland.dimInactive
                if (d.hyprland.dimStrength !== undefined) root.hyprDimStrength = Number(d.hyprland.dimStrength)
            }

            if (d.scheduler) root.scheduler = d.scheduler

            if (d.wallustColors && d.wallustColors.length >= 16) {
                root.color0 = d.wallustColors[0]
                root.color1 = d.wallustColors[1]
                root.color2 = d.wallustColors[2]
                root.color3 = d.wallustColors[3]
                root.color4 = d.wallustColors[4]
                root.color5 = d.wallustColors[5]
                root.color6 = d.wallustColors[6]
                root.color7 = d.wallustColors[7]
                root.color8 = d.wallustColors[8]
                root.color9 = d.wallustColors[9]
                root.color10 = d.wallustColors[10]
                root.color11 = d.wallustColors[11]
                root.color12 = d.wallustColors[12]
                root.color13 = d.wallustColors[13]
                root.color14 = d.wallustColors[14]
                root.color15 = d.wallustColors[15]
            }
        } catch (e) {
            console.warn("Theme.qml: failed to parse theme.json:", e)
        }
    }

    property FileView themeFile: FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/theme.json"
        watchChanges: true
        onLoaded: root.applyJson(text())
        onFileChanged: reload()
    }
}
