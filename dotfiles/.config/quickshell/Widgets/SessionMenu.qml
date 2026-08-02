import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: sessionWindow
    
    // Cover the entire screen to capture keyboard focus and draw backdrop
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    
    visible: ShellState.sessionMenuVisible
    focusable: visible
    
    color: "#e6000000" // Elite Pitch Black semi-transparent backdrop (90% opacity)

    Shortcut {
        sequence: "Meta+Q"
        context: Qt.ApplicationShortcut
        onActivated: ShellState.sessionMenuVisible = false
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: ShellState.sessionMenuVisible = false
    }
    
    // Focus management: when shown, force active focus to capture keys
    onVisibleChanged: {
        if (visible) {
            mainLayout.forceActiveFocus()
        }
    }
    
    // Clipboard process helper
    Process {
        id: execProcess
    }
    
    function runCommand(cmd) {
        execProcess.command = ["bash", "-c", cmd]
        execProcess.running = true
        ShellState.sessionMenuVisible = false
    }
    
    // Backdrop tap to dismiss
    TapHandler {
        onTapped: ShellState.sessionMenuVisible = false
    }
    
    // Main UI Layout Container
    ColumnLayout {
        id: mainLayout
        focus: true
        
        // Keybind listeners for fast keyboard actions
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                ShellState.sessionMenuVisible = false
                event.accepted = true
            } else if (event.key === Qt.Key_L) {
                runCommand("hyprlock")
                event.accepted = true
            } else if (event.key === Qt.Key_S) {
                runCommand("systemctl suspend")
                event.accepted = true
            } else if (event.key === Qt.Key_R) {
                runCommand("systemctl reboot")
                event.accepted = true
            } else if (event.key === Qt.Key_P) {
                runCommand("systemctl poweroff")
                event.accepted = true
            } else if (event.key === Qt.Key_E) {
                runCommand("hyprctl dispatch exit")
                event.accepted = true
            }
        }

        anchors.centerIn: parent
        spacing: 40
        width: Math.min(parent.width * 0.8, 900)
        
        // Block tap propagation to backdrop
        TapHandler {
            gesturePolicy: TapHandler.DragThreshold
        }
        
        // Header title
        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8
            
            Text {
                text: "SYSTEM SESSION"
                font.pixelSize: 32
                font.bold: true
                font.family: "Outfit"
                font.letterSpacing: 2
                color: Theme.red
                Layout.alignment: Qt.AlignHCenter
                opacity: 0.95
            }
            
            Text {
                text: "Select an action or use hotkeys to control your session"
                font.pixelSize: 14
                font.family: "Outfit"
                color: Theme.fgMuted
                Layout.alignment: Qt.AlignHCenter
            }
        }
        
        // Grid of Power buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: 20
            Layout.alignment: Qt.AlignHCenter
            
            // Reusable card template inline via Component / Item
            Repeater {
                model: [
                    { "name": "Lock", "key": "L", "icon": "󰌾", "cmd": "hyprlock", "desc": "Lock current session" },
                    { "name": "Suspend", "key": "S", "icon": "󰤄", "cmd": "systemctl suspend", "desc": "Put system to sleep" },
                    { "name": "Reboot", "key": "R", "icon": "󰜉", "cmd": "systemctl reboot", "desc": "Restart computer" },
                    { "name": "Power Off", "key": "P", "icon": "󰐥", "cmd": "systemctl poweroff", "desc": "Shut down machine" },
                    { "name": "Exit", "key": "E", "icon": "󰍃", "cmd": "hyprctl dispatch exit", "desc": "End compositor session" }
                ]
                
                delegate: Rectangle {
                    id: powerCard
                    width: 140
                    height: 170
                    radius: 12
                    color: cardHover.hovered ? Theme.redBg : Theme.bgSecondary
                    border.color: cardHover.hovered ? Theme.red : Theme.border
                    border.width: 1
                    
                    scale: cardHover.hovered ? 1.05 : 1.0
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }
                    Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
                    
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12
                        
                        // Hotkey indicator badge
                        Rectangle {
                            width: 22
                            height: 22
                            radius: 11
                            color: cardHover.hovered ? Theme.red : Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1
                            Layout.alignment: Qt.AlignRight
                            
                            Behavior on color { ColorAnimation { duration: 150 } }
                            
                            Text {
                                anchors.centerIn: parent
                                text: modelData.key
                                font.pixelSize: 10
                                font.bold: true
                                font.family: "Outfit"
                                color: cardHover.hovered ? Theme.bg : Theme.fgMuted
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }
                        
                        // Main Icon
                        Text {
                            text: modelData.icon
                            font.pixelSize: 38
                            color: cardHover.hovered ? Theme.red : Theme.fg
                            font.family: "Outfit"
                            Layout.alignment: Qt.AlignHCenter
                            
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                        
                        // Name Label
                        Text {
                            text: modelData.name
                            font.pixelSize: 15
                            font.bold: true
                            font.family: "Outfit"
                            color: cardHover.hovered ? Theme.red : Theme.fg
                            Layout.alignment: Qt.AlignHCenter
                            
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                        
                        // Small Description
                        Text {
                            text: modelData.desc
                            font.pixelSize: 9
                            font.family: "Outfit"
                            color: Theme.fgMuted
                            Layout.alignment: Qt.AlignHCenter
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                            opacity: cardHover.hovered ? 0.9 : 0.6
                        }
                    }
                    
                    HoverHandler {
                        id: cardHover
                    }
                    
                    TapHandler {
                        onTapped: runCommand(modelData.cmd)
                    }
                }
            }
        }
        
        // Footer hint
        Text {
            text: "Press ESC or Q to return to desktop"
            font.pixelSize: 12
            font.family: "Outfit"
            color: Theme.fgDark
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
