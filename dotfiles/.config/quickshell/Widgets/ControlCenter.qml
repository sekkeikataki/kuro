import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: ccWindow
    
    // Position at top-right, just below the 44px top bar
    anchors {
        right: true
        top: true
    }
    margins {
        top: 48
        right: 12
    }
    implicitWidth: 360
    implicitHeight: 520
    
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    
    visible: ShellState.controlCenterVisible
    color: "transparent"
    
    // Volume & Brightness reading properties
    property int volumeLevel: 50
    property int brightnessLevel: 50
    
    // Media properties
    property string mediaTitle: "No Media Playing"
    property string mediaArtist: "Unknown Artist"
    property bool mediaPlaying: false
    
    // Toggles state
    property bool wifiEnabled: true
    property bool bluetoothEnabled: true
    property bool nightLightEnabled: false
    readonly property bool dndEnabled: ShellState.dndEnabled
    
    // Update volume, brightness, media stats when CC becomes visible
    onVisibleChanged: {
        if (visible) {
            updateVolume()
            updateBrightness()
            updateMedia()
        }
    }

    property Process volumeQuery: Process {
        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]
        stdout: StdioCollector {
            onStreamFinished: {
                var match = text.match(/Volume:\s*([\d\.]+)/)
                if (match && match[1]) {
                    volumeLevel = Math.round(parseFloat(match[1]) * 100)
                }
            }
        }
    }

    property Process brightnessQuery: Process {
        command: ["ddcutil", "getvcp", "10", "--terse"]
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = text.trim().split(" ")
                if (parts.length >= 4) {
                    brightnessLevel = parseInt(parts[3])
                }
            }
        }
    }

    property Process mediaTitleQuery: Process {
        command: ["playerctl", "metadata", "title"]
        stdout: StdioCollector {
            onStreamFinished: {
                mediaTitle = text.trim()
            }
        }
    }

    property Process mediaArtistQuery: Process {
        command: ["playerctl", "metadata", "artist"]
        stdout: StdioCollector {
            onStreamFinished: {
                mediaArtist = text.trim()
            }
        }
    }

    property Process mediaStatusQuery: Process {
        command: ["playerctl", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                mediaPlaying = text.trim() === "Playing"
            }
        }
    }
    
    property Process nightLightController: Process {}
    property Process volumeSetter: Process {}
    property Process brightnessSetter: Process {}
    property Process mediaController: Process {}

    // Helper to query volume
    function updateVolume() {
        volumeQuery.running = false
        volumeQuery.running = true
    }
    
    Timer {
        id: volumeDebounce
        interval: 50
        repeat: false
        onTriggered: {
            volumeSetter.running = false
            volumeSetter.command = ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", volumeLevel + "%"]
            volumeSetter.running = true
        }
    }

    // Helper to set volume
    function setVolume(pct) {
        volumeLevel = pct
        volumeDebounce.restart()
    }
    
    // Helper to query brightness
    function updateBrightness() {
        brightnessQuery.running = false
        brightnessQuery.running = true
    }
    
    // Helper to set brightness
    function setBrightness(pct) {
        brightnessLevel = pct
        brightnessDebounce.restart()
    }
    
    Timer {
        id: brightnessDebounce
        interval: 200
        repeat: false
        onTriggered: {
            brightnessSetter.running = false
            brightnessSetter.command = ["ddcutil", "setvcp", "10", brightnessLevel.toString()]
            brightnessSetter.running = true
        }
    }
    
    // Helper to query media stats
    function updateMedia() {
        mediaTitleQuery.running = false
        mediaTitleQuery.running = true
        mediaArtistQuery.running = false
        mediaArtistQuery.running = true
        mediaStatusQuery.running = false
        mediaStatusQuery.running = true
    }
    
    // Helper to control media
    function controlMedia(action) {
        mediaController.running = false
        mediaController.command = ["playerctl", action]
        mediaController.running = true
        // Delay update slightly for state change
        mediaTimer.restart()
    }
    
    Timer {
        id: mediaTimer
        interval: 300
        onTriggered: updateMedia()
    }
    
    // Main CC Panel
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        radius: 12
        border.color: Theme.red
        border.width: 1
        clip: true
        
        // Header
        Rectangle {
            id: header
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 48
            color: "transparent"
            
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "CONTROL CENTER"
                font.pixelSize: 13
                font.bold: true
                font.family: "Outfit"
                color: Theme.red
            }
            
            Text {
                id: settingsBtn
                anchors.right: closeBtn.left
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "󰒓"
                font.pixelSize: 16
                font.family: "Outfit"
                color: Theme.fgMuted
                
                TapHandler {
                    onTapped: {
                        ShellState.settingsVisible = !ShellState.settingsVisible
                        ShellState.controlCenterVisible = false
                    }
                }
            }

            Text {
                id: closeBtn
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                text: "󰅖"
                font.pixelSize: 16
                font.family: "Outfit"
                color: Theme.fgMuted
                
                TapHandler {
                    onTapped: ShellState.controlCenterVisible = false
                }
            }
            
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                height: 1
                color: Theme.border
            }
        }
        
        // Scrollable widgets layout
        ColumnLayout {
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 16
            spacing: 16
            
            // GRID TOGGLES
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 10
                columnSpacing: 10
                
                // Wifi
                Rectangle {
                    Layout.fillWidth: true
                    height: 54
                    radius: 8
                    color: wifiEnabled ? Theme.redBg : Theme.bgSecondary
                    border.color: wifiEnabled ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Text { text: "󰖩"; font.pixelSize: 18; color: wifiEnabled ? Theme.fg : Theme.fgMuted; font.family: "Outfit" }
                        Column {
                            Layout.fillWidth: true
                            Text { text: "Wi-Fi"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                            Text { text: wifiEnabled ? "Connected" : "Disconnected"; font.pixelSize: 9; color: Theme.fgMuted; font.family: "Outfit" }
                        }
                    }
                    TapHandler { onTapped: wifiEnabled = !wifiEnabled }
                }
                
                // Bluetooth
                Rectangle {
                    Layout.fillWidth: true
                    height: 54
                    radius: 8
                    color: bluetoothEnabled ? Theme.redBg : Theme.bgSecondary
                    border.color: bluetoothEnabled ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Text { text: "󰂯"; font.pixelSize: 18; color: bluetoothEnabled ? Theme.fg : Theme.fgMuted; font.family: "Outfit" }
                        Column {
                            Layout.fillWidth: true
                            Text { text: "Bluetooth"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                            Text { text: bluetoothEnabled ? "Active" : "Disabled"; font.pixelSize: 9; color: Theme.fgMuted; font.family: "Outfit" }
                        }
                    }
                    TapHandler { onTapped: bluetoothEnabled = !bluetoothEnabled }
                }
                
                // Night Light
                Rectangle {
                    Layout.fillWidth: true
                    height: 54
                    radius: 8
                    color: nightLightEnabled ? Theme.redBg : Theme.bgSecondary
                    border.color: nightLightEnabled ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Text { text: "󰖔"; font.pixelSize: 18; color: nightLightEnabled ? Theme.fg : Theme.fgMuted; font.family: "Outfit" }
                        Column {
                            Layout.fillWidth: true
                            Text { text: "Night Light"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                            Text { text: nightLightEnabled ? "Enabled" : "Disabled"; font.pixelSize: 9; color: Theme.fgMuted; font.family: "Outfit" }
                        }
                    }
                    TapHandler {
                        onTapped: {
                            nightLightEnabled = !nightLightEnabled
                            nightLightController.running = false
                            nightLightController.command = nightLightEnabled ? ["gammastep", "-O", "4500"] : ["pkill", "gammastep"]
                            nightLightController.running = true
                        }
                    }
                }
                
                // DND (Do Not Disturb)
                Rectangle {
                    Layout.fillWidth: true
                    height: 54
                    radius: 8
                    color: dndEnabled ? Theme.redBg : Theme.bgSecondary
                    border.color: dndEnabled ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        Text { text: "󰂚"; font.pixelSize: 18; color: dndEnabled ? Theme.fg : Theme.fgMuted; font.family: "Outfit" }
                        Column {
                            Layout.fillWidth: true
                            Text { text: "DND"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                            Text { text: dndEnabled ? "Silent" : "Notify"; font.pixelSize: 9; color: Theme.fgMuted; font.family: "Outfit" }
                        }
                    }
                    TapHandler { onTapped: ShellState.dndEnabled = !ShellState.dndEnabled }
                }
            }
            
            // SLIDER CONTROLS
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                
                // Volume Slider Widget
                ColumnLayout {
                    spacing: 4
                    RowLayout {
                        Text { text: "󰕾"; font.pixelSize: 14; color: Theme.red; font.family: "Outfit" }
                        Text { text: "Volume"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                        Item { Layout.fillWidth: true }
                        Text { text: volumeLevel + "%"; font.pixelSize: 10; color: Theme.fgMuted; font.family: "Outfit" }
                    }
                    
                    // Customizable slider bar
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Theme.bgSecondary
                        
                        Rectangle {
                            height: parent.height
                            width: (volumeLevel / 100) * parent.width
                            color: Theme.red
                            radius: 3
                        }
                        
                        MouseArea {
                            anchors.fill: parent
                            onPositionChanged: {
                                var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                setVolume(pct)
                            }
                            onPressed: {
                                var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                setVolume(pct)
                            }
                        }
                    }
                }
                
                // Brightness Slider Widget
                ColumnLayout {
                    spacing: 4
                    RowLayout {
                        Text { text: "󰃠"; font.pixelSize: 14; color: Theme.red; font.family: "Outfit" }
                        Text { text: "Brightness"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: "Outfit" }
                        Item { Layout.fillWidth: true }
                        Text { text: brightnessLevel + "%"; font.pixelSize: 10; color: Theme.fgMuted; font.family: "Outfit" }
                    }
                    
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 3
                        color: Theme.bgSecondary
                        
                        Rectangle {
                            height: parent.height
                            width: (brightnessLevel / 100) * parent.width
                            color: Theme.red
                            radius: 3
                        }
                        
                        MouseArea {
                            anchors.fill: parent
                            onPositionChanged: {
                                var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                setBrightness(pct)
                            }
                            onPressed: {
                                var pct = Math.max(0, Math.min(100, Math.round((mouse.x / width) * 100)))
                                setBrightness(pct)
                            }
                        }
                    }
                }
            }
            
            // MEDIA PLAYER WIDGET
            Rectangle {
                Layout.fillWidth: true
                height: 100
                radius: 8
                color: Theme.bgSecondary
                border.color: Theme.border
                border.width: 1
                
                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12
                    
                    // Album placeholder / glyph
                    Rectangle {
                        width: 56
                        height: 56
                        radius: 6
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1
                        
                        Text {
                            anchors.centerIn: parent
                            text: "󰎆"
                            font.pixelSize: 22
                            color: Theme.red
                            font.family: "Outfit"
                        }
                    }
                    
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        
                        Text {
                            Layout.fillWidth: true
                            text: mediaTitle
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            elide: Text.ElideRight
                            font.family: "Outfit"
                        }
                        
                        Text {
                            Layout.fillWidth: true
                            text: mediaArtist
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            elide: Text.ElideRight
                            font.family: "Outfit"
                        }
                        
                        Item { implicitHeight: 4 }
                        
                        // Media Controls
                        Row {
                            spacing: 12
                            
                            // Prev
                            Text {
                                text: "󰒮"
                                font.pixelSize: 14; color: Theme.fg; font.family: "Outfit"
                                TapHandler { onTapped: controlMedia("previous") }
                            }
                            
                            // Play/Pause
                            Text {
                                text: mediaPlaying ? "󰏤" : "󰐊"
                                font.pixelSize: 15; color: Theme.red; font.family: "Outfit"
                                TapHandler { onTapped: controlMedia("play-pause") }
                            }
                            
                            // Next
                            Text {
                                text: "󰒭"
                                font.pixelSize: 14; color: Theme.fg; font.family: "Outfit"
                                TapHandler { onTapped: controlMedia("next") }
                            }
                        }
                    }
                }
            }
            
            // SYSTEM STATS BAR CHART / GRAPH
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: Theme.bgSecondary
                border.color: Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8
                    
                    Text {
                        text: "RESOURCE CONSUMPTION"
                        font.pixelSize: 9
                        font.bold: true
                        font.family: "Outfit"
                        color: Theme.fgMuted
                    }
                    
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 20
                        
                        // CPU Bar
                        ColumnLayout {
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            spacing: 4
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: Theme.bgTertiary
                                radius: 4
                                
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: (SystemStats.cpu / 100) * parent.height
                                    color: Theme.red
                                    radius: 4
                                    Behavior on height { NumberAnimation { duration: 200 } }
                                }
                            }
                            Text { text: "CPU"; font.pixelSize: 9; color: Theme.fg; Layout.alignment: Qt.AlignHCenter; font.family: "Outfit" }
                            Text { text: SystemStats.cpu + "%"; font.pixelSize: 9; font.bold: true; color: Theme.red; Layout.alignment: Qt.AlignHCenter; font.family: "Outfit" }
                        }
                        
                        // RAM Bar
                        ColumnLayout {
                            Layout.fillHeight: true
                            Layout.fillWidth: true
                            spacing: 4
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                color: Theme.bgTertiary
                                radius: 4
                                
                                Rectangle {
                                    anchors.bottom: parent.bottom
                                    width: parent.width
                                    height: (SystemStats.ram / 100) * parent.height
                                    color: Theme.red
                                    radius: 4
                                    Behavior on height { NumberAnimation { duration: 200 } }
                                }
                            }
                            Text { text: "RAM"; font.pixelSize: 9; color: Theme.fg; Layout.alignment: Qt.AlignHCenter; font.family: "Outfit" }
                            Text { text: SystemStats.ram + "%"; font.pixelSize: 9; font.bold: true; color: Theme.red; Layout.alignment: Qt.AlignHCenter; font.family: "Outfit" }
                        }
                    }
                }
            }
        }
    }
}
