import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string statusMsg: ""
    property string hexInput: Theme.red.toString().toUpperCase()

    readonly property var presets: [
        { id: "elite-crimson",    name: "Elite Crimson",    accent: "#ff3333", bg: "#0a0a0c" },
        { id: "cyber-violet",     name: "Cyber Violet",     accent: "#a855f7", bg: "#0b0912" },
        { id: "catppuccin-mocha", name: "Catppuccin Mocha", accent: "#cba6f7", bg: "#11111b" },
        { id: "nord-frost",       name: "Nord Frost",       accent: "#88c0d0", bg: "#191e26" },
        { id: "emerald-matrix",   name: "Emerald Matrix",   accent: "#10b981", bg: "#070d0a" },
        { id: "amber-forge",      name: "Amber Forge",      accent: "#f59e0b", bg: "#0d0a08" },
        { id: "oled-mono",        name: "OLED Mono",        accent: "#e5e5e5", bg: "#050505" }
    ]

    readonly property var accentSwatches: [
        "#ff3333", "#ff5577", "#f97316", "#f59e0b", "#10b981",
        "#06b6d4", "#3b82f6", "#8b5cf6", "#a855f7", "#ec4899", "#e5e5e5"
    ]

    readonly property var fontChoices: [
        "Inter", "Inter Display", "Noto Sans", "JetBrainsMono Nerd Font"
    ]

    Process {
        id: themeRunner
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0) root.statusMsg = "Applied live across Quickshell, Hyprland, Alacritty, GTK, Qt & Hyprlock"
            }
        }
    }

    function runTheme(args) {
        themeRunner.running = false
        themeRunner.command = ["python3", "/home/sekkei/.config/quickshell/scripts/apply_theme.py"].concat(args)
        themeRunner.running = true
    }

    function setKey(k, v) {
        runTheme(["--set", k + "=" + v])
    }

    // Compact toggle chip component
    component ToggleChip: Rectangle {
        property string label: ""
        property bool checked: false
        signal toggled()

        height: 32
        implicitWidth: chipTxt.implicitWidth + 24
        radius: Theme.radiusSmall
        color: checked ? Theme.redBg : Theme.bgTertiary
        border.color: checked ? Theme.red : Theme.border
        border.width: 1

        Text {
            id: chipTxt
            anchors.centerIn: parent
            text: (parent.checked ? "● " : "○ ") + parent.label
            font.pixelSize: 11
            font.bold: parent.checked
            font.family: Theme.fontFamily
            color: parent.checked ? Theme.red : Theme.fgMuted
        }
        TapHandler { onTapped: parent.toggled() }
    }

    // Compact stepper row component
    component StepControl: Rectangle {
        property string label: ""
        property string valueText: ""
        signal dec()
        signal inc()

        Layout.fillWidth: true
        height: 40
        radius: Theme.radiusSmall
        color: Theme.bgTertiary
        border.color: Theme.border
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            spacing: 8

            Text {
                text: label
                font.pixelSize: 12
                font.family: Theme.fontFamily
                color: Theme.fg
                Layout.fillWidth: true
            }
            Text {
                text: valueText
                font.pixelSize: 11
                font.bold: true
                font.family: Theme.monoFont
                color: Theme.red
            }
            Rectangle {
                width: 26; height: 26; radius: 6
                color: Theme.bgSecondary; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "−"; color: Theme.fg; font.pixelSize: 14; font.bold: true }
                TapHandler { onTapped: dec() }
            }
            Rectangle {
                width: 26; height: 26; radius: 6
                color: Theme.bgSecondary; border.color: Theme.border
                Text { anchors.centerIn: parent; text: "+"; color: Theme.fg; font.pixelSize: 14; font.bold: true }
                TapHandler { onTapped: inc() }
            }
        }
    }

    Flickable {
        id: pageFlickable
        anchors.fill: parent
        contentHeight: col.implicitHeight + 60
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 18

            // Status Banner
            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: Theme.radiusSmall
                color: "#0f2318"
                border.color: Theme.green
                visible: root.statusMsg.length > 0
                Text {
                    anchors.centerIn: parent
                    text: "󰄬  " + root.statusMsg
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                    color: Theme.green
                }
            }

            // ── SECTION 1: PRESETS & WALLUST ──────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "THEME PRESETS & DYNAMIC WALLPAPER"
                    font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted
                    Layout.fillWidth: true
                }
                Rectangle {
                    height: 30
                    implicitWidth: wallustBtnTxt.implicitWidth + 22
                    radius: Theme.radiusSmall
                    color: Theme.redBg
                    border.color: Theme.red
                    Text {
                        id: wallustBtnTxt
                        anchors.centerIn: parent
                        text: "󰏘  Sync from Wallpaper (Wallust)"
                        font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.red
                    }
                    TapHandler { onTapped: root.runTheme(["--from-wallust"]) }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 4
                columnSpacing: 10
                rowSpacing: 10

                Repeater {
                    model: root.presets
                    delegate: Rectangle {
                        readonly property bool active: Theme.preset === modelData.id
                        Layout.fillWidth: true
                        height: 56
                        radius: Theme.radiusSmall
                        color: active ? Theme.redBg : Theme.bgTertiary
                        border.color: active ? modelData.accent : Theme.border
                        border.width: active ? 2 : 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            Rectangle {
                                width: 22; height: 22; radius: 11
                                color: modelData.accent
                                border.color: "#ffffff44"
                            }
                            Text {
                                text: modelData.name
                                font.pixelSize: 11
                                font.bold: active
                                font.family: Theme.fontFamily
                                color: active ? Theme.fg : Theme.fgMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        TapHandler { onTapped: root.runTheme(["--preset", modelData.id]) }
                    }
                }
            }

            // ── SECTION 2: CUSTOM ACCENT ──────────────────────────────────
            Text {
                text: "CUSTOM ACCENT COLOR"
                font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: root.accentSwatches
                    delegate: Rectangle {
                        width: 28; height: 28; radius: 14
                        color: modelData
                        border.color: Theme.red.toString().toLowerCase() === modelData.toLowerCase() ? "#ffffff" : "transparent"
                        border.width: 2
                        TapHandler {
                            onTapped: {
                                root.hexInput = modelData.toUpperCase()
                                root.setKey("accent", modelData)
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 110; height: 32; radius: 6
                    color: Theme.bgSecondary; border.color: Theme.border
                    TextInput {
                        id: hexField
                        anchors.fill: parent; anchors.margins: 6
                        verticalAlignment: TextInput.AlignVCenter
                        text: root.hexInput
                        color: Theme.fg
                        font.pixelSize: 12; font.family: Theme.monoFont
                        onAccepted: {
                            if (/^#[0-9a-fA-F]{6}$/.test(text.trim())) root.setKey("accent", text.trim())
                        }
                    }
                }
            }

            // ── SECTION 3: GLASSMORPHISM & BAR STUDIO ─────────────────────
            Text {
                text: "SHELL GLASS & BAR STUDIO"
                font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ToggleChip {
                    label: "Floating Bar"
                    checked: Theme.barStyle === "floating"
                    onToggled: root.setKey("bar.style", Theme.barStyle === "floating" ? "docked" : "floating")
                }
                ToggleChip {
                    label: Theme.barPosition === "top" ? "Position: Top" : "Position: Bottom"
                    checked: Theme.barPosition === "bottom"
                    onToggled: root.setKey("bar.position", Theme.barPosition === "top" ? "bottom" : "top")
                }
                ToggleChip {
                    label: "Accent Glow Line"
                    checked: Theme.accentLine
                    onToggled: root.setKey("accentLine", (!Theme.accentLine).toString())
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 10
                rowSpacing: 8

                StepControl {
                    label: "Glass Opacity"
                    valueText: Math.round(Theme.surfaceOpacity * 100) + "%"
                    onDec: root.setKey("surfaceOpacity", Math.max(0.35, Theme.surfaceOpacity - 0.05).toFixed(2))
                    onInc: root.setKey("surfaceOpacity", Math.min(1.0, Theme.surfaceOpacity + 0.05).toFixed(2))
                }
                StepControl {
                    label: "Shell Corner Radius"
                    valueText: Theme.radius + "px"
                    onDec: root.setKey("radius", Math.max(0, Theme.radius - 2))
                    onInc: root.setKey("radius", Math.min(24, Theme.radius + 2))
                }
                StepControl {
                    label: "Bar Height"
                    valueText: Theme.barHeight + "px"
                    onDec: root.setKey("bar.height", Math.max(32, Theme.barHeight - 2))
                    onInc: root.setKey("bar.height", Math.min(56, Theme.barHeight + 2))
                }
                StepControl {
                    label: "Floating Outer Margin"
                    valueText: Theme.barMargin + "px"
                    onDec: root.setKey("bar.margin", Math.max(0, Theme.barMargin - 1))
                    onInc: root.setKey("bar.margin", Math.min(20, Theme.barMargin + 1))
                }
            }

            Text {
                text: "BAR MODULES"
                font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted
            }

            Flow {
                Layout.fillWidth: true
                spacing: 8

                ToggleChip { label: "Window Title";    checked: Theme.barShowTitle;      onToggled: root.setKey("bar.showTitle", (!Theme.barShowTitle).toString()) }
                ToggleChip { label: "Live Media Pill"; checked: Theme.barShowMedia;      onToggled: root.setKey("bar.showMedia", (!Theme.barShowMedia).toString()) }
                ToggleChip { label: "CAVA Visualizer"; checked: Theme.barShowVisualizer; onToggled: root.setKey("bar.showVisualizer", (!Theme.barShowVisualizer).toString()) }
                ToggleChip { label: "CPU/RAM/Temp";    checked: Theme.barShowStats;      onToggled: root.setKey("bar.showStats", (!Theme.barShowStats).toString()) }
                ToggleChip { label: "System Tray";     checked: Theme.barShowTray;       onToggled: root.setKey("bar.showTray", (!Theme.barShowTray).toString()) }
                ToggleChip { label: "Clock";           checked: Theme.barShowClock;      onToggled: root.setKey("bar.showClock", (!Theme.barShowClock).toString()) }
                ToggleChip { label: "Clock Seconds";   checked: Theme.barShowSeconds;    onToggled: root.setKey("bar.showSeconds", (!Theme.barShowSeconds).toString()) }
                ToggleChip { label: "Glass Dock";      checked: Theme.dockEnabled;       onToggled: root.setKey("dock.enabled", (!Theme.dockEnabled).toString()) }
                ToggleChip { label: "Dock Auto-Hide";  checked: Theme.dockAutoHide;      onToggled: root.setKey("dock.autoHide", (!Theme.dockAutoHide).toString()) }
            }

            // ── SECTION 4: HYPRLAND COMPOSITOR ────────────────────────────
            Text {
                text: "HYPRLAND COMPOSITOR (LIVE RELOAD)"
                font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 10
                rowSpacing: 8

                StepControl {
                    label: "Inner Gaps"
                    valueText: Theme.hyprGapsIn + "px"
                    onDec: root.setKey("hyprland.gapsIn", Math.max(0, Theme.hyprGapsIn - 1))
                    onInc: root.setKey("hyprland.gapsIn", Math.min(24, Theme.hyprGapsIn + 1))
                }
                StepControl {
                    label: "Outer Gaps"
                    valueText: Theme.hyprGapsOut + "px"
                    onDec: root.setKey("hyprland.gapsOut", Math.max(0, Theme.hyprGapsOut - 2))
                    onInc: root.setKey("hyprland.gapsOut", Math.min(36, Theme.hyprGapsOut + 2))
                }
                StepControl {
                    label: "Window Rounding"
                    valueText: Theme.hyprRounding + "px"
                    onDec: root.setKey("hyprland.rounding", Math.max(0, Theme.hyprRounding - 2))
                    onInc: root.setKey("hyprland.rounding", Math.min(24, Theme.hyprRounding + 2))
                }
                StepControl {
                    label: "Blur Passes"
                    valueText: Theme.hyprBlurPasses.toString()
                    onDec: root.setKey("hyprland.blurPasses", Math.max(1, Theme.hyprBlurPasses - 1))
                    onInc: root.setKey("hyprland.blurPasses", Math.min(5, Theme.hyprBlurPasses + 1))
                }
            }

            // ── SECTION 5: TYPOGRAPHY ─────────────────────────────────────
            Text {
                text: "UI FONT FAMILY"
                font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted
            }

            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: root.fontChoices
                    delegate: ToggleChip {
                        label: modelData
                        checked: Theme.fontFamily === modelData
                        onToggled: root.setKey("fontFamily", modelData)
                    }
                }
            }

            Item { height: 24 }
        }
    }

    Scrollbar {
        target: pageFlickable
        topMargin: 12
    }
}
