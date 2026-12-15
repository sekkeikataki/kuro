import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Master state properties
    property int mainVolume: 50
    property bool isMuted: false
    property string defaultSink: ""
    property string defaultSource: ""
    property int inputVolume: 50
    property bool inputMuted: false

    // EasyEffects integration properties
    property bool easyEffectsRunning: false
    property bool easyEffectsBypass: false
    property string easyEffectsPreset: ""

    // Equalizer properties
    property string activeEqPreset: "flat"
    // Equalizer Bands: 60Hz, 230Hz, 910Hz, 4kHz, 14kHz (-12 to +12 dB)
    property var eqBands: [0, 0, 0, 0, 0]

    readonly property var eqPresets: {
        "flat": [0, 0, 0, 0, 0],
        "bass": [8, 5, 1, 0, -2],
        "vocal": [-3, 0, 4, 6, 2],
        "electronic": [6, 3, -1, 4, 5],
        "rock": [5, 2, -2, 3, 6]
    }

    // List models for outputs, inputs, and active applications
    ListModel { id: sinksModel }
    ListModel { id: sourcesModel }
    ListModel { id: streamsModel }

    // Helper: format/clean raw device names into user-friendly names
    function cleanDeviceName(name) {
        var displayName = name;
        
        if (displayName.indexOf("easyeffects_sink") !== -1) {
            return "EasyEffects Processing (Output)";
        }
        if (displayName.indexOf("easyeffects_source") !== -1) {
            return "EasyEffects Processing (Input)";
        }
        
        // Remove common prefixes
        displayName = displayName.replace(/^alsa_output\./, "");
        displayName = displayName.replace(/^alsa_input\./, "");
        displayName = displayName.replace(/^usb-/, "");
        displayName = displayName.replace(/^pci-\d+_\d+_\d+\.\d+\./, "");
        
        // Add recognizable suffixes
        displayName = displayName.replace(/\.analog-stereo$/, " (Analog Stereo)");
        displayName = displayName.replace(/\.mono-fallback$/, " (Microphone)");
        displayName = displayName.replace(/\.monitor$/, " (Monitor)");
        displayName = displayName.replace(/\.hdmi-stereo$/, " (HDMI Output)");
        
        // Convert dividers to spaces
        displayName = displayName.replace(/[_-]/g, " ");
        
        // Title Case words
        var words = displayName.split(" ");
        for (var i = 0; i < words.length; i++) {
            if (words[i].length > 0) {
                var upper = words[i].toUpperCase();
                if (upper === "HDMI" || upper === "USB" || upper === "EQ" || upper === "PRO" || upper === "X" || upper === "PCI") {
                    words[i] = upper;
                } else {
                    words[i] = words[i].charAt(0).toUpperCase() + words[i].slice(1);
                }
            }
        }
        return words.join(" ");
    }

    // Helper: Map application names to appropriate Nerd Font icons
    function getAppIcon(appName) {
        var app = appName.toLowerCase();
        if (app.includes("firefox")) return "󰈹";
        if (app.includes("vivaldi") || app.includes("chrome") || app.includes("chromium") || app.includes("brave") || app.includes("opera") || app.includes("browser")) return "󰖟";
        if (app.includes("spotify")) return "󰓇";
        if (app.includes("discord")) return "󰙯";
        if (app.includes("steam")) return "󰓓";
        if (app.includes("vlc") || app.includes("mpv") || app.includes("player")) return "󰕼";
        if (app.includes("telegram")) return "󰍡";
        if (app.includes("slack")) return "󰒱";
        if (app.includes("easyeffects")) return "󰓃";
        if (app.includes("game") || app.includes("minecraft") || app.includes("lutris") || app.includes("retroarch") || app.includes("lunar")) return "󰊴";
        return "󰓃"; // Default audio stream fallback
    }

    // Helper: Parse raw pactl sink-inputs text in a robust way
    function parseSinkInputs(rawText) {
        var streams = [];
        var blocks = rawText.split(/^Sink Input #/m);
        for (var i = 0; i < blocks.length; i++) {
            var block = blocks[i].trim();
            if (block === "") continue;
            
            var lines = block.split("\n");
            var idLine = lines[0].trim();
            var id = parseInt(idLine);
            if (isNaN(id)) continue;
            
            var mute = "no";
            var volume = 100;
            var appName = "";
            
            for (var j = 1; j < lines.length; j++) {
                var line = lines[j].trim();
                
                if (line.indexOf("Mute:") === 0) {
                    mute = line.substring(5).trim();
                }
                else if (line.indexOf("Volume:") === 0) {
                    var volMatch = line.match(/\/ \s*(\d+)%\s*\//);
                    if (volMatch) {
                        volume = parseInt(volMatch[1]);
                    }
                }
                else if (line.indexOf("application.name =") === 0) {
                    var nameMatch = line.match(/application.name = "([^"]+)"/);
                    if (nameMatch) {
                        appName = nameMatch[1];
                    }
                }
                else if (line.indexOf("node.name =") === 0 && appName === "") {
                    var nodeMatch = line.match(/node.name = "([^"]+)"/);
                    if (nodeMatch) {
                        appName = nodeMatch[1];
                    }
                }
            }
            
            if (appName === "") {
                appName = "Unknown Application";
            }
            
            streams.push({
                "id": id,
                "app": appName,
                "volume": volume,
                "mute": mute,
                "icon": getAppIcon(appName)
            });
        }
        return streams;
    }

    // --- Audio State Getters ---

    // 1. Get Master Output Volume & Mute
    Process {
        id: outputVolumeGetter
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var match = text.match(/Volume:\s*([\d\.]+)(\s*\[MUTED\])?/)
                if (match) {
                    root.mainVolume = Math.round(parseFloat(match[1]) * 100)
                    root.isMuted = !!match[2]
                }
            }
        }
    }

    // 2. Get Master Input Volume & Mute
    Process {
        id: inputVolumeGetter
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var match = text.match(/Volume:\s*([\d\.]+)(\s*\[MUTED\])?/)
                if (match) {
                    root.inputVolume = Math.round(parseFloat(match[1]) * 100)
                    root.inputMuted = !!match[2]
                }
            }
        }
    }

    // 3. Get Default Output Sink Name
    Process {
        id: defaultSinkGetter
        command: ["pactl", "get-default-sink"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.defaultSink = text.trim()
            }
        }
    }

    // 4. Get Default Input Source Name
    Process {
        id: defaultSourceGetter
        command: ["pactl", "get-default-source"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.defaultSource = text.trim()
            }
        }
    }

    // 5. Get Connect Output Sinks (Speakers/HDMI)
    Process {
        id: sinksGetter
        command: ["pactl", "list", "short", "sinks"]
        stdout: StdioCollector {
            onStreamFinished: {
                sinksModel.clear()
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim()
                    if (line === "") continue
                    var parts = line.split(/\s+/)
                    if (parts.length >= 2) {
                        var name = parts[1]
                        sinksModel.append({
                            "name": name,
                            "description": cleanDeviceName(name)
                        })
                    }
                }
            }
        }
    }

    // 6. Get Connected Input Sources (Microphones)
    Process {
        id: sourcesGetter
        command: ["pactl", "list", "short", "sources"]
        stdout: StdioCollector {
            onStreamFinished: {
                sourcesModel.clear()
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim()
                    if (line === "") continue
                    var parts = line.split(/\s+/)
                    if (parts.length >= 2) {
                        var name = parts[1]
                        // Filter out monitor loops for inputs to keep it clean and focus on microphones
                        if (name.indexOf(".monitor") !== -1) continue
                        sourcesModel.append({
                            "name": name,
                            "description": cleanDeviceName(name)
                        })
                    }
                }
            }
        }
    }

    // 7. Get Active App Audio Streams (Sink Inputs)
    Process {
        id: streamsGetter
        command: ["pactl", "list", "sink-inputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                streamsModel.clear()
                try {
                    var cleanText = text.trim()
                    if (cleanText !== "") {
                        var parsed = root.parseSinkInputs(cleanText)
                        for (var i = 0; i < parsed.length; i++) {
                            streamsModel.append(parsed[i])
                        }
                    }
                } catch(e) {
                    console.log("Error parsing streams list: " + e)
                }
            }
        }
    }

    // 8. EasyEffects Daemon Running Check
    Process {
        id: easyEffectsCheck
        command: ["pgrep", "-f", "easyeffects"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.easyEffectsRunning = (text.trim() !== "")
            }
        }
    }

    // 9. EasyEffects Preset & Bypass Check
    Process {
        id: easyEffectsBypassCheck
        command: ["sh", "-c", "easyeffects -b 3; echo '---'; easyeffects -s"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                if (lines.length >= 1) {
                    var val = lines[0].trim()
                    root.easyEffectsBypass = (val === "1")
                }
                
                var outputPreset = ""
                for (var i = 1; i < lines.length; i++) {
                    var line = lines[i].trim()
                    if (line.indexOf("output:") === 0) {
                        outputPreset = line.substring(7).trim()
                    }
                }
                root.easyEffectsPreset = outputPreset !== "" ? outputPreset : "None"
            }
        }
    }

    // --- Action Setters (Dedicated Processes) ---

    Process { id: defaultSinkSetter }
    Process { id: defaultSourceSetter }
    Process { id: masterSinkVolSetter }
    Process { id: masterSourceVolSetter }
    Process { id: masterSinkMuteSetter }
    Process { id: masterSourceMuteSetter }
    Process { id: appVolSetter }
    Process { id: appMuteSetter }
    Process { id: eqApplier }
    Process { id: easyeffectsBypassSetter; command: ["easyeffects", "--bypass-toggle"] }
    Process { id: easyeffectsLauncher; command: ["easyeffects", "--service-mode"] }

    function changeDefaultSink(sinkName) {
        defaultSinkSetter.running = false
        defaultSinkSetter.command = ["pactl", "set-default-sink", sinkName]
        defaultSinkSetter.running = true
        refreshTimer.restart()
    }

    function changeDefaultSource(sourceName) {
        defaultSourceSetter.running = false
        defaultSourceSetter.command = ["pactl", "set-default-source", sourceName]
        defaultSourceSetter.running = true
        refreshTimer.restart()
    }

    function setOutputVolume(val) {
        root.mainVolume = val
        masterSinkVolSetter.running = false
        masterSinkVolSetter.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", val + "%"]
        masterSinkVolSetter.running = true
    }

    function toggleOutputMute() {
        masterSinkMuteSetter.running = false
        masterSinkMuteSetter.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]
        masterSinkMuteSetter.running = true
        refreshTimer.restart()
    }

    function setInputVolume(val) {
        root.inputVolume = val
        masterSourceVolSetter.running = false
        masterSourceVolSetter.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", val + "%"]
        masterSourceVolSetter.running = true
    }

    function toggleInputMute() {
        masterSourceMuteSetter.running = false
        masterSourceMuteSetter.command = ["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]
        masterSourceMuteSetter.running = true
        refreshTimer.restart()
    }

    function setAppVolume(appId, pct) {
        appVolSetter.running = false
        appVolSetter.command = ["pactl", "set-sink-input-volume", appId.toString(), pct + "%"]
        appVolSetter.running = true
    }

    function toggleAppMute(appId) {
        appMuteSetter.running = false
        appMuteSetter.command = ["pactl", "set-sink-input-mute", appId.toString(), "toggle"]
        appMuteSetter.running = true
        refreshTimer.restart()
    }

    function toggleEasyEffectsBypass() {
        easyeffectsBypassSetter.running = false
        easyeffectsBypassSetter.running = true
        refreshTimer.restart()
    }

    function launchEasyEffects() {
        easyeffectsLauncher.running = false
        easyeffectsLauncher.running = true
        refreshTimer.restart()
    }

    function applyEqualizer() {
        eqApplier.running = false
        eqApplier.command = [
            "/home/sekkei/.config/quickshell/scripts/apply_eq.py",
            root.eqBands[0].toString(),
            root.eqBands[1].toString(),
            root.eqBands[2].toString(),
            root.eqBands[3].toString(),
            root.eqBands[4].toString()
        ]
        eqApplier.running = true
        refreshTimer.restart()
    }

    function selectPreset(presetName) {
        root.activeEqPreset = presetName
        var values = eqPresets[presetName]
        for (var i = 0; i < 5; i++) {
            eqBands[i] = values[i]
        }
        eqBandsChanged()
        applyEqualizer()
    }

    function updateAudioData() {
        outputVolumeGetter.running = false; outputVolumeGetter.running = true
        inputVolumeGetter.running = false; inputVolumeGetter.running = true
        defaultSinkGetter.running = false; defaultSinkGetter.running = true
        defaultSourceGetter.running = false; defaultSourceGetter.running = true
        sinksGetter.running = false; sinksGetter.running = true
        sourcesGetter.running = false; sourcesGetter.running = true
        streamsGetter.running = false; streamsGetter.running = true
        easyEffectsCheck.running = false; easyEffectsCheck.running = true
        easyEffectsBypassCheck.running = false; easyEffectsBypassCheck.running = true
    }

    // Action delay refresh timer
    Timer {
        id: refreshTimer
        interval: 150
        repeat: false
        onTriggered: root.updateAudioData()
    }

    // Standard poller to catch external volume changes or new stream creations
    Timer {
        interval: 2000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: root.updateAudioData()
    }

    Flickable {
        id: pageFlickable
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

            // HEADER TITLE PANEL
            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                
                Rectangle {
                    width: 44; height: 44; radius: 22
                    color: Theme.redBg
                    border.color: Theme.red
                    border.width: 1
                    
                    Text {
                        anchors.centerIn: parent
                        text: "󰕾"
                        font.pixelSize: 20
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }
                }
                
                ColumnLayout {
                    spacing: 2
                    Text {
                        text: "Advanced Audio Control Center"
                        font.pixelSize: 18; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily
                    }
                    Text {
                        text: "Configure physical audio interfaces, balance individual stream volumes, and tune system effects processing"
                        font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily
                    }
                }
            }

            // SNAPPY MASTER VOLUME SLIDERS
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                
                // Output Master Volume Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 96; radius: 12
                    color: Theme.bgSecondary; border.color: Theme.border; border.width: 1
                    
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 16
                        
                        Rectangle {
                            width: 44; height: 44; radius: 22
                            color: root.isMuted ? Theme.bgTertiary : Theme.redBg
                            border.color: root.isMuted ? Theme.border : Theme.red
                            border.width: 1
                            
                            Behavior on color { ColorAnimation { duration: 120 } }
                            
                            Text {
                                anchors.centerIn: parent
                                text: root.isMuted ? "󰝟" : "󰕾"
                                font.pixelSize: 18; color: root.isMuted ? Theme.fgDark : Theme.red; font.family: Theme.fontFamily
                            }
                            
                            TapHandler { onTapped: root.toggleOutputMute() }
                        }
                        
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 6
                            
                            RowLayout {
                                Text { text: "Main Speaker / Output"; font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.mainVolume + "%"; font.pixelSize: 12; color: Theme.fg; font.family: Theme.fontFamily; font.bold: true }
                            }
                            
                            Rectangle {
                                id: outSliderTrack
                                Layout.fillWidth: true; height: 8; radius: 4
                                color: Theme.bgTertiary
                                
                                Rectangle {
                                    height: parent.height
                                    width: Math.max(0, Math.min(outSliderTrack.width, (root.mainVolume / 100) * outSliderTrack.width))
                                    color: root.isMuted ? Theme.fgDark : Theme.red; radius: 4
                                }
                                
                                MouseArea {
                                    anchors.fill: parent
                                    onPositionChanged: {
                                        var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                        root.setOutputVolume(pct)
                                    }
                                    onPressed: {
                                        var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                        root.setOutputVolume(pct)
                                    }
                                }
                            }
                        }
                    }
                }
                
                // Input Master Volume Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 96; radius: 12
                    color: Theme.bgSecondary; border.color: Theme.border; border.width: 1
                    
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 16
                        
                        Rectangle {
                            width: 44; height: 44; radius: 22
                            color: root.inputMuted ? Theme.bgTertiary : Theme.redBg
                            border.color: root.inputMuted ? Theme.border : Theme.red
                            border.width: 1
                            
                            Behavior on color { ColorAnimation { duration: 120 } }
                            
                            Text {
                                anchors.centerIn: parent
                                text: root.inputMuted ? "󰍬" : "󰍮"
                                font.pixelSize: 18; color: root.inputMuted ? Theme.fgDark : Theme.red; font.family: Theme.fontFamily
                            }
                            
                            TapHandler { onTapped: root.toggleInputMute() }
                        }
                        
                        ColumnLayout {
                            Layout.fillWidth: true; spacing: 6
                            
                            RowLayout {
                                Text { text: "Microphone / Input"; font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.inputVolume + "%"; font.pixelSize: 12; color: Theme.fg; font.family: Theme.fontFamily; font.bold: true }
                            }
                            
                            Rectangle {
                                id: inSliderTrack
                                Layout.fillWidth: true; height: 8; radius: 4
                                color: Theme.bgTertiary
                                
                                Rectangle {
                                    height: parent.height
                                    width: Math.max(0, Math.min(inSliderTrack.width, (root.inputVolume / 100) * inSliderTrack.width))
                                    color: root.inputMuted ? Theme.fgDark : Theme.red; radius: 4
                                }
                                
                                MouseArea {
                                    anchors.fill: parent
                                    onPositionChanged: {
                                        var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                        root.setInputVolume(pct)
                                    }
                                    onPressed: {
                                        var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                        root.setInputVolume(pct)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // EASYEFFECTS INTEGRATION SHORTCUT CARD
            Rectangle {
                Layout.fillWidth: true
                height: 76; radius: 12
                color: Theme.bgSecondary; border.color: root.easyEffectsRunning ? (root.easyEffectsBypass ? Theme.border : Theme.red) : Theme.border; border.width: 1
                
                Behavior on border.color { ColorAnimation { duration: 150 } }
                
                RowLayout {
                    anchors.fill: parent; anchors.margins: 16; spacing: 16
                    
                    Rectangle {
                        width: 38; height: 38; radius: 19
                        color: root.easyEffectsRunning ? (root.easyEffectsBypass ? Theme.bgTertiary : Theme.redBg) : Theme.bgTertiary
                        border.color: root.easyEffectsRunning ? (root.easyEffectsBypass ? Theme.fgDark : Theme.red) : Theme.border
                        border.width: 1
                        
                        Text {
                            anchors.centerIn: parent
                            text: "󰓃"
                            font.pixelSize: 18
                            color: root.easyEffectsRunning ? (root.easyEffectsBypass ? Theme.fgMuted : Theme.red) : Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }
                    
                    ColumnLayout {
                        spacing: 2
                        RowLayout {
                            spacing: 8
                            Text {
                                text: "EasyEffects Engine Status"
                                font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily
                            }
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                color: root.easyEffectsRunning ? (root.easyEffectsBypass ? Theme.yellow : Theme.green) : Theme.fgDark
                            }
                            Text {
                                text: root.easyEffectsRunning ? (root.easyEffectsBypass ? "BYPASSED" : "ACTIVE") : "OFFLINE"
                                font.pixelSize: 8; font.bold: true; color: root.easyEffectsRunning ? (root.easyEffectsBypass ? Theme.yellow : Theme.green) : Theme.fgDark; font.family: Theme.fontFamily
                            }
                        }
                        Text {
                            text: root.easyEffectsRunning ? "Loaded DSP Preset: " + root.easyEffectsPreset : "Background system sound processing service is offline."
                            font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily
                        }
                    }
                    
                    Item { Layout.fillWidth: true }
                    
                    // Toggle Bypass / Launch Button
                    Rectangle {
                        width: 136; height: 32; radius: 6
                        color: btnHover.hovered ? Theme.redBg : Theme.bgTertiary
                        border.color: btnHover.hovered ? Theme.red : Theme.border
                        border.width: 1
                        visible: root.easyEffectsRunning
                        
                        Behavior on color { ColorAnimation { duration: 100 } }
                        
                        Text {
                            anchors.centerIn: parent
                            text: root.easyEffectsBypass ? "Enable Sound DSP" : "Bypass Effects"
                            font.pixelSize: 10; font.bold: true; color: btnHover.hovered ? Theme.red : Theme.fg; font.family: Theme.fontFamily
                        }
                        
                        HoverHandler { id: btnHover }
                        TapHandler {
                            onTapped: root.toggleEasyEffectsBypass()
                        }
                    }
                    
                    Rectangle {
                        width: 136; height: 32; radius: 6
                        color: startHover.hovered ? Theme.redBg : Theme.bgTertiary
                        border.color: startHover.hovered ? Theme.red : Theme.border
                        border.width: 1
                        visible: !root.easyEffectsRunning
                        
                        Behavior on color { ColorAnimation { duration: 100 } }
                        
                        Text {
                            anchors.centerIn: parent
                            text: "Launch Daemon"
                            font.pixelSize: 10; font.bold: true; color: startHover.hovered ? Theme.red : Theme.fg; font.family: Theme.fontFamily
                        }
                        
                        HoverHandler { id: startHover }
                        TapHandler {
                            onTapped: root.launchEasyEffects()
                        }
                    }
                }
            }

            // INPUT & OUTPUT DEVICE SELECTOR PANELS
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                
                // 1. Output Destinations
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    
                    Text {
                        text: "Output Destinations (Sinks)"
                        font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily; font.letterSpacing: 0.5
                    }
                    
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        
                        Repeater {
                            model: sinksModel
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 48; radius: 8
                                
                                readonly property bool isSelected: model.name === root.defaultSink
                                
                                color: isSelected ? Theme.redBg : (sinkHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                                border.color: isSelected ? Theme.red : Theme.border
                                border.width: 1
                                
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }
                                
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 12
                                    
                                    Rectangle {
                                        width: 14; height: 14; radius: 7
                                        border.color: isSelected ? Theme.red : Theme.fgMuted
                                        border.width: 1.5
                                        color: "transparent"
                                        
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 8; height: 8; radius: 4
                                            color: Theme.red
                                            visible: isSelected
                                        }
                                    }
                                    
                                    ColumnLayout {
                                        spacing: 1
                                        Layout.fillWidth: true
                                        Text {
                                            text: model.description || "Output Sink"
                                            font.pixelSize: 11; font.bold: isSelected; color: Theme.fg; font.family: Theme.fontFamily; elide: Text.ElideRight
                                        }
                                        Text {
                                            text: model.name
                                            font.pixelSize: 8; color: Theme.fgDark; font.family: Theme.fontFamily; elide: Text.ElideRight
                                        }
                                    }
                                }
                                
                                HoverHandler { id: sinkHover }
                                TapHandler {
                                    onTapped: root.changeDefaultSink(model.name)
                                }
                            }
                        }
                    }
                }
                
                // 2. Input Sources
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    
                    Text {
                        text: "Input Sources (Microphones)"
                        font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily; font.letterSpacing: 0.5
                    }
                    
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        
                        Repeater {
                            model: sourcesModel
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 48; radius: 8
                                
                                readonly property bool isSelected: model.name === root.defaultSource
                                
                                color: isSelected ? Theme.redBg : (srcHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                                border.color: isSelected ? Theme.red : Theme.border
                                border.width: 1
                                
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on border.color { ColorAnimation { duration: 120 } }
                                
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 12
                                    
                                    Rectangle {
                                        width: 14; height: 14; radius: 7
                                        border.color: isSelected ? Theme.red : Theme.fgMuted
                                        border.width: 1.5
                                        color: "transparent"
                                        
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 8; height: 8; radius: 4
                                            color: Theme.red
                                            visible: isSelected
                                        }
                                    }
                                    
                                    ColumnLayout {
                                        spacing: 1
                                        Layout.fillWidth: true
                                        Text {
                                            text: model.description || "Input Source"
                                            font.pixelSize: 11; font.bold: isSelected; color: Theme.fg; font.family: Theme.fontFamily; elide: Text.ElideRight
                                        }
                                        Text {
                                            text: model.name
                                            font.pixelSize: 8; color: Theme.fgDark; font.family: Theme.fontFamily; elide: Text.ElideRight
                                        }
                                    }
                                }
                                
                                HoverHandler { id: srcHover }
                                TapHandler {
                                    onTapped: root.changeDefaultSource(model.name)
                                }
                            }
                        }
                    }
                }
            }

            // 5-BAND GRAPHIC EQUALIZER CARD
            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                
                Text {
                    text: "5-Band Graphic Equalizer"
                    font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily; font.letterSpacing: 0.5
                }
                
                Rectangle {
                    Layout.fillWidth: true
                    height: 220; radius: 12
                    color: Theme.bgSecondary; border.color: Theme.border; border.width: 1
                    
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 12
                        
                        // Preset Pills
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            
                            Repeater {
                                model: ["flat", "bass", "vocal", "electronic", "rock"]
                                delegate: Rectangle {
                                    Layout.fillWidth: true; height: 26; radius: 6
                                    
                                    readonly property bool isActive: modelData === root.activeEqPreset
                                    
                                    color: isActive ? Theme.red : (presetHover.hovered ? Theme.bgTertiary : Theme.bg)
                                    border.color: isActive ? Theme.red : Theme.border
                                    border.width: 1
                                    
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.toUpperCase()
                                        font.pixelSize: 9; font.bold: true; font.family: Theme.fontFamily
                                        color: isActive ? Theme.bg : Theme.fgMuted
                                    }
                                    
                                    HoverHandler { id: presetHover }
                                    TapHandler {
                                        onTapped: root.selectPreset(modelData)
                                    }
                                }
                            }
                        }
                        
                        // Vertical Bands Sliders
                        RowLayout {
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 20
                            
                            Repeater {
                                model: ["60Hz", "230Hz", "910Hz", "4kHz", "14kHz"]
                                delegate: Item {
                                    Layout.fillWidth: true; Layout.fillHeight: true
                                    
                                    readonly property int bandIndex: index
                                    readonly property real dbValue: root.eqBands[bandIndex]
                                    
                                    ColumnLayout {
                                        anchors.fill: parent; spacing: 4
                                        
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: (dbValue >= 0 ? "+" : "") + dbValue + " dB"
                                            font.pixelSize: 8; color: dbValue !== 0 ? Theme.red : Theme.fgDark; font.bold: dbValue !== 0; font.family: Theme.fontFamily
                                        }
                                        
                                        Rectangle {
                                            id: eqTrack
                                            Layout.fillWidth: true; Layout.fillHeight: true; radius: 3
                                            Layout.preferredWidth: 6; color: Theme.bg
                                            
                                            Rectangle {
                                                id: handleItem
                                                x: (parent.width - width) / 2
                                                width: 12; height: 12; radius: 6
                                                color: eqDrag.pressed ? Theme.red : Theme.fgMuted
                                                
                                                property real dbRatio: (12 - dbValue) / 24
                                                y: dbRatio * (eqTrack.height - height)
                                                
                                                Behavior on y {
                                                    id: yAnim
                                                    NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
                                                }
                                            }
                                            
                                            MouseArea {
                                                id: eqDrag
                                                anchors.fill: parent
                                                onPositionChanged: {
                                                    yAnim.enabled = false
                                                    var boundedY = Math.max(0, Math.min(mouse.y, height))
                                                    var ratio = boundedY / height
                                                    var calculatedDb = Math.round(12 - ratio * 24)
                                                    
                                                    root.eqBands[bandIndex] = calculatedDb
                                                    root.eqBandsChanged()
                                                    root.activeEqPreset = "custom"
                                                    yAnim.enabled = true
                                                }
                                                onReleased: {
                                                    root.applyEqualizer()
                                                }
                                            }
                                        }
                                        
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData; font.pixelSize: 9; color: Theme.fg; font.family: Theme.fontFamily; font.bold: true
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // PER-APPLICATION VOLUME MIXER CARD
            ColumnLayout {
                Layout.fillWidth: true; spacing: 8
                
                Text {
                    text: "Application Volume Mixer"
                    font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily; font.letterSpacing: 0.5
                }
                
                ColumnLayout {
                    Layout.fillWidth: true; spacing: 6
                    
                    // Empty placeholder
                    Rectangle {
                        Layout.fillWidth: true; height: 52; radius: 10
                        color: Theme.bgSecondary; border.color: Theme.border; border.width: 1
                        visible: streamsModel.count === 0
                        
                        Text {
                            anchors.centerIn: parent
                            text: "No active application audio streams playing"
                            font.pixelSize: 11; font.italic: true; color: Theme.fgDark; font.family: Theme.fontFamily
                        }
                    }
                    
                    Repeater {
                        model: streamsModel
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 64; radius: 10
                            color: Theme.bgSecondary; border.color: Theme.border; border.width: 1
                            
                            readonly property bool appMuted: model.mute === "yes"
                            
                            RowLayout {
                                anchors.fill: parent; anchors.margins: 14; spacing: 14
                                
                                // Dynamic App Icon badge
                                Rectangle {
                                    width: 36; height: 36; radius: 8
                                    color: appMuted ? Theme.bgTertiary : Theme.redBg
                                    border.color: appMuted ? Theme.border : Theme.red
                                    border.width: 1
                                    
                                    Text {
                                        anchors.centerIn: parent
                                        text: model.icon || "󰓃"
                                        font.pixelSize: 18
                                        color: appMuted ? Theme.fgDark : Theme.red
                                        font.family: Theme.fontFamily
                                    }
                                }
                                
                                // Individual Mute Toggle
                                Rectangle {
                                    width: 28; height: 28; radius: 14
                                    color: appMuted ? Theme.bgSecondary : Theme.redBg
                                    border.color: appMuted ? Theme.border : Theme.red
                                    border.width: 1
                                    
                                    Text {
                                        anchors.centerIn: parent
                                        text: appMuted ? "󰝟" : "󰕾"
                                        font.pixelSize: 12; color: appMuted ? Theme.fgDark : Theme.red; font.family: Theme.fontFamily
                                    }
                                    
                                    TapHandler {
                                        onTapped: root.toggleAppMute(model.id)
                                    }
                                }
                                
                                ColumnLayout {
                                    Layout.fillWidth: true; spacing: 4
                                    
                                    RowLayout {
                                        Text {
                                            text: model.app || "Application Stream"
                                            font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true
                                        }
                                        Text {
                                            text: model.volume + "%"
                                            font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily
                                        }
                                    }
                                    
                                    // Individual Interactive App Slider
                                    Rectangle {
                                        id: appSliderTrack
                                        Layout.fillWidth: true; height: 6; radius: 3
                                        color: Theme.bgTertiary
                                        
                                        Rectangle {
                                            height: parent.height
                                            width: (model.volume / 100) * parent.width
                                            color: appMuted ? Theme.fgDark : Theme.red; radius: 3
                                        }
                                        
                                        MouseArea {
                                            anchors.fill: parent
                                            onPositionChanged: {
                                                var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                                model.volume = pct
                                                root.setAppVolume(model.id, pct)
                                            }
                                            onPressed: {
                                                var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                                model.volume = pct
                                                root.setAppVolume(model.id, pct)
                                            }
                                        }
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

    // Unified Smooth Scrollbar
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }
}
