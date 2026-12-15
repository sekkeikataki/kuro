import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "../Modules"
import "../Services"

PanelWindow {
    id: ccWindow

    readonly property bool isBottom: Theme.barPosition === "bottom"
    readonly property int barOffset: Theme.barHeight + (Theme.barStyle === "floating" ? Theme.barMargin * 2 : 0) + 8

    anchors {
        right: true
        top: !isBottom
        bottom: isBottom
    }
    margins {
        top: !isBottom ? barOffset : 0
        bottom: isBottom ? barOffset : 0
        right: 10
    }

    implicitWidth: 380
    implicitHeight: Math.min(720, ccCol.implicitHeight + 36)

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-cc"

    visible: ShellState.controlCenterVisible
    color: "transparent"

    // Laptop-adaptive hardware probes (auto-hide on desktop, auto-show on Lenovo Yoga 7)
    property bool hasBacklight: false
    property int brightnessPct: 50
    property bool hasBattery: false
    property int batteryPct: 100
    property string batteryStatus: ""
    property bool nightLightOn: false
    property bool caffeineOn: false

    onVisibleChanged: {
        if (visible) {
            ShellState.notificationCenterVisible = false
            ShellState.systemMonitorVisible = false
            hwProbe.running = false
            hwProbe.running = true
        }
    }

    // Native PipeWire Master Sink + Per-App Streams
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }
    readonly property var sinkAudio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null

    readonly property var appStreams: {
        var nodes = Pipewire.nodes ? Pipewire.nodes.values : []
        var out = []
        for (var i = 0; i < nodes.length; i++) {
            var n = nodes[i]
            if (n && n.isStream && !n.isSink && n.audio) out.push(n)
        }
        return out
    }

    PwObjectTracker {
        objects: ccWindow.appStreams
    }

    // Native MPRIS Active Player
    readonly property var activePlayer: {
        var list = Mpris.players.values
        if (!list || list.length === 0) return null
        for (var i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing) return list[i]
        }
        return list[0]
    }
    readonly property bool isPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    // Hardware & toggle state probe
    Process {
        id: hwProbe
        command: ["bash", "-c",
            "B=$(brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "BAT=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n1); " +
            "BST=$(cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n1); " +
            "NL=$(pgrep -x hyprsunset >/dev/null 2>&1 && echo 1 || echo 0); " +
            "CF=$([ -f /tmp/hypr_idle_inhibit.pid ] && kill -0 $(cat /tmp/hypr_idle_inhibit.pid 2>/dev/null) 2>/dev/null && echo 1 || echo 0); " +
            "printf '%s|%s|%s|%s|%s\n' \"$B\" \"$BAT\" \"$BST\" \"$NL\" \"$CF\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim().split("|")
                if (p.length >= 5) {
                    ccWindow.hasBacklight = p[0] !== ""
                    if (p[0] !== "") ccWindow.brightnessPct = parseInt(p[0]) || 50
                    ccWindow.hasBattery = p[1] !== ""
                    if (p[1] !== "") ccWindow.batteryPct = parseInt(p[1]) || 0
                    ccWindow.batteryStatus = p[2] || ""
                    ccWindow.nightLightOn = p[3] === "1"
                    ccWindow.caffeineOn = p[4] === "1"
                }
            }
        }
    }

    Process { id: actionProc }
    function runCmd(cmd) {
        actionProc.running = false
        actionProc.command = ["bash", "-c", cmd]
        actionProc.running = true
    }

    readonly property var quickTiles: [
        { id: "dnd",       icon: ShellState.dndEnabled ? "󰂛" : "󰂚", label: "DND",         active: ShellState.dndEnabled },
        { id: "night",     icon: "󰖔",                               label: "Night Light", active: ccWindow.nightLightOn },
        { id: "caffeine",  icon: "󰅶",                               label: "Caffeine",    active: ccWindow.caffeineOn },
        { id: "preset",    icon: "󰏘",                               label: Theme.preset.split("-")[0], active: false },
        { id: "wallpaper", icon: "󰸉",                               label: "Wallpaper",   active: false },
        { id: "power",     icon: "󰓅",                               label: "Power",       active: false }
    ]

    function triggerQuickTile(tileId) {
        if (tileId === "dnd") ShellState.dndEnabled = !ShellState.dndEnabled
        else if (tileId === "night") { ccWindow.nightLightOn = !ccWindow.nightLightOn; ccWindow.runCmd("~/.config/hypr/scripts/night_light.sh toggle") }
        else if (tileId === "caffeine") { ccWindow.caffeineOn = !ccWindow.caffeineOn; ccWindow.runCmd("~/.config/hypr/scripts/idle_inhibitor.sh toggle") }
        else if (tileId === "preset") ccWindow.runCmd("python3 ~/.config/quickshell/scripts/apply_theme.py --cycle")
        else if (tileId === "wallpaper") { ShellState.controlCenterVisible = false; ShellState.wallpaperPickerVisible = true }
        else if (tileId === "power") ccWindow.runCmd("~/.config/hypr/scripts/power_profile.sh")
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius + 2
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

        Rectangle {
            visible: Theme.accentLine
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.radius
            anchors.rightMargin: Theme.radius
            height: 2
            color: Theme.red
            opacity: 0.85
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: 16
            contentHeight: ccCol.implicitHeight
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: ccCol
                width: parent.width
                spacing: 14

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "CONTROL CENTER"
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.4
                        font.family: Theme.fontFamily
                        color: Theme.red
                    }

                    Item { Layout.fillWidth: true }

                    // Battery Pill (auto-shown on Yoga 7 laptop)
                    Rectangle {
                        visible: ccWindow.hasBattery
                        implicitHeight: 24
                        implicitWidth: batTxt.implicitWidth + 14
                        radius: 6
                        color: Theme.alpha(Theme.fg, 0.05)
                        border.color: Theme.glassBorder
                        Text {
                            id: batTxt
                            anchors.centerIn: parent
                            text: (ccWindow.batteryStatus === "Charging" ? "󰂄 " : "󰁹 ") + ccWindow.batteryPct + "%"
                            font.pixelSize: 10
                            font.bold: true
                            font.family: Theme.monoFont
                            color: ccWindow.batteryPct <= 20 ? Theme.red : Theme.green
                        }
                    }

                    // Settings Shortcut
                    Rectangle {
                        width: 28; height: 28; radius: 6
                        color: cfgHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                        border.color: cfgHover.hovered ? Theme.red : Theme.glassBorder
                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            font.pixelSize: 14
                            font.family: Theme.monoFont
                            color: cfgHover.hovered ? Theme.red : Theme.fgMuted
                        }
                        HoverHandler { id: cfgHover }
                        TapHandler {
                            onTapped: {
                                ShellState.controlCenterVisible = false
                                ShellState.settingsVisible = true
                            }
                        }
                    }
                }

                // Quick Toggles Grid (2x3)
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: ccWindow.quickTiles
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 54
                            radius: Theme.radiusSmall
                            color: modelData.active ? Theme.redBg : (tileHover.hovered ? Theme.alpha(Theme.fg, 0.07) : Theme.alpha(Theme.fg, 0.03))
                            border.color: modelData.active ? Theme.red : Theme.glassBorder
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 3
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.icon
                                    font.pixelSize: 16
                                    font.family: Theme.monoFont
                                    color: modelData.active ? Theme.red : Theme.fg
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.label
                                    font.pixelSize: 10
                                    font.bold: modelData.active
                                    font.family: Theme.fontFamily
                                    color: modelData.active ? Theme.red : Theme.fgMuted
                                }
                            }

                            HoverHandler { id: tileHover }
                            TapHandler { onTapped: ccWindow.triggerQuickTile(modelData.id) }
                        }
                    }
                }

                // Master Audio Slider (Native PipeWire)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 56
                    radius: Theme.radiusSmall
                    color: Theme.alpha(Theme.fg, 0.03)
                    border.color: Theme.glassBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 30; height: 30; radius: 6
                            color: (ccWindow.sinkAudio && ccWindow.sinkAudio.muted) ? Theme.surfaceTertiary : Theme.redBg
                            Text {
                                anchors.centerIn: parent
                                text: (ccWindow.sinkAudio && ccWindow.sinkAudio.muted) ? "󰖁" : "󰕾"
                                font.pixelSize: 15
                                font.family: Theme.monoFont
                                color: (ccWindow.sinkAudio && ccWindow.sinkAudio.muted) ? Theme.fgMuted : Theme.red
                            }
                            TapHandler {
                                onTapped: if (ccWindow.sinkAudio) ccWindow.sinkAudio.muted = !ccWindow.sinkAudio.muted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Master Volume"; font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: ccWindow.sinkAudio ? Math.round(ccWindow.sinkAudio.volume * 100) + "%" : "--"
                                    font.pixelSize: 11; font.bold: true; font.family: Theme.monoFont; color: Theme.red
                                }
                            }
                            Rectangle {
                                id: volTrack
                                Layout.fillWidth: true
                                height: 8; radius: 4
                                color: Theme.surfaceTertiary
                                Rectangle {
                                    height: parent.height
                                    width: parent.width * Math.min(1.0, ccWindow.sinkAudio ? ccWindow.sinkAudio.volume : 0)
                                    radius: 4
                                    color: (ccWindow.sinkAudio && ccWindow.sinkAudio.muted) ? Theme.fgDark : Theme.red
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onPressed: (m) => { if (ccWindow.sinkAudio) ccWindow.sinkAudio.volume = Math.max(0, Math.min(1.0, m.x / width)) }
                                    onPositionChanged: (m) => { if (pressed && ccWindow.sinkAudio) ccWindow.sinkAudio.volume = Math.max(0, Math.min(1.0, m.x / width)) }
                                }
                            }
                        }
                    }
                }

                // Auto-Detected Brightness Slider (Lenovo Yoga 7)
                Rectangle {
                    visible: ccWindow.hasBacklight
                    Layout.fillWidth: true
                    implicitHeight: 56
                    radius: Theme.radiusSmall
                    color: Theme.alpha(Theme.fg, 0.03)
                    border.color: Theme.glassBorder
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        Rectangle {
                            width: 30; height: 30; radius: 6
                            color: Theme.redBg
                            Text { anchors.centerIn: parent; text: "󰃠"; font.pixelSize: 15; font.family: Theme.monoFont; color: Theme.red }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 5
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Display Brightness"; font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg }
                                Item { Layout.fillWidth: true }
                                Text { text: ccWindow.brightnessPct + "%"; font.pixelSize: 11; font.bold: true; font.family: Theme.monoFont; color: Theme.red }
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 8; radius: 4
                                color: Theme.surfaceTertiary
                                Rectangle {
                                    height: parent.height
                                    width: parent.width * (ccWindow.brightnessPct / 100.0)
                                    radius: 4
                                    color: Theme.red
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onPressed: (m) => {
                                        ccWindow.brightnessPct = Math.max(5, Math.min(100, Math.round((m.x / width) * 100)))
                                        ccWindow.runCmd("brightnessctl set " + ccWindow.brightnessPct + "%")
                                    }
                                    onPositionChanged: (m) => {
                                        if (pressed) {
                                            ccWindow.brightnessPct = Math.max(5, Math.min(100, Math.round((m.x / width) * 100)))
                                            ccWindow.runCmd("brightnessctl set " + ccWindow.brightnessPct + "%")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Per-App PipeWire Audio Mixer (auto-shown when apps play audio)
                ColumnLayout {
                    visible: ccWindow.appStreams.length > 0
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "APP MIXER"
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1.2
                        font.family: Theme.fontFamily
                        color: Theme.fgMuted
                    }

                    Repeater {
                        model: ccWindow.appStreams
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 42
                            radius: 6
                            color: Theme.alpha(Theme.fg, 0.03)
                            border.color: Theme.glassBorder

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Text {
                                    text: (modelData.properties && modelData.properties["application.name"]) ? modelData.properties["application.name"] : (modelData.name || "App")
                                    font.pixelSize: 11
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                    Layout.preferredWidth: 100
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 6; radius: 3
                                    color: Theme.surfaceTertiary
                                    Rectangle {
                                        height: parent.height
                                        width: parent.width * Math.min(1.0, modelData.audio ? modelData.audio.volume : 0)
                                        radius: 3
                                        color: (modelData.audio && modelData.audio.muted) ? Theme.fgDark : Theme.red
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        onPressed: (m) => { if (modelData.audio) modelData.audio.volume = Math.max(0, Math.min(1.0, m.x / width)) }
                                        onPositionChanged: (m) => { if (pressed && modelData.audio) modelData.audio.volume = Math.max(0, Math.min(1.0, m.x / width)) }
                                    }
                                }

                                Text {
                                    text: modelData.audio ? Math.round(modelData.audio.volume * 100) + "%" : "0%"
                                    font.pixelSize: 10
                                    font.family: Theme.monoFont
                                    color: Theme.fgMuted
                                    Layout.preferredWidth: 32
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }

                // Live MPRIS Media Player Card with Album Art
                Rectangle {
                    visible: ccWindow.activePlayer !== null
                    Layout.fillWidth: true
                    implicitHeight: 96
                    radius: Theme.radiusSmall
                    color: Theme.alpha(Theme.fg, 0.04)
                    border.color: ccWindow.isPlaying ? Theme.accentGlow : Theme.glassBorder
                    border.width: 1
                    clip: true

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12

                        Rectangle {
                            width: 72; height: 72; radius: 8
                            color: Theme.surfaceTertiary
                            border.color: Theme.glassBorder
                            clip: true

                            Image {
                                id: artImg
                                anchors.fill: parent
                                source: (ccWindow.activePlayer && ccWindow.activePlayer.trackArtUrl) ? ccWindow.activePlayer.trackArtUrl : ""
                                fillMode: Image.PreserveAspectCrop
                                visible: source !== "" && status === Image.Ready
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !artImg.visible
                                text: "󰝚"
                                font.pixelSize: 28
                                font.family: Theme.monoFont
                                color: Theme.red
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: ccWindow.activePlayer ? (ccWindow.activePlayer.trackTitle || ccWindow.activePlayer.identity || "Media") : ""
                                font.pixelSize: 12
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: Theme.fg
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: ccWindow.activePlayer ? (ccWindow.activePlayer.trackArtist || ccWindow.activePlayer.identity || "") : ""
                                font.pixelSize: 10
                                font.family: Theme.fontFamily
                                color: Theme.fgMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 8
                                Layout.topMargin: 4

                                Rectangle {
                                    width: 28; height: 28; radius: 6
                                    color: Theme.alpha(Theme.fg, 0.06)
                                    Text { anchors.centerIn: parent; text: "󰒮"; font.pixelSize: 13; font.family: Theme.monoFont; color: Theme.fg }
                                    TapHandler { onTapped: if (ccWindow.activePlayer) ccWindow.activePlayer.previous() }
                                }
                                Rectangle {
                                    width: 32; height: 28; radius: 6
                                    color: Theme.red
                                    Text { anchors.centerIn: parent; text: ccWindow.isPlaying ? "󰏤" : "󰐊"; font.pixelSize: 14; font.family: Theme.monoFont; color: Theme.bg }
                                    TapHandler { onTapped: if (ccWindow.activePlayer) ccWindow.activePlayer.togglePlaying() }
                                }
                                Rectangle {
                                    width: 28; height: 28; radius: 6
                                    color: Theme.alpha(Theme.fg, 0.06)
                                    Text { anchors.centerIn: parent; text: "󰒭"; font.pixelSize: 13; font.family: Theme.monoFont; color: Theme.fg }
                                    TapHandler { onTapped: if (ccWindow.activePlayer) ccWindow.activePlayer.next() }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
