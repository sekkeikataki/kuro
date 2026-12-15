import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: smWindow

    readonly property bool isBottom: Theme.barPosition === "bottom"
    readonly property int barOffset: Theme.barHeight + (Theme.barStyle === "floating" ? Theme.barMargin * 2 : 0) + 8

    anchors { right: true; top: !isBottom; bottom: isBottom }
    margins  { top: !isBottom ? barOffset : 0; bottom: isBottom ? barOffset : 0; right: 10 }
    implicitWidth: 340
    implicitHeight: 460

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-sysmon"
    visible: ShellState.systemMonitorVisible
    color: "transparent"

    // ── History buffers ────────────────────────────────────────────────────
    property var cpuHistory:  []
    property var ramHistory:  []
    property var gpuHistory:  []

    function pushSample(arr, val) {
        var next = arr.slice()
        next.push(val)
        if (next.length > 30) next.shift()
        return next
    }

    Connections {
        target: SystemStats
        enabled: ShellState.systemMonitorVisible
        function onCpuChanged() { smWindow.cpuHistory = smWindow.pushSample(smWindow.cpuHistory, SystemStats.cpu) }
        function onRamChanged() { smWindow.ramHistory = smWindow.pushSample(smWindow.ramHistory, SystemStats.ram) }
        function onGpuChanged() { smWindow.gpuHistory = smWindow.pushSample(smWindow.gpuHistory, SystemStats.gpu) }
    }

    // ── Panel ─────────────────────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color:  Theme.bg
        radius: 14
        border.color: Theme.red
        border.width: 1
        clip: true

        layer.enabled: true
        layer.effect: null // keep for compositor blur if available

        // Slide-in
        opacity: ShellState.systemMonitorVisible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        // ── Header ───────────────────────────────────────────────────────
        Item {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right }
            height: 44

            Text {
                anchors.left: parent.left; anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "SYSTEM MONITOR"
                font { pixelSize: 11; bold: true; letterSpacing: 1.5; family: Theme.fontFamily }
                color: Theme.red
            }

            // Close ×
            Rectangle {
                anchors.right: parent.right; anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                width: 22; height: 22; radius: 11
                color: cHov.hovered ? Theme.redBg : "transparent"
                border.color: cHov.hovered ? Theme.red : Theme.border; border.width: 1
                Behavior on color { ColorAnimation { duration: 120 } }
                Text { anchors.centerIn: parent; text: "󰅖"; font.pixelSize: 13; font.family: Theme.fontFamily; color: Theme.fgMuted }
                HoverHandler { id: cHov }
                TapHandler   { onTapped: ShellState.systemMonitorVisible = false }
            }

            Rectangle {
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
                height: 1; color: Theme.border
            }
        }

        // ── Body ─────────────────────────────────────────────────────────
        ColumnLayout {
            anchors { top: header.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
            anchors.margins: 14
            spacing: 12

            // ── Arc gauges row ────────────────────────────────────────────
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                // ── CPU gauge ──
                Item {
                    Layout.fillWidth: true
                    height: 94

                    Canvas {
                        id: cpuArc
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 68; height: 68
                        property int val: SystemStats.cpu
                        onValChanged: requestPaint()
                        onPaint: drawArc(this, val)
                    }
                    Column {
                        anchors.centerIn: cpuArc; spacing: 0
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰻠"; font.pixelSize: 14; font.family: Theme.fontFamily; color: Theme.red }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.cpu + "%"; font.pixelSize: 9; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg }
                    }
                    Column {
                        anchors.top: cpuArc.bottom; anchors.horizontalCenter: cpuArc.horizontalCenter; anchors.topMargin: 2
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "CPU"; font.pixelSize: 8; font.letterSpacing: 1; font.family: Theme.fontFamily; color: Theme.fgMuted
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: SystemStats.cpuTemp + "°C"; font.pixelSize: 8; font.bold: true; font.family: Theme.fontFamily; color: Theme.red
                        }
                    }
                }

                // ── RAM gauge ──
                Item {
                    Layout.fillWidth: true
                    height: 94

                    Canvas {
                        id: ramArc
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 68; height: 68
                        property int val: SystemStats.ram
                        onValChanged: requestPaint()
                        onPaint: drawArc(this, val)
                    }
                    Column {
                        anchors.centerIn: ramArc; spacing: 0
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰍛"; font.pixelSize: 14; font.family: Theme.fontFamily; color: Theme.red }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.ram + "%"; font.pixelSize: 9; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg }
                    }
                    Column {
                        anchors.top: ramArc.bottom; anchors.horizontalCenter: ramArc.horizontalCenter; anchors.topMargin: 2
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "RAM"; font.pixelSize: 8; font.letterSpacing: 1; font.family: Theme.fontFamily; color: Theme.fgMuted
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ""; font.pixelSize: 8; font.family: Theme.fontFamily; color: "transparent"
                        }
                    }
                }

                // ── GPU gauge ──
                Item {
                    Layout.fillWidth: true
                    height: 94

                    Canvas {
                        id: gpuArc
                        anchors.top: parent.top
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 68; height: 68
                        property int val: SystemStats.gpu
                        onValChanged: requestPaint()
                        onPaint: drawArc(this, val)
                    }
                    Column {
                        anchors.centerIn: gpuArc; spacing: 0
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰍹"; font.pixelSize: 14; font.family: Theme.fontFamily; color: Theme.red }
                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: SystemStats.gpu + "%"; font.pixelSize: 9; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg }
                    }
                    Column {
                        anchors.top: gpuArc.bottom; anchors.horizontalCenter: gpuArc.horizontalCenter; anchors.topMargin: 2
                        spacing: 1
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "GPU"; font.pixelSize: 8; font.letterSpacing: 1; font.family: Theme.fontFamily; color: Theme.fgMuted
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: SystemStats.gpuTemp + "°C (HS: " + SystemStats.gpuHotspot + "°C)"; font.pixelSize: 8; font.bold: true; font.family: Theme.fontFamily; color: Theme.red
                        }
                    }
                }
            }

            // Divider
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border; opacity: 0.5 }

            // ── Sparkline rows ────────────────────────────────────────────
            SparklineRow {
                label: "CPU"
                icon: "󰻠"
                history: smWindow.cpuHistory
                pct: SystemStats.cpu
                subText: SystemStats.cpuTemp + "°C"
            }
            SparklineRow {
                label: "RAM"
                icon: "󰍛"
                history: smWindow.ramHistory
                pct: SystemStats.ram
            }
            SparklineRow {
                label: "GPU"
                icon: "󰍹"
                history: smWindow.gpuHistory
                pct: SystemStats.gpu
                subText: SystemStats.gpuTemp + "°C (HS: " + SystemStats.gpuHotspot + "°C)"
            }

            // Divider
            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border; opacity: 0.5 }

            // ── Battery bar ───────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                height: 34
                radius: 8
                color: Theme.bgSecondary
                border.color: Theme.border; border.width: 1
                visible: SystemStats.battery > 0

                RowLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 8
                    Text {
                        text: SystemStats.batteryCharging ? "󰂄" : (SystemStats.battery <= 15 ? "󰁺" : (SystemStats.battery <= 40 ? "󰁽" : "󰁿"))
                        font.pixelSize: 13; font.family: "Outfit"; color: Theme.red
                    }
                    Text {
                        text: "BATTERY"
                        font.pixelSize: 9; font.bold: true; font.letterSpacing: 1; font.family: "Outfit"; color: Theme.fgMuted
                        Layout.fillWidth: true
                    }
                    Text {
                        text: SystemStats.battery + "%"
                        font.pixelSize: 10; font.bold: true; font.family: "Outfit"
                        color: SystemStats.battery <= 15 && !SystemStats.batteryCharging ? Theme.red : Theme.fg
                    }
                }
            }

            // ── Uptime bar ────────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                height: 34
                radius: 8
                color: Theme.bgSecondary
                border.color: Theme.border; border.width: 1

                RowLayout {
                    anchors.fill: parent; anchors.margins: 10; spacing: 8
                    Text { text: "󰒋"; font.pixelSize: 13; font.family: Theme.fontFamily; color: Theme.red }
                    Text {
                        id: uptimeTxt
                        text: "uptime  …"
                        font.pixelSize: 10; font.family: Theme.fontFamily; color: Theme.fgMuted
                        Layout.fillWidth: true
                    }
                }

                property Process uptimeProc: Process {
                    command: ["sh", "-c", "uptime -p 2>/dev/null || echo 'n/a'"]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            uptimeTxt.text = "uptime  " + text.trim().replace(/^up\s*/, "")
                        }
                    }
                }

                Timer {
                    interval: 10000; running: ShellState.systemMonitorVisible; repeat: true; triggeredOnStart: true
                    onTriggered: {
                        parent.uptimeProc.running = false
                        parent.uptimeProc.running = true
                    }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // ── Arc draw helper (called from each canvas.onPaint) ─────────────────
    function drawArc(canvas, val, heat) {
        var ctx = canvas.getContext("2d")
        ctx.reset()
        var cx = canvas.width / 2, cy = canvas.height / 2, r = 26
        var startA = Math.PI * 0.75
        var endFull = Math.PI * 2.25

        // Track
        ctx.beginPath()
        ctx.arc(cx, cy, r, startA, endFull)
        ctx.lineWidth = 7
        ctx.strokeStyle = "#1c1c1c"
        ctx.lineCap = "round"
        ctx.stroke()

        if (val <= 0) return

        // Filled arc — warmer colour at high values
        var pct = Math.max(0, Math.min(100, val)) / 100
        ctx.beginPath()
        ctx.arc(cx, cy, r, startA, startA + (endFull - startA) * pct)
        ctx.lineWidth = 7
        ctx.strokeStyle = (heat && pct > 0.75) || (!heat && pct > 0.80) ? "#ff6644" : Theme.red.toString()
        ctx.lineCap = "round"
        ctx.stroke()
    }

    // ── Sparkline row component ────────────────────────────────────────────
    component SparklineRow: Item {
        property string label:  ""
        property string icon:   ""
        property var    history: []
        property int    pct:    0
        property string suffix: "%"
        property int    maxVal: 100
        property string subText: ""

        Layout.fillWidth: true
        implicitHeight: 34

        Rectangle {
            anchors.fill: parent
            color: Theme.bgSecondary
            radius: 7
            border.color: Theme.border; border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 9; anchors.rightMargin: 9
                spacing: 6

                Text { text: parent.parent.parent.icon; font.pixelSize: 12; font.family: Theme.fontFamily; color: Theme.red }
                
                Column {
                    Layout.preferredWidth: 32
                    spacing: 1
                    Text {
                        text: parent.parent.parent.parent.label
                        font.pixelSize: 9; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg
                    }
                    Text {
                        text: parent.parent.parent.parent.subText
                        font.pixelSize: 7; font.family: Theme.fontFamily; color: Theme.fgMuted
                        visible: parent.parent.parent.parent.subText !== ""
                    }
                }

                Canvas {
                    Layout.fillWidth: true
                    height: 24

                    property var hist:   parent.parent.parent.history
                    property int maxV:   parent.parent.parent.maxVal
                    onHistChanged: requestPaint()

                    onPaint: {
                        var ctx = getContext("2d")
                        ctx.reset()
                        if (!hist || hist.length < 2) return

                        ctx.beginPath()
                        for (var i = 0; i < hist.length; i++) {
                            var x = (i / (hist.length - 1)) * width
                            var y = height - (hist[i] / maxV) * height * 0.9
                            i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)
                        }
                        ctx.strokeStyle = Theme.red.toString()
                        ctx.lineWidth = 1.5
                        ctx.lineJoin = "round"
                        ctx.stroke()

                        // Fill
                        ctx.lineTo(width, height)
                        ctx.lineTo(0, height)
                        ctx.closePath()
                        ctx.fillStyle = Qt.rgba(1, 0.2, 0.2, 0.13)
                        ctx.fill()
                    }
                }

                Text {
                    text: parent.parent.parent.pct + parent.parent.parent.suffix
                    font.pixelSize: 9; font.bold: true; font.family: Theme.fontFamily; color: Theme.red
                    Layout.preferredWidth: 36
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }
}
