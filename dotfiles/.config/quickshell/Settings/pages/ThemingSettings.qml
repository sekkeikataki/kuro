import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Syncing properties
    property string gtkTheme: "..."
    property string iconTheme: "..."
    property string cursorTheme: "..."

    property var gtkThemes: []
    property var iconThemes: []
    property var cursorThemes: []

    property bool gtkExpanded: false
    property bool iconExpanded: false
    property bool cursorExpanded: false

    // Color properties
    property string activeAccent: Theme.red
    property string hexInputText: Theme.red

    // Wallust properties
    property string wallpaperPath: ""
    property bool isWallustRunning: false

    // Scheduler properties
    property bool isDarkMode: true
    property bool schedulerEnabled: false
    property string lightTime: "07:00"
    property string darkTime: "19:00"

    // Curated quick-palette grid colors
    property var quickPalette: [
        { name: "Crimson", hex: "#ff3355" },
        { name: "Cobalt", hex: "#3b82f6" },
        { name: "Emerald", hex: "#10b981" },
        { name: "Amber", hex: "#fbbf24" },
        { name: "Violet", hex: "#8b5cf6" },
        { name: "Magenta", hex: "#ec4899" }
    ]

    // Time checker timer (runs every 15s to check scheduled mode)
    Timer {
        id: schedulerTimer
        interval: 15000
        running: root.schedulerEnabled
        repeat: true
        onTriggered: {
            let now = new Date()
            let curMinutes = now.getHours() * 60 + now.getMinutes()
            
            let lightParts = root.lightTime.split(":")
            let lightMin = 7 * 60
            if (lightParts.length === 2) {
                let h = parseInt(lightParts[0])
                let m = parseInt(lightParts[1])
                if (!isNaN(h) && !isNaN(m)) lightMin = h * 60 + m
            }
            
            let darkParts = root.darkTime.split(":")
            let darkMin = 19 * 60
            if (darkParts.length === 2) {
                let h = parseInt(darkParts[0])
                let m = parseInt(darkParts[1])
                if (!isNaN(h) && !isNaN(m)) darkMin = h * 60 + m
            }
            
            let targetDark = false
            if (darkMin > lightMin) {
                targetDark = (curMinutes >= darkMin || curMinutes < lightMin)
            } else {
                targetDark = (curMinutes >= darkMin && curMinutes < lightMin)
            }
            
            if (targetDark !== root.isDarkMode) {
                root.applySystemColorScheme(targetDark)
            }
        }
    }

    // Startup configuration loader
    Process {
        id: themeConfigLoader
        command: ["sh", "-c", "cat ~/.config/quickshell/theme.json 2>/dev/null || echo '{\"accent\":\"#ff3333\"}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text)
                    if (data) {
                        if (data.accent) {
                            root.activeAccent = data.accent
                            root.hexInputText = data.accent
                            Theme.red = data.accent
                        }
                        if (data.scheduler) {
                            root.schedulerEnabled = !!data.scheduler.enabled
                            root.lightTime = data.scheduler.lightTime || "07:00"
                            root.darkTime = data.scheduler.darkTime || "19:00"
                        }
                    }
                } catch (e) {
                    console.log("Error loading theme config in ThemingSettings.qml:", e)
                }
            }
        }
    }

    // Get current dark mode status from system
    Process {
        id: colorSchemeGetter
        command: ["gsettings", "get", "org.gnome.desktop.interface", "color-scheme"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let res = text.trim().replace(/'/g, "")
                root.isDarkMode = (res === "prefer-dark")
            }
        }
    }

    // Load active wallpaper path
    Process {
        id: wallpaperPathLoader
        command: ["sh", "-c", "cat ~/.cache/wal/wal 2>/dev/null || cat ~/.cache/wallust/wallpaper 2>/dev/null || echo ''"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let path = text.trim()
                if (path !== "") {
                    root.wallpaperPath = path
                }
            }
        }
    }

    // Save configurations
    Process {
        id: themeConfigSaver
    }

    function applyAccent(hex) {
        let cleanHex = hex.trim()
        if (!cleanHex.startsWith("#")) {
            cleanHex = "#" + cleanHex
        }
        root.activeAccent = cleanHex
        root.hexInputText = cleanHex
        Theme.red = cleanHex
        saveThemeConfig()
    }

    function saveThemeConfig() {
        let config = {
            accent: root.activeAccent.toString().toUpperCase(),
            scheduler: {
                enabled: root.schedulerEnabled,
                lightTime: root.lightTime.trim(),
                darkTime: root.darkTime.trim()
            }
        }
        let json = JSON.stringify(config)
        themeConfigSaver.running = false
        themeConfigSaver.command = ["sh", "-c", "echo '" + json.replace(/'/g, "'\\''") + "' > ~/.config/quickshell/theme.json"]
        themeConfigSaver.running = true
    }

    function validateAndApplyHex(hex) {
        let cleanHex = hex.trim()
        if (!cleanHex.startsWith("#") && (cleanHex.length === 3 || cleanHex.length === 6)) {
            cleanHex = "#" + cleanHex
        }
        let regex = /^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})$/
        if (regex.test(cleanHex)) {
            if (cleanHex.length === 4) {
                let r = cleanHex[1]
                let g = cleanHex[2]
                let b = cleanHex[3]
                cleanHex = "#" + r + r + g + g + b + b
            }
            root.applyAccent(cleanHex)
            return true
        }
        return false
    }

    function isValidTime(timeStr) {
        let regex = /^([0-1]?[0-9]|2[0-3]):[0-5][0-9]$/
        return regex.test(timeStr.trim())
    }

    function applySystemColorScheme(isDark) {
        root.isDarkMode = isDark
        let val = isDark ? "prefer-dark" : "prefer-light"
        themeSetter.running = false
        themeSetter.command = ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", val]
        themeSetter.running = true
        saveThemeConfig()
    }

    // Wallust execution processes
    Process {
        id: wallustRunner
        stdout: StdioCollector {
            onStreamFinished: {
                root.isWallustRunning = false
                quickshellReloader.running = false
                quickshellReloader.running = true
            }
        }
    }

    Process {
        id: quickshellReloader
        command: ["sh", "-c", "quickshell -d shell reload_now"]
    }

    function runWallust() {
        if (root.wallpaperPath.trim() !== "") {
            root.isWallustRunning = true
            wallustRunner.command = ["wallust", "run", root.wallpaperPath.trim()]
            wallustRunner.running = true
        }
    }

    // Fast unified scanning query
    Process {
        id: themeGetter
        command: [
            "sh", "-c",
            "echo \"CURRENT_GTK:$(gsettings get org.gnome.desktop.interface gtk-theme | tr -d \"'\")\"; " +
            "echo \"CURRENT_ICON:$(gsettings get org.gnome.desktop.interface icon-theme | tr -d \"'\")\"; " +
            "echo \"CURRENT_CURSOR:$(gsettings get org.gnome.desktop.interface cursor-theme | tr -d \"'\")\"; " +
            "echo \"LIST_GTK:\"; " +
            "find /usr/share/themes ~/.themes -maxdepth 1 -mindepth 1 -type d -exec basename {} \\; 2>/dev/null | sort -u; " +
            "echo \"LIST_ICON:\"; " +
            "find /usr/share/icons ~/.icons -maxdepth 1 -mindepth 1 -type d 2>/dev/null | while read dir; do if [ ! -d \"$dir/cursors\" ]; then basename \"$dir\"; fi; done | sort -u; " +
            "echo \"LIST_CURSOR:\"; " +
            "find /usr/share/icons ~/.icons -maxdepth 2 -mindepth 2 -type d -name cursors 2>/dev/null | xargs -I {} dirname {} | xargs -I {} basename {} | sort -u"
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.split("\n")
                let currentSection = ""
                let gtks = []
                let icons = []
                let cursors = []

                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim()
                    if (line === "") continue
                    
                    if (line.startsWith("CURRENT_GTK:")) {
                        root.gtkTheme = line.substring("CURRENT_GTK:".length)
                    } else if (line.startsWith("CURRENT_ICON:")) {
                        root.iconTheme = line.substring("CURRENT_ICON:".length)
                    } else if (line.startsWith("CURRENT_CURSOR:")) {
                        root.cursorTheme = line.substring("CURRENT_CURSOR:".length)
                    } else if (line === "LIST_GTK:") {
                        currentSection = "gtk"
                    } else if (line === "LIST_ICON:") {
                        currentSection = "icon"
                    } else if (line === "LIST_CURSOR:") {
                        currentSection = "cursor"
                    } else {
                        if (currentSection === "gtk") {
                            gtks.push(line)
                        } else if (currentSection === "icon") {
                            icons.push(line)
                        } else if (currentSection === "cursor") {
                            cursors.push(line)
                        }
                    }
                }
                
                if (gtks.length === 0) gtks = ["Breeze-Dark", "Default"]
                if (icons.length === 0) icons = ["breeze", "default"]
                if (cursors.length === 0) cursors = ["default"]

                root.gtkThemes = gtks
                root.iconThemes = icons
                root.cursorThemes = cursors
            }
        }
    }

    Process {
        id: themeSetter
    }

    function applyTheme(key, val) {
        themeSetter.running = false
        themeSetter.command = ["gsettings", "set", "org.gnome.desktop.interface", key, val]
        themeSetter.running = true
    }

    Flickable {
        id: mainFlickable
        anchors.fill: parent
        contentHeight: mainLayout.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: mainLayout
            width: parent.width
            spacing: 24

            // Header Section
            Column {
                Layout.fillWidth: true
                spacing: 8
                Text { text: "Elite Theme Studio"; font.pixelSize: 18; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                Text { text: "Take total control of your accent colors, dynamic wallust generation, desktop sync, and mode scheduler."; font.pixelSize: 11; color: Theme.fgMuted; font.family: "Outfit" }
            }

            // ACCENT COLOR STUDIO
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text { text: "Accent Color Studio"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }

                Rectangle {
                    Layout.fillWidth: true
                    height: 180
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 20

                        // Preview and Custom HEX Input
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 12

                            RowLayout {
                                spacing: 12
                                Layout.fillWidth: true

                                Rectangle {
                                    width: 48
                                    height: 48
                                    radius: 24
                                    color: root.activeAccent
                                    border.color: Theme.border
                                    border.width: 2
                                    
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: "transparent"
                                        border.color: "white"
                                        border.width: 1
                                        opacity: 0.3
                                    }
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Text { text: "HEX ACCENT"; font.pixelSize: 10; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                                    Text { text: root.activeAccent; font.pixelSize: 16; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 42
                                radius: 8
                                color: Theme.bgSecondary
                                border.color: hexInput.activeFocus ? root.activeAccent : Theme.border
                                border.width: 1

                                TextInput {
                                    id: hexInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: root.hexInputText
                                    color: Theme.fg
                                    font.pixelSize: 14
                                    font.bold: true
                                    font.family: "Outfit"
                                    selectByMouse: true
                                    
                                    onTextChanged: {
                                        if (text !== root.hexInputText) {
                                            root.hexInputText = text
                                            root.validateAndApplyHex(text)
                                        }
                                    }
                                }
                            }
                        }

                        // Divider
                        Rectangle {
                            width: 1
                            Layout.fillHeight: true
                            color: Theme.border
                            opacity: 0.5
                        }

                        // Quick-palette grid
                        ColumnLayout {
                            width: 200
                            Layout.fillHeight: true
                            spacing: 8

                            Text { text: "QUICK ACCENTS"; font.pixelSize: 10; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }

                            GridLayout {
                                columns: 3
                                rowSpacing: 8
                                columnSpacing: 8
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Repeater {
                                    model: root.quickPalette
                                    delegate: Rectangle {
                                        width: 44
                                        height: 44
                                        radius: 22
                                        color: modelData.hex
                                        border.color: root.activeAccent.toLowerCase() === modelData.hex.toLowerCase() ? Theme.fg : "transparent"
                                        border.width: 2
                                        scale: mouse.containsMouse ? 1.05 : 1.0
                                        
                                        Behavior on scale { NumberAnimation { duration: 100 } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.name[0]
                                            font.pixelSize: 12
                                            font.bold: true
                                            color: "white"
                                            opacity: 0.7
                                        }

                                        MouseArea {
                                            id: mouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: {
                                                root.applyAccent(modelData.hex)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // DYNAMIC PALETTE ENGINE (WALLUST)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text { text: "Dynamic Palette Engine"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }

                Rectangle {
                    Layout.fillWidth: true
                    height: 120
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "Generate dynamic system palettes matching the active wallpaper using Wallust in the background."
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: "Outfit"
                        }

                        RowLayout {
                            spacing: 12
                            Layout.fillWidth: true

                            Rectangle {
                                Layout.fillWidth: true
                                height: 40
                                radius: 8
                                color: Theme.bgSecondary
                                border.color: wallpaperInput.activeFocus ? root.activeAccent : Theme.border
                                border.width: 1

                                TextInput {
                                    id: wallpaperInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    text: root.wallpaperPath
                                    color: Theme.fg
                                    font.pixelSize: 12
                                    font.family: "Outfit"
                                    selectByMouse: true
                                    onTextChanged: {
                                        if (text !== root.wallpaperPath) {
                                            root.wallpaperPath = text
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: 160
                                height: 40
                                radius: 8
                                color: root.isWallustRunning ? Theme.bgSecondary : root.activeAccent
                                border.color: root.activeAccent
                                border.width: 1
                                scale: wMouse.containsMouse ? 1.02 : 1.0
                                
                                Behavior on scale { NumberAnimation { duration: 100 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.isWallustRunning ? "GENERATING..." : "RUN WALLUST"
                                    color: root.isWallustRunning ? Theme.fgMuted : "white"
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.family: "Outfit"
                                }

                                MouseArea {
                                    id: wMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !root.isWallustRunning
                                    onClicked: {
                                        root.runWallust()
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // DARK / LIGHT MODE SCHEDULER
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text { text: "Theme Scheduling & Sync"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.schedulerEnabled ? 200 : 120
                    height: Layout.preferredHeight
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    clip: true
                    
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 200; easing.type: Easing.InOutQuad } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        // Toggles row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 20

                            // Manual mode toggle
                            ColumnLayout {
                                spacing: 4
                                Layout.fillWidth: true
                                Text { text: "MANUAL SCHEME"; font.pixelSize: 9; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                                RowLayout {
                                    spacing: 8
                                    // Toggle Switch
                                    Rectangle {
                                        width: 36
                                        height: 18
                                        radius: 9
                                        color: root.isDarkMode ? root.activeAccent : Theme.bgSecondary
                                        border.color: root.isDarkMode ? root.activeAccent : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.isDarkMode ? 20 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: root.isDarkMode ? "white" : Theme.fgDark
                                            Behavior on x { NumberAnimation { duration: 150 } }
                                        }

                                        TapHandler {
                                            onTapped: {
                                                root.applySystemColorScheme(!root.isDarkMode)
                                            }
                                        }
                                    }
                                    Text {
                                        text: root.isDarkMode ? "Dark Mode" : "Light Mode"
                                        font.pixelSize: 12
                                        color: Theme.fg
                                        font.family: "Outfit"
                                    }
                                }
                            }

                            // Scheduler enable toggle
                            ColumnLayout {
                                spacing: 4
                                Layout.fillWidth: true
                                Text { text: "AUTOMATIC SCHEDULER"; font.pixelSize: 9; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                                RowLayout {
                                    spacing: 8
                                    // Toggle Switch
                                    Rectangle {
                                        width: 36
                                        height: 18
                                        radius: 9
                                        color: root.schedulerEnabled ? root.activeAccent : Theme.bgSecondary
                                        border.color: root.schedulerEnabled ? root.activeAccent : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.schedulerEnabled ? 20 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: root.schedulerEnabled ? "white" : Theme.fgDark
                                            Behavior on x { NumberAnimation { duration: 150 } }
                                        }

                                        TapHandler {
                                            onTapped: {
                                                root.schedulerEnabled = !root.schedulerEnabled
                                                root.saveThemeConfig()
                                            }
                                        }
                                    }
                                    Text {
                                        text: root.schedulerEnabled ? "Enabled" : "Disabled"
                                        font.pixelSize: 12
                                        color: Theme.fg
                                        font.family: "Outfit"
                                    }
                                }
                            }
                        }

                        // Scheduler sub-panel (expanded if enabled)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: root.schedulerEnabled

                            Rectangle {
                                width: parent.width
                                height: 1
                                color: Theme.border
                                opacity: 0.5
                            }

                            RowLayout {
                                spacing: 16
                                Layout.fillWidth: true

                                // Light Mode Time
                                ColumnLayout {
                                    spacing: 4
                                    Layout.fillWidth: true
                                    Text { text: "Light Mode Start Time (HH:MM)"; font.pixelSize: 10; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 36
                                        radius: 6
                                        color: Theme.bgSecondary
                                        border.color: !root.isValidTime(root.lightTime) ? "#ff3333" : (lightInput.activeFocus ? root.activeAccent : Theme.border)
                                        border.width: 1

                                        TextInput {
                                            id: lightInput
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            verticalAlignment: TextInput.AlignVCenter
                                            text: root.lightTime
                                            color: Theme.fg
                                            font.pixelSize: 12
                                            font.bold: true
                                            font.family: "Outfit"

                                            onTextChanged: {
                                                if (text !== root.lightTime) {
                                                    root.lightTime = text
                                                    if (root.isValidTime(text)) {
                                                        root.saveThemeConfig()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Dark Mode Time
                                ColumnLayout {
                                    spacing: 4
                                    Layout.fillWidth: true
                                    Text { text: "Dark Mode Start Time (HH:MM)"; font.pixelSize: 10; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 36
                                        radius: 6
                                        color: Theme.bgSecondary
                                        border.color: !root.isValidTime(root.darkTime) ? "#ff3333" : (darkInput.activeFocus ? root.activeAccent : Theme.border)
                                        border.width: 1

                                        TextInput {
                                            id: darkInput
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            anchors.verticalCenter: parent.verticalCenter
                                            verticalAlignment: TextInput.AlignVCenter
                                            text: root.darkTime
                                            color: Theme.fg
                                            font.pixelSize: 12
                                            font.bold: true
                                            font.family: "Outfit"

                                            onTextChanged: {
                                                if (text !== root.darkTime) {
                                                    root.darkTime = text
                                                    if (root.isValidTime(text)) {
                                                        root.saveThemeConfig()
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ACCORDION SECTION - GTK THEME
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text { text: "GTK Theme Sync"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                
                // Header (Click to Toggle)
                Rectangle {
                    Layout.fillWidth: true
                    height: 46
                    radius: 8
                    color: root.gtkExpanded ? Theme.redBg : Theme.bgTertiary
                    border.color: root.gtkExpanded ? root.activeAccent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        Text { text: "󰃟"; font.pixelSize: 18; color: root.gtkExpanded ? root.activeAccent : Theme.fgMuted }
                        Text {
                            text: root.gtkTheme
                            color: Theme.fg
                            font.pixelSize: 13
                            font.bold: true
                            font.family: "Outfit"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.gtkExpanded ? "󰅃" : "󰅀"
                            font.pixelSize: 16
                            color: Theme.fgMuted
                            font.family: "Outfit"
                        }
                    }

                    TapHandler {
                        onTapped: {
                            root.gtkExpanded = !root.gtkExpanded
                            root.iconExpanded = false
                            root.cursorExpanded = false
                        }
                    }
                }

                // Expanded Selector List
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.gtkExpanded ? Math.min(180, root.gtkThemes.length * 36) : 0
                    height: Layout.preferredHeight
                    visible: Layout.preferredHeight > 0
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    radius: 8
                    clip: true
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Flickable {
                        anchors.fill: parent
                        contentHeight: gtkColumn.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: gtkColumn
                            width: parent.width

                            Repeater {
                                model: root.gtkThemes
                                delegate: Rectangle {
                                    width: gtkColumn.width
                                    height: 36
                                    color: root.gtkTheme === modelData ? Theme.redBg : "transparent"

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData
                                        color: root.gtkTheme === modelData ? root.activeAccent : Theme.fg
                                        font.pixelSize: 13
                                        font.family: "Outfit"
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8; height: 8; radius: 4
                                        color: root.activeAccent
                                        visible: root.gtkTheme === modelData
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.gtkTheme = modelData
                                            root.applyTheme("gtk-theme", modelData)
                                            root.gtkExpanded = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ACCORDION SECTION - ICON THEME
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text { text: "Icon Theme Sync"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                
                // Header (Click to Toggle)
                Rectangle {
                    Layout.fillWidth: true
                    height: 46
                    radius: 8
                    color: root.iconExpanded ? Theme.redBg : Theme.bgTertiary
                    border.color: root.iconExpanded ? root.activeAccent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        Text { text: "󰀻"; font.pixelSize: 18; color: root.iconExpanded ? root.activeAccent : Theme.fgMuted }
                        Text {
                            text: root.iconTheme
                            color: Theme.fg
                            font.pixelSize: 13
                            font.bold: true
                            font.family: "Outfit"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.iconExpanded ? "󰅃" : "󰅀"
                            font.pixelSize: 16
                            color: Theme.fgMuted
                            font.family: "Outfit"
                        }
                    }

                    TapHandler {
                        onTapped: {
                            root.iconExpanded = !root.iconExpanded
                            root.gtkExpanded = false
                            root.cursorExpanded = false
                        }
                    }
                }

                // Expanded Selector List
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.iconExpanded ? Math.min(180, root.iconThemes.length * 36) : 0
                    height: Layout.preferredHeight
                    visible: Layout.preferredHeight > 0
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    radius: 8
                    clip: true
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Flickable {
                        anchors.fill: parent
                        contentHeight: iconColumn.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: iconColumn
                            width: parent.width

                            Repeater {
                                model: root.iconThemes
                                delegate: Rectangle {
                                    width: iconColumn.width
                                    height: 36
                                    color: root.iconTheme === modelData ? Theme.redBg : "transparent"

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData
                                        color: root.iconTheme === modelData ? root.activeAccent : Theme.fg
                                        font.pixelSize: 13
                                        font.family: "Outfit"
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8; height: 8; radius: 4
                                        color: root.activeAccent
                                        visible: root.iconTheme === modelData
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.iconTheme = modelData
                                            root.applyTheme("icon-theme", modelData)
                                            root.iconExpanded = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ACCORDION SECTION - CURSOR THEME
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text { text: "Cursor Theme Sync"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: "Outfit" }
                
                // Header (Click to Toggle)
                Rectangle {
                    Layout.fillWidth: true
                    height: 46
                    radius: 8
                    color: root.cursorExpanded ? Theme.redBg : Theme.bgTertiary
                    border.color: root.cursorExpanded ? root.activeAccent : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        Text { text: "󰇀"; font.pixelSize: 18; color: root.cursorExpanded ? root.activeAccent : Theme.fgMuted }
                        Text {
                            text: root.cursorTheme
                            color: Theme.fg
                            font.pixelSize: 13
                            font.bold: true
                            font.family: "Outfit"
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.cursorExpanded ? "󰅃" : "󰅀"
                            font.pixelSize: 16
                            color: Theme.fgMuted
                            font.family: "Outfit"
                        }
                    }

                    TapHandler {
                        onTapped: {
                            root.cursorExpanded = !root.cursorExpanded
                            root.gtkExpanded = false
                            root.iconExpanded = false
                        }
                    }
                }

                // Expanded Selector List
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.cursorExpanded ? Math.min(180, root.cursorThemes.length * 36) : 0
                    height: Layout.preferredHeight
                    visible: Layout.preferredHeight > 0
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    radius: 8
                    clip: true
                    Behavior on Layout.preferredHeight { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                    Flickable {
                        anchors.fill: parent
                        contentHeight: cursorColumn.height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: cursorColumn
                            width: parent.width

                            Repeater {
                                model: root.cursorThemes
                                delegate: Rectangle {
                                    width: cursorColumn.width
                                    height: 36
                                    color: root.cursorTheme === modelData ? Theme.redBg : "transparent"

                                    Text {
                                        anchors.left: parent.left
                                        anchors.leftMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData
                                        color: root.cursorTheme === modelData ? root.activeAccent : Theme.fg
                                        font.pixelSize: 13
                                        font.family: "Outfit"
                                    }

                                    Rectangle {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 16
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8; height: 8; radius: 4
                                        color: root.activeAccent
                                        visible: root.cursorTheme === modelData
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.cursorTheme = modelData
                                            root.applyTheme("cursor-theme", modelData)
                                            root.cursorExpanded = false
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item { height: 10 }
            
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Select any accent or theme configuration to apply it instantly."
                font.pixelSize: 10
                color: Theme.fgDark
                font.family: "Outfit"
            }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: mainFlickable
        topMargin: 80
    }
}
