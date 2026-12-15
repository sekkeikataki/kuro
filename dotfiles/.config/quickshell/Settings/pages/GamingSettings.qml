import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property bool gameModeActive: false
    property bool mangoHudActive: false

    // MangoHud config states
    property int mangoFpsLimit: 0
    property int mangoFontSize: 24
    property bool mangoHorizontal: false
    property bool mangoCpuTemp: false
    property bool mangoGpuTemp: false
    property bool mangoCpuStats: false
    property bool mangoGpuStats: false
    property bool mangoFps: true
    property bool mangoRam: false
    property bool mangoVram: false
    property bool mangoCompact: false
    property string mangoTextColor: "ffffff"

    // Load safety gate
    property bool isLoaded: false

    // CPU scaling governors
    property var availableGovernors: []
    property string currentGovernor: ""

    // Models
    ListModel { id: protonModel }

    // Primary action runner
    Process {
        id: gamingAction
        stdout: StdioCollector {
            onStreamFinished: {
                root.checkStatus()
                cpuGovernorQuery.running = false
                cpuGovernorQuery.running = true
            }
        }
    }

    function runAction(cmd) {
        gamingAction.running = false
        gamingAction.command = cmd
        gamingAction.running = true
    }

    function checkStatus() {
        gameModeCheck.running = false; gameModeCheck.running = true
        mangoCheck.running = false; mangoCheck.running = true
    }

    // Dynamic poll daemon status
    Timer {
        id: statusPollTimer
        interval: 2000
        running: true
        repeat: true
        onTriggered: root.checkStatus()
    }

    // Check gamemode daemon
    Process {
        id: gameModeCheck
        command: ["gamemoded", "-s"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.gameModeActive = text.includes("is active")
            }
        }
    }

    // Check if MangoHud is enabled globally in environment.d
    Process {
        id: mangoCheck
        command: ["sh", "-c", "grep -q 'MANGOHUD=1' ~/.config/environment.d/mangohud.conf 2>/dev/null && echo 'yes' || echo 'no'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.mangoHudActive = text.includes("yes")
            }
        }
    }

    // Load MangoHud configurations from disk on startup
    Process {
        id: mangoConfigLoader
        command: ["python3", "-c", `
import os, json
path = os.path.expanduser('~/.config/mangohud/MangoHud.conf')
config = {
    'fps_limit': '0',
    'font_size': '24',
    'horizontal': '0',
    'cpu_temp': '0',
    'gpu_temp': '0',
    'cpu_stats': '0',
    'gpu_stats': '0',
    'fps': '1',
    'ram': '0',
    'vram': '0',
    'hud_compact': '0',
    'text_color': 'ffffff'
}
if os.path.exists(path):
    with open(path, 'r') as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#'): continue
            if '=' in line:
                parts = line.split('=', 1)
                k, v = parts[0].strip(), parts[1].strip()
                config[k] = v
            else:
                config[line.strip()] = '1'
print(json.dumps(config))
`]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let cfg = JSON.parse(text.trim())
                    root.mangoFpsLimit = parseInt(cfg.fps_limit) || 0
                    root.mangoFontSize = parseInt(cfg.font_size) || 24
                    root.mangoHorizontal = cfg.horizontal === "1"
                    root.mangoCpuTemp = cfg.cpu_temp === "1"
                    root.mangoGpuTemp = cfg.gpu_temp === "1"
                    root.mangoCpuStats = cfg.cpu_stats === "1"
                    root.mangoGpuStats = cfg.gpu_stats === "1"
                    root.mangoFps = cfg.fps === "1"
                    root.mangoRam = cfg.ram === "1"
                    root.mangoVram = cfg.vram === "1"
                    root.mangoCompact = cfg.hud_compact === "1"
                    root.mangoTextColor = cfg.text_color || "ffffff"
                    root.isLoaded = true
                } catch (e) {
                    console.log("Error reading MangoHud config:", e)
                    root.isLoaded = true
                }
            }
        }
    }

    // Save MangoHud configurations to disk
    Process {
        id: mangoConfigSaver
        stdout: StdioCollector {}
    }

    function saveMangoHudConfig() {
        if (!root.isLoaded) return
        let updates = {
            "fps_limit": root.mangoFpsLimit.toString(),
            "font_size": root.mangoFontSize.toString(),
            "horizontal": root.mangoHorizontal ? "1" : "0",
            "cpu_temp": root.mangoCpuTemp ? "1" : "0",
            "gpu_temp": root.mangoGpuTemp ? "1" : "0",
            "cpu_stats": root.mangoCpuStats ? "1" : "0",
            "gpu_stats": root.mangoGpuStats ? "1" : "0",
            "fps": root.mangoFps ? "1" : "0",
            "ram": root.mangoRam ? "1" : "0",
            "vram": root.mangoVram ? "1" : "0",
            "hud_compact": root.mangoCompact ? "1" : "0",
            "text_color": root.mangoTextColor
        }
        let pyCmd = `import os, json
updates = ${JSON.stringify(updates)}
path = os.path.expanduser('~/.config/mangohud/MangoHud.conf')
os.makedirs(os.path.dirname(path), exist_ok=True)
config = {}
if os.path.exists(path):
    with open(path, 'r') as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith('#'): continue
            if '=' in line:
                k, v = line.split('=', 1)
                config[k.strip()] = v.strip()
            else:
                config[line.strip()] = '1'

managed_keys = ['fps_limit', 'font_size', 'horizontal', 'cpu_temp', 'gpu_temp', 'cpu_stats', 'gpu_stats', 'fps', 'ram', 'vram', 'hud_compact', 'text_color']
for k in managed_keys:
    if k in updates:
        config[k] = updates[k]

with open(path, 'w') as f:
    for k, v in config.items():
        if k in managed_keys:
            if k in ['fps_limit', 'font_size', 'text_color']:
                f.write(f"{k}={v}\\n")
            else:
                if v == '1':
                    f.write(f"{k}\\n")
        else:
            if v == '1':
                f.write(f"{k}\\n")
            else:
                f.write(f"{k}={v}\\n")
`
        mangoConfigSaver.command = ["python3", "-c", pyCmd]
        mangoConfigSaver.running = false
        mangoConfigSaver.running = true
    }

    // Asynchronous sandbox game launcher process for game mode testing
    Process {
        id: glxgearsProcess
        command: ["gamemoderun", "glxgears"]
        stdout: StdioCollector {}
    }

    // CPU Scaling Governor query
    Process {
        id: cpuGovernorQuery
        command: ["sh", "-c", "cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_governors 2>/dev/null && cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n")
                if (lines.length >= 2) {
                    let av = lines[0].trim().split(" ")
                    root.availableGovernors = av
                    root.currentGovernor = lines[1].trim()
                }
            }
        }
    }

    function setCpuGovernor(gov) {
        root.runAction(["pkexec", "cpupower", "frequency-set", "-g", gov])
    }

    // Scan compatibility layers from Steam libraries
    Process {
        id: protonScanner
        command: ["python3", "-c", `
import os, glob, json
paths = [
    os.path.expanduser('~/.steam/steam/steamapps/common/*'),
    os.path.expanduser('~/.local/share/Steam/steamapps/common/*'),
    os.path.expanduser('~/.steam/root/compatibilitytools.d/*'),
    os.path.expanduser('~/.local/share/Steam/compatibilitytools.d/*')
]
runtimes = []
seen = set()
for pattern in paths:
    for p in glob.glob(pattern):
        name = os.path.basename(p)
        if 'proton' in name.lower() or 'steamlinuxruntime' in name.lower():
            resolved = os.path.realpath(p)
            if resolved in seen: continue
            seen.add(resolved)
            status = "Installed"
            if "experimental" in name.lower():
                status = "Experimental"
            elif "ge-" in name.lower():
                status = "GE-Proton"
            elif "runtime" in name.lower():
                status = "Steam Runtime"
            runtimes.append({
                "name": name,
                "path": resolved,
                "status": status
            })
print(json.dumps(runtimes))
`]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                protonModel.clear()
                try {
                    let list = JSON.parse(text.trim())
                    list.forEach(item => {
                        protonModel.append(item)
                    })
                } catch (e) {
                    console.log("Error parsing proton runtimes: " + e)
                }
            }
        }
    }

    Component.onCompleted: {
        protonScanner.running = false; protonScanner.running = true
        cpuGovernorQuery.running = false; cpuGovernorQuery.running = true
    }

    Flickable {
        id: gamingFlickable
        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 40
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol
            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 24

            // Header Section
            ColumnLayout {
                spacing: 4
                Layout.fillWidth: true
                Text {
                    text: "Linux Gaming Booster Center"
                    font.pixelSize: 16
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }
                Text {
                    text: "Configure latencies, Feral GameMode schedulers, CPU performance profiles, and interactive game HUD setups."
                    font.pixelSize: 10
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }
            }

            // 1. Feral GameMode Dashboard Card
            Rectangle {
                Layout.fillWidth: true
                height: 160
                radius: 12
                color: Theme.bgTertiary
                border.color: root.gameModeActive ? Theme.green : Theme.border
                border.width: 1

                // Active glow element
                Rectangle {
                    anchors.fill: parent
                    radius: 12
                    color: "transparent"
                    border.color: Theme.green
                    border.width: 2
                    visible: root.gameModeActive
                    opacity: 0.12
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 20

                    // Left Status Ring Widget
                    Rectangle {
                        width: 124
                        height: 124
                        radius: 62
                        color: Theme.bgSecondary
                        border.color: root.gameModeActive ? Theme.green : Theme.border
                        border.width: 2

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                id: statusIcon
                                text: "󰓅"
                                font.pixelSize: 32
                                color: root.gameModeActive ? Theme.green : Theme.fgMuted
                                horizontalAlignment: Text.AlignHCenter
                                transformOrigin: Item.Center

                                RotationAnimator {
                                    target: statusIcon
                                    from: 0
                                    to: 360
                                    duration: 2500
                                    running: root.gameModeActive
                                    loops: Animation.Infinite
                                }
                            }

                            Text {
                                text: root.gameModeActive ? "BOOSTING" : "STANDBY"
                                font.pixelSize: 9
                                font.bold: true
                                color: root.gameModeActive ? Theme.green : Theme.fgMuted
                                font.family: Theme.fontFamily
                                horizontalAlignment: Text.AlignHCenter
                            }
                        }
                    }

                    // Configuration Details & Sandbox
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "Feral GameMode Daemon"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }
                            Text {
                                text: "Optimizes CPU schedulers, I/O priorities, GPU power states, and system niceties in real-time when running games."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }
                        }

                        RowLayout {
                            spacing: 10

                            // Service Toggle Button
                            Rectangle {
                                height: 32
                                width: 110
                                radius: 6
                                color: root.gameModeActive ? Theme.redBg : Theme.bgSecondary
                                border.color: root.gameModeActive ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: root.gameModeActive ? "Stop Daemon" : "Start Daemon"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                TapHandler {
                                    onTapped: {
                                        let action = root.gameModeActive ? "stop" : "start"
                                        root.runAction(["systemctl", "--user", action, "gamemoded.service"])
                                    }
                                }
                            }

                            // Sandbox Performance Test Button
                            Rectangle {
                                height: 32
                                Layout.fillWidth: true
                                radius: 6
                                color: glxgearsProcess.running ? Qt.rgba(0.2, 0.8, 0.2, 0.12) : Theme.bgSecondary
                                border.color: glxgearsProcess.running ? Theme.green : Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: glxgearsProcess.running ? Theme.green : Theme.fgMuted
                                        visible: glxgearsProcess.running
                                        SequentialAnimation on opacity {
                                            running: glxgearsProcess.running
                                            loops: Animation.Infinite
                                            NumberAnimation { from: 1.0; to: 0.2; duration: 800 }
                                            NumberAnimation { from: 0.2; to: 1.0; duration: 800 }
                                        }
                                    }
                                    Text {
                                        text: glxgearsProcess.running ? "Stop Performance Test" : "Launch Test Mode (GLXGears)"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }
                                }

                                TapHandler {
                                    onTapped: {
                                        glxgearsProcess.running = !glxgearsProcess.running
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 2. CPU governor cycle card
            Rectangle {
                Layout.fillWidth: true
                height: 110
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "CPU Frequency Governor Selector"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }
                            Text {
                                text: "Forces CPU cores to run at peak capacity for gaming latency optimization via cpupower."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            height: 20; width: 94; radius: 4
                            color: root.currentGovernor === "performance" ? Theme.redBg : Theme.bgSecondary
                            border.color: root.currentGovernor === "performance" ? Theme.red : Theme.border
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: root.currentGovernor.toUpperCase() || "UNKNOWN"
                                font.pixelSize: 8
                                font.bold: true
                                color: root.currentGovernor === "performance" ? Theme.red : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                        }
                    }

                    // Cycle buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: root.availableGovernors.length > 0 ? root.availableGovernors : ["performance", "schedutil", "powersave"]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 34
                                radius: 6
                                color: root.currentGovernor === modelData ? Theme.redBg : Theme.bgSecondary
                                border.color: root.currentGovernor === modelData ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                    font.pixelSize: 9
                                    font.bold: root.currentGovernor === modelData
                                    color: root.currentGovernor === modelData ? Theme.fg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                TapHandler {
                                    onTapped: root.setCpuGovernor(modelData)
                                }
                            }
                        }
                    }
                }
            }

            // 3. MangoHud configurator
            Rectangle {
                Layout.fillWidth: true
                height: 480
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 16

                    // Title & environment.d config
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "MangoHud Overlay Configurator"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }
                            Text {
                                text: "Live-tweak system-wide metrics, font sizes, positioning, custom HUD layout, and color palettes."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                        }
                        Item { Layout.fillWidth: true }
                        
                        // Active toggle
                        Rectangle {
                            height: 28; width: 140; radius: 6
                            color: root.mangoHudActive ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoHudActive ? Theme.red : Theme.border
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: root.mangoHudActive ? "Global HUD: ACTIVE" : "Global HUD: DISABLED"
                                font.pixelSize: 8
                                font.bold: true
                                color: root.mangoHudActive ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                            TapHandler {
                                onTapped: {
                                    let cmd = root.mangoHudActive 
                                        ? ["sh", "-c", "rm -f ~/.config/environment.d/mangohud.conf"] 
                                        : ["sh", "-c", "mkdir -p ~/.config/environment.d && echo 'MANGOHUD=1' > ~/.config/environment.d/mangohud.conf"]
                                    root.runAction(cmd)
                                }
                            }
                        }
                    }

                    // Interactive Live Simulator Preview
                    Rectangle {
                        Layout.fillWidth: true
                        height: 110
                        radius: 8
                        color: "#050505"
                        clip: true
                        border.color: Theme.border
                        border.width: 1

                        // Grid matrix gradient background
                        Rectangle {
                            anchors.fill: parent
                            opacity: 0.12
                            gradient: Gradient {
                                orientation: Gradient.Diagonal
                                GradientStop { position: 0.0; color: Theme.red }
                                GradientStop { position: 0.5; color: "purple" }
                                GradientStop { position: 1.0; color: "blue" }
                            }
                        }

                        // Simulated target reticle
                        Rectangle { anchors.centerIn: parent; width: 6; height: 6; radius: 3; color: "#66ffffff" }
                        Rectangle { anchors.centerIn: parent; width: 20; height: 1; color: "#44ffffff" }
                        Rectangle { anchors.centerIn: parent; width: 1; height: 20; color: "#44ffffff" }

                        Text {
                            anchors.bottom: parent.bottom; anchors.right: parent.right; anchors.margins: 6
                            text: "SIMULATED GAME PREVIEW"
                            font.pixelSize: 7; font.bold: true; color: "#33ffffff"; font.family: Theme.fontFamily
                        }

                        // The Real-Time Rendered HUD
                        Rectangle {
                            id: previewBox
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.margins: 8
                            width: root.mangoHorizontal ? parent.width - 16 : Math.min(160, Math.max(80, root.mangoFontSize * 4.2))
                            height: root.mangoHorizontal ? Math.max(26, root.mangoFontSize + 6) : previewLayout.implicitHeight + 8
                            radius: 4
                            color: Qt.rgba(0.02, 0.02, 0.02, 0.85)
                            border.color: "#22ffffff"
                            border.width: 1

                            // Horizontal Layout Preview
                            RowLayout {
                                visible: root.mangoHorizontal
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 10

                                Text {
                                    text: "144 FPS"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    font.bold: true
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoFps
                                }
                                Text {
                                    text: "CPU 54°C"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoCpuTemp
                                }
                                Text {
                                    text: "GPU 62°C"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoGpuTemp
                                }
                                Text {
                                    text: "RAM 8.4G"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoRam
                                }
                            }

                            // Vertical Layout Preview
                            ColumnLayout {
                                id: previewLayout
                                visible: !root.mangoHorizontal
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.margins: 4
                                spacing: 1

                                Text {
                                    text: root.mangoCompact ? "144" : "FPS: 144"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    font.bold: true
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoFps
                                }
                                Text {
                                    text: root.mangoCompact ? "54°C" : "CPU TEMP: 54°C"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoCpuTemp
                                }
                                Text {
                                    text: root.mangoCompact ? "42%" : "CPU LOAD: 42%"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    visible: root.mangoCpuStats
                                }
                                Text {
                                    text: root.mangoCompact ? "62°C" : "GPU TEMP: 62°C"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: "#" + root.mangoTextColor
                                    font.family: Theme.fontFamily
                                    visible: root.mangoGpuTemp
                                }
                                Text {
                                    text: root.mangoCompact ? "68%" : "GPU LOAD: 68%"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    visible: root.mangoGpuStats
                                }
                                Text {
                                    text: root.mangoCompact ? "8.4G" : "RAM: 8.4 GB"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    visible: root.mangoRam
                                }
                                Text {
                                    text: root.mangoCompact ? "4.2G" : "VRAM: 4.2 GB"
                                    font.pixelSize: Math.max(8, root.mangoFontSize / 2)
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    visible: root.mangoVram
                                }
                            }
                        }
                    }

                    // Sliders Section
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            RowLayout {
                                Text { text: "HUD Font Scaling"; font.pixelSize: 10; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.mangoFontSize + "px"; font.pixelSize: 10; color: Theme.red; font.family: Theme.fontFamily; font.bold: true }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 10
                                to: 40
                                value: root.mangoFontSize
                                onMoved: (val) => {
                                    if (root.isLoaded) {
                                        root.mangoFontSize = Math.round(val)
                                        root.saveMangoHudConfig()
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            RowLayout {
                                Text { text: "FPS Cap Selector"; font.pixelSize: 10; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.mangoFpsLimit === 0 ? "Unlimited" : (root.mangoFpsLimit + " FPS"); font.pixelSize: 10; color: Theme.red; font.family: Theme.fontFamily; font.bold: true }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0
                                to: 240
                                value: root.mangoFpsLimit
                                onMoved: (val) => {
                                    if (root.isLoaded) {
                                        root.mangoFpsLimit = Math.round(val)
                                        root.saveMangoHudConfig()
                                    }
                                }
                            }
                        }
                    }

                    // Theme Palette Selection
                    RowLayout {
                        spacing: 12
                        Layout.fillWidth: true
                        Text { text: "Accent Palette Color:"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        
                        Row {
                            spacing: 8
                            Repeater {
                                model: [
                                    { name: "Theme", color: Theme.red, getHex: () => {
                                        let r = Math.round(Theme.red.r * 255).toString(16).padStart(2, '0')
                                        let g = Math.round(Theme.red.g * 255).toString(16).padStart(2, '0')
                                        let b = Math.round(Theme.red.b * 255).toString(16).padStart(2, '0')
                                        return r + g + b
                                    } },
                                    { name: "Green", color: "#22ff22", getHex: () => "22ff22" },
                                    { name: "Yellow", color: "#ffff22", getHex: () => "ffff22" },
                                    { name: "Blue", color: "#33ccff", getHex: () => "33ccff" },
                                    { name: "Pink", color: "#ff33aa", getHex: () => "ff33aa" },
                                    { name: "White", color: "#ffffff", getHex: () => "ffffff" }
                                ]
                                delegate: Rectangle {
                                    width: 18; height: 18; radius: 9
                                    color: modelData.color
                                    border.color: root.mangoTextColor.toLowerCase() === modelData.getHex().toLowerCase() ? "white" : "transparent"
                                    border.width: 2
                                    
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 9
                                        color: "transparent"
                                        border.color: Theme.border
                                        border.width: 1
                                        visible: root.mangoTextColor.toLowerCase() !== modelData.getHex().toLowerCase()
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.isLoaded) {
                                                root.mangoTextColor = modelData.getHex()
                                                root.saveMangoHudConfig()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Hex Box
                        Rectangle {
                            height: 24; width: 80; radius: 4
                            color: Theme.bgSecondary
                            border.color: hexInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 2
                                Text { text: "#"; font.pixelSize: 8; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                TextInput {
                                    id: hexInput
                                    Layout.fillWidth: true
                                    font.pixelSize: 8
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                    text: root.mangoTextColor
                                    selectByMouse: true
                                    onTextChanged: {
                                        if (text.length === 6 && activeFocus) {
                                            if (root.isLoaded) {
                                                root.mangoTextColor = text
                                                root.saveMangoHudConfig()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Toggles Matrix
                    GridLayout {
                        columns: 4
                        Layout.fillWidth: true
                        columnSpacing: 10
                        rowSpacing: 10

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoHorizontal ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoHorizontal ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Horizontal Layout"; font.pixelSize: 9; font.bold: root.mangoHorizontal; color: root.mangoHorizontal ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoHorizontal = !root.mangoHorizontal; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoCompact ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoCompact ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Compact Labels"; font.pixelSize: 9; font.bold: root.mangoCompact; color: root.mangoCompact ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoCompact = !root.mangoCompact; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoFps ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoFps ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "Show FPS Overlay"; font.pixelSize: 9; font.bold: root.mangoFps; color: root.mangoFps ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoFps = !root.mangoFps; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoCpuTemp ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoCpuTemp ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "CPU Temperature"; font.pixelSize: 9; font.bold: root.mangoCpuTemp; color: root.mangoCpuTemp ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoCpuTemp = !root.mangoCpuTemp; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoCpuStats ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoCpuStats ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "CPU Usage Stats"; font.pixelSize: 9; font.bold: root.mangoCpuStats; color: root.mangoCpuStats ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoCpuStats = !root.mangoCpuStats; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoGpuTemp ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoGpuTemp ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "GPU Temperature"; font.pixelSize: 9; font.bold: root.mangoGpuTemp; color: root.mangoGpuTemp ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoGpuTemp = !root.mangoGpuTemp; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: root.mangoGpuStats ? Theme.redBg : Theme.bgSecondary
                            border.color: root.mangoGpuStats ? Theme.red : Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "GPU Usage Stats"; font.pixelSize: 9; font.bold: root.mangoGpuStats; color: root.mangoGpuStats ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                            TapHandler { onTapped: { if (root.isLoaded) { root.mangoGpuStats = !root.mangoGpuStats; root.saveMangoHudConfig() } } }
                        }

                        Rectangle {
                            Layout.fillWidth: true; height: 32; radius: 6
                            color: (root.mangoRam || root.mangoVram) ? Theme.redBg : Theme.bgSecondary
                            border.color: (root.mangoRam || root.mangoVram) ? Theme.red : Theme.border
                            border.width: 1
                            Text { 
                                anchors.centerIn: parent
                                text: (root.mangoRam && root.mangoVram) ? "Memory + VRAM Active" : ((root.mangoRam) ? "Memory Stats" : ((root.mangoVram) ? "VRAM Stats" : "Memory HUD Muted"))
                                font.pixelSize: 9
                                font.bold: root.mangoRam || root.mangoVram
                                color: (root.mangoRam || root.mangoVram) ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                            TapHandler { 
                                onTapped: { 
                                    if (root.isLoaded) {
                                        if (!root.mangoRam && !root.mangoVram) {
                                            root.mangoRam = true
                                        } else if (root.mangoRam && !root.mangoVram) {
                                            root.mangoVram = true
                                        } else if (root.mangoRam && root.mangoVram) {
                                            root.mangoRam = false
                                        } else {
                                            root.mangoRam = false
                                            root.mangoVram = false
                                        }
                                        root.saveMangoHudConfig()
                                    }
                                } 
                            }
                        }
                    }
                }
            }

            // 4. Proton compatibility runtime scanner roster
            Rectangle {
                Layout.fillWidth: true
                height: Math.max(160, 68 + protonModel.count * 52)
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "Proton & Wine Runtime Roster"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }
                            Text {
                                text: "Scanned compatibility layers from Steam library folders. Steam binds games to these layers automatically."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                        }
                        Item { Layout.fillWidth: true }
                        // Refresh
                        Rectangle {
                            height: 24; width: 68; radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: "Re-scan"
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }
                            TapHandler {
                                onTapped: {
                                    protonScanner.running = false
                                    protonScanner.running = true
                                }
                            }
                        }
                    }

                    // ListView of active Steam Layers
                    ListView {
                        id: protonList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 8
                        clip: true
                        model: protonModel
                        interactive: false

                        delegate: Rectangle {
                            width: protonList.width
                            height: 44
                            radius: 8
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 12

                                Rectangle {
                                    width: 24; height: 24; radius: 12
                                    color: model.status === "Experimental" ? Theme.redBg : Theme.bgTertiary
                                    Text {
                                        anchors.centerIn: parent
                                        text: model.status === "Experimental" ? "󱐋" : (model.status === "GE-Proton" ? "󰡨" : "󰓅")
                                        font.pixelSize: 12
                                        color: model.status === "Experimental" ? Theme.red : Theme.fgMuted
                                    }
                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true
                                    Text {
                                        text: model.name
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: model.path
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideMiddle
                                        Layout.fillWidth: true
                                    }
                                }

                                // Status Badge
                                Rectangle {
                                    height: 18; width: 90; radius: 4
                                    color: model.status === "Experimental" ? Theme.redBg : Theme.bgTertiary
                                    border.color: model.status === "Experimental" ? Theme.red : Theme.border
                                    border.width: 1
                                    Text {
                                        anchors.centerIn: parent
                                        text: model.status.toUpperCase()
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: model.status === "Experimental" ? Theme.red : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item { height: 20 }
        }
    }

    // Modern Unified Smooth Scrollbar
    Scrollbar {
        target: gamingFlickable
        topMargin: 80
    }
}
