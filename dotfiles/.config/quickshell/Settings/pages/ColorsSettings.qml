import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string wallpaperPath: ""
    property var palette: ["#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000", "#000000"]
    property color activeAccent: Theme.red
    property string mode: "auto" // Default to Auto Mode to showcase the gorgeous gallery!

    ListModel {
        id: wallpaperModel
    }

    // Process to scan wallpapers directory
    Process {
        id: wallpaperScanner
        command: ["sh", "-c", "find ~/Pictures/Wallpapers -maxdepth 1 -type f \\( -iname \"*.png\" -o -iname \"*.jpg\" -o -iname \"*.jpeg\" \\) -exec basename {} \\; | sort"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                wallpaperModel.clear()
                let lines = text.trim().split("\n");
                lines.forEach(line => {
                    if (line.trim() !== "") {
                        wallpaperModel.append({
                            fileName: line.trim(),
                            fullPath: "/home/sekkei/Pictures/Wallpapers/" + line.trim()
                        });
                    }
                });
            }
        }
    }

    // Load active wallpaper path on start from pywal cache
    Process {
        id: wallpaperPathLoader
        command: ["sh", "-c", "cat ~/.cache/wal/wal 2>/dev/null || echo ''"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    root.wallpaperPath = text.trim();
                }
            }
        }
    }

    // Load current palette from wal cache
    Process {
        id: walLoader
        command: ["sh", "-c", "cat ~/.cache/wal/colors.json 2>/dev/null || echo '{}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text)
                    if (data && data.colors) {
                        let newPalette = []
                        for (let i = 0; i < 16; i++) {
                            newPalette.push(data.colors["color" + i])
                        }
                        root.palette = newPalette
                    }
                } catch (e) {
                    console.log("Error parsing wal colors:", e)
                }
            }
        }
    }

    // Load current accent on start
    Process {
        id: themeLoader
        command: ["sh", "-c", "cat ~/.config/quickshell/theme.json 2>/dev/null || echo '{\"accent\":\"#ff3333\"}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text)
                    if (data && data.accent) {
                        root.activeAccent = data.accent
                        picker.setFromHex(data.accent)
                    }
                } catch (e) {
                    console.log("Error loading theme.json:", e)
                }
            }
        }
    }

    // Wallpaper switch tool utilizing awww-daemon
    Process {
        id: wallpaperSetter
    }

    // Colors setter to persist accent configurations
    Process {
        id: accentSetter
    }

    // Colors scheme generator from the wallpaper utilizing pywal
    Process {
        id: pywalRunner
        stdout: StdioCollector {
            onStreamFinished: {
                walLoader.running = false
                walLoader.running = true
            }
        }
    }

    function applyAccent(hex) {
        root.activeAccent = hex
        Theme.red = hex
        let hexStr = hex.toString().toUpperCase()
        // Single source of truth: Write to theme.json
        let json = JSON.stringify({ accent: hexStr })
        accentSetter.running = false
        accentSetter.command = ["sh", "-c", "echo '" + json + "' > ~/.config/quickshell/theme.json"]
        accentSetter.running = true
    }

    function runPywal() {
        if (root.wallpaperPath !== "") {
            pywalRunner.running = false
            pywalRunner.command = ["wal", "-i", root.wallpaperPath, "-n", "-t"]
            pywalRunner.running = true
        }
    }

    function setWallpaper(path) {
        // 1. Trigger high-end transition via awww-daemon
        wallpaperSetter.running = false;
        wallpaperSetter.command = ["awww", "img", "--transition-type", "random", path];
        wallpaperSetter.running = true;

        // 2. Trigger Pywal matching colors generation
        root.runPywal();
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
            anchors.topMargin: 40
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            spacing: 24

        Text { text: "Color Orchestrator"; font.pixelSize: 16; font.bold: true; color: Theme.fg; font.family: "Outfit" }

        // Mode Switcher
        RowLayout {
            spacing: 12
            Rectangle {
                width: 100; height: 32; radius: 16
                color: root.mode === "auto" ? Theme.redBg : Theme.bgTertiary
                border.color: root.mode === "auto" ? Theme.red : Theme.border
                Text { anchors.centerIn: parent; text: "AUTO"; color: root.mode === "auto" ? Theme.fg : Theme.fgMuted; font.pixelSize: 11; font.bold: true; font.family: "Outfit" }
                TapHandler { onTapped: root.mode = "auto" }
            }
            Rectangle {
                width: 100; height: 32; radius: 16
                color: root.mode === "manual" ? Theme.redBg : Theme.bgTertiary
                border.color: root.mode === "manual" ? Theme.red : Theme.border
                Text { anchors.centerIn: parent; text: "MANUAL"; color: root.mode === "manual" ? Theme.fg : Theme.fgMuted; font.pixelSize: 11; font.bold: true; font.family: "Outfit" }
                TapHandler { onTapped: root.mode = "manual" }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: root.mode === "auto" ? 0 : 1

            // AUTO MODE (Pywal Wallpapers Picker)
            ColumnLayout {
                spacing: 20
                
                // Active path row
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text { text: "Active Wallpaper Path"; font.pixelSize: 12; color: Theme.fgMuted; font.family: "Outfit" }
                    RowLayout {
                        spacing: 12
                        Rectangle {
                            Layout.fillWidth: true; height: 40; radius: 8
                            color: Theme.bgTertiary; border.color: Theme.border; border.width: 1
                            TextInput {
                                id: wallpaperInput
                                anchors.fill: parent; anchors.margins: 10
                                text: root.wallpaperPath
                                color: Theme.fg; font.pixelSize: 13; font.family: "Outfit"
                                onTextChanged: root.wallpaperPath = text
                            }
                        }
                        Rectangle {
                            width: 100; height: 40; radius: 8
                            color: Theme.redBg; border.color: Theme.red; border.width: 1
                            Text { anchors.centerIn: parent; text: "GENERATE"; color: Theme.fg; font.pixelSize: 11; font.bold: true; font.family: "Outfit" }
                            TapHandler { onTapped: root.runPywal() }
                        }
                    }
                }

                // Interactive Wallpapers Gallery
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text { text: "Desktop backgrounds (Click to Switch with transitions)"; font.pixelSize: 11; color: Theme.fgMuted; font.family: "Outfit" }
                    
                    Rectangle {
                        Layout.fillWidth: true
                        height: 90
                        color: "transparent"

                        ListView {
                            id: wallpaperList
                            anchors.fill: parent
                            orientation: ListView.Horizontal
                            model: wallpaperModel
                            spacing: 12
                            clip: true

                            delegate: Rectangle {
                                width: 130
                                height: 73 // 16:9 ratio
                                radius: 8
                                color: Theme.bgSecondary
                                border.color: root.wallpaperPath === model.fullPath ? Theme.red : Theme.border
                                border.width: root.wallpaperPath === model.fullPath ? 2 : 1
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: "file://" + model.fullPath
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true

                                    Rectangle {
                                        anchors.fill: parent
                                        color: "black"
                                        opacity: thumbMouse.pressed ? 0.3 : (thumbMouse.containsMouse ? 0.15 : 0.0)
                                        Behavior on opacity { NumberAnimation { duration: 100 } }
                                    }
                                }

                                MouseArea {
                                    id: thumbMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        root.wallpaperPath = model.fullPath;
                                        root.setWallpaper(model.fullPath);
                                    }
                                }
                            }
                        }
                    }
                }

                // Generated Palette
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text { text: "Wallpaper Color Palette (Click to set as accent)"; font.pixelSize: 11; color: Theme.fgMuted; font.family: "Outfit" }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 10
                        Repeater {
                            model: root.palette
                            Rectangle {
                                width: 36; height: 36; radius: 18
                                color: modelData
                                border.color: root.activeAccent == modelData ? Theme.fg : Theme.border
                                border.width: root.activeAccent == modelData ? 2 : 1
                                TapHandler { onTapped: root.applyAccent(modelData) }
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // MANUAL MODE (Custom Picker)
            RowLayout {
                spacing: 40
                
                ColorPicker {
                    id: picker
                    Layout.alignment: Qt.AlignTop
                    onColorChanged: (clr) => {
                        root.activeAccent = clr
                    }
                }

                ColumnLayout {
                    Layout.alignment: Qt.AlignTop
                    spacing: 24
                    
                    Column {
                        spacing: 8
                        Text { text: "Accent Preview"; font.pixelSize: 12; color: Theme.fgMuted; font.family: "Outfit" }
                        Rectangle {
                            width: 120; height: 120; radius: 60
                            color: root.activeAccent
                            border.color: Theme.border; border.width: 2
                            
                            Rectangle {
                                anchors.centerIn: parent
                                width: 100; height: 100; radius: 50
                                color: "transparent"
                                border.color: "white"; border.width: 1; opacity: 0.3
                            }
                        }
                    }

                    Rectangle {
                        width: 120; height: 38; radius: 8
                        color: Theme.redBg; border.color: Theme.red; border.width: 1
                        Text { anchors.centerIn: parent; text: "APPLY ACCENT"; color: Theme.fg; font.pixelSize: 11; font.bold: true; font.family: "Outfit" }
                        TapHandler { onTapped: root.applyAccent(root.activeAccent) }
                    }
                    
                    Item { Layout.fillHeight: true }
                }
            }
        }
        }
    }
    // Smooth Scrollbar with coordinate-mapping drag physics

    Scrollbar {

        target: pageFlickable

        topMargin: 80

    }
}
