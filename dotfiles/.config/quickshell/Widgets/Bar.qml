import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../Modules"
import "../Services"

PanelWindow {
    id: barWindow
    
    // Position at top of screen
    anchors {
        left: true
        right: true
        top: true
    }
    implicitHeight: Math.round(44 * sf)
    
    exclusionMode: ExclusionMode.Auto
    WlrLayershell.layer: WlrLayer.Top
    
    color: "transparent"
    
    // Scale factor to make physical size match across monitors
    property real sf: screen.name === "HDMI-A-1" ? 0.85 : 1.0
    
    // Global container for premium border and pure dark background
    Rectangle {
        width: parent.width / sf
        height: parent.height / sf
        scale: sf
        transformOrigin: Item.TopLeft
        
        color: Theme.bg
        border.color: Theme.border
        border.width: 1
        
        // Dynamic active state bottom border
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Theme.red
            opacity: 0.8
        }
        
        Item {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            
            // ==========================================
            // LEFT PANEL: Start Button & Active Window Title
            // ==========================================
            RowLayout {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: centerPanel.left
                anchors.rightMargin: 16
                spacing: 16
                
                // Start Button / Launcher Toggle
                Rectangle {
                    width: 32
                    height: 32
                    radius: 6
                    color: launcherHover.hovered ? Theme.redBg : "transparent"
                    border.color: launcherHover.hovered ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }
                    
                    Text {
                        anchors.centerIn: parent
                        text: "󰣇" // Arch Linux Logo Glyph (fallback to standard start if missing font)
                        font.pixelSize: 18
                        font.family: "Outfit"
                        color: launcherHover.hovered ? Theme.red : Theme.fg
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    
                    HoverHandler {
                        id: launcherHover
                    }
                    
                    TapHandler {
                        onTapped: ShellState.launcherVisible = !ShellState.launcherVisible
                    }
                }
                
                // Vertical Separator
                Rectangle {
                    width: 1
                    height: 20
                    color: Theme.border
                }
                
                // Active Window Title
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    
                    text: Hyprland.activeTitle !== "" ? Hyprland.activeTitle : "Arch Linux | Wayland Architect"
                    font.pixelSize: 13
                    font.family: "Outfit"
                    font.bold: true
                    color: Theme.fg
                    opacity: Hyprland.activeTitle !== "" ? 0.9 : 0.4
                    
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
            }
            
            // ==========================================
            // CENTER PANEL: Workspaces
            // ==========================================
            Row {
                id: centerPanel
                anchors.centerIn: parent
                spacing: 6
                
                Repeater {
                    model: Hyprland.workspaces
                    
                    delegate: Rectangle {
                        id: wsButton
                        width: isActive ? 26 : 22
                        height: 22
                        radius: 4
                        
                        readonly property bool isActive: modelData === Hyprland.activeWorkspace
                        readonly property bool hasWindows: Hyprland.activeWorkspacesList.indexOf(modelData) !== -1
                        
                        color: isActive ? Theme.red : "transparent"
                        border.color: isActive ? Theme.red : Theme.border
                        border.width: 1
                        
                        scale: wsHover.hovered ? 1.08 : 1.0
                        
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }
                        
                        Text {
                            anchors.centerIn: parent
                            text: modelData
                            font.pixelSize: 11
                            font.family: "Outfit"
                            font.bold: isActive
                            color: isActive ? Theme.bg : (hasWindows ? Theme.fg : Theme.fgMuted)
                            
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                        
                        HoverHandler {
                            id: wsHover
                        }
                        
                        TapHandler {
                            onTapped: Hyprland.switchWorkspace(modelData)
                        }
                    }
                }
            }
            
            // ==========================================
            // RIGHT PANEL: System Stats & Control CC
            // ==========================================
            RowLayout {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                spacing: 12
                
                // System Tray Icons
                RowLayout {
                    spacing: 6
                    
                    Repeater {
                        model: SystemTray.items
                        
                        delegate: Rectangle {
                            width: 24
                            height: 24
                            radius: 4
                            color: trayHover.hovered ? Theme.bgSecondary : "transparent"
                            border.color: trayHover.hovered ? Theme.border : "transparent"
                            border.width: 1
                            
                            Behavior on color { ColorAnimation { duration: 150 } }
                            
                            Image {
                                anchors.centerIn: parent
                                width: 18
                                height: 18
                                source: modelData.icon ? modelData.icon : ""
                                fillMode: Image.PreserveAspectFit
                            }
                            
                            HoverHandler {
                                id: trayHover
                            }
                            
                            TapHandler {
                                onTapped: modelData.activate()
                            }
                        }
                    }
                }
                
                // Separator
                Rectangle {
                    width: 1
                    height: 20
                    color: Theme.border
                }

                // System Metrics Display — click to open System Monitor
                Rectangle {
                    id: statsWidget
                    height: 32
                    implicitWidth: statsRow.implicitWidth + 16
                    radius: 6
                    color: statsHover.hovered ? Theme.bgSecondary : "transparent"
                    border.color: statsHover.hovered ? Theme.red : Theme.border
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }

                    RowLayout {
                        id: statsRow
                        anchors.centerIn: parent
                        spacing: 10

                        // CPU
                        Row {
                            spacing: 4
                            Text { text: "󰻠"; font.pixelSize: 14; color: Theme.red; font.family: "Outfit" }
                            Text {
                                text: SystemStats.cpu + "%"
                                font.pixelSize: 11; font.family: "Outfit"; color: Theme.fg
                            }
                        }

                        // RAM
                        Row {
                            spacing: 4
                            Text { text: "󰍛"; font.pixelSize: 14; color: Theme.red; font.family: "Outfit" }
                            Text {
                                text: SystemStats.ram + "%"
                                font.pixelSize: 11; font.family: "Outfit"; color: Theme.fg
                            }
                        }

                        // Temp
                        Row {
                            spacing: 4
                            Text { text: "󰏈"; font.pixelSize: 14; color: Theme.red; font.family: "Outfit" }
                            Text {
                                text: SystemStats.cpuTemp + "°C"
                                font.pixelSize: 11; font.family: "Outfit"; color: Theme.fg
                            }
                        }

                        // Battery (hidden on machines without one)
                        Row {
                            spacing: 4
                            visible: SystemStats.battery > 0
                            Text {
                                text: SystemStats.batteryCharging ? "󰂄" : (SystemStats.battery <= 15 ? "󰁺" : (SystemStats.battery <= 40 ? "󰁽" : "󰁿"))
                                font.pixelSize: 14; color: Theme.red; font.family: "Outfit"
                            }
                            Text {
                                text: SystemStats.battery + "%"
                                font.pixelSize: 11; font.family: "Outfit"
                                color: SystemStats.battery <= 15 && !SystemStats.batteryCharging ? Theme.red : Theme.fg
                            }
                        }
                    }

                    HoverHandler { id: statsHover }
                    TapHandler {
                        onTapped: ShellState.systemMonitorVisible = !ShellState.systemMonitorVisible
                    }
                }

                // Notification Pill Widget: 32x32 button that shows badge and toggles notification history / DND
                Rectangle {
                    id: notificationSquare
                    
                    readonly property bool hasNotifications: (NotificationService.server && NotificationService.server.trackedNotifications && NotificationService.server.trackedNotifications.values) ? (NotificationService.server.trackedNotifications.values.length > 0) : false
                    readonly property int notificationCount: (NotificationService.server && NotificationService.server.trackedNotifications && NotificationService.server.trackedNotifications.values) ? NotificationService.server.trackedNotifications.values.length : 0
                    
                    width: 32; height: 32; radius: 6
                    color: bellMouseArea.containsMouse ? Theme.bgSecondary : "transparent"
                    border.color: bellMouseArea.containsMouse ? Theme.red : Theme.border
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    Text {
                        anchors.centerIn: parent
                        text: ShellState.dndEnabled ? "󰂛" : "󰂚"
                        font.pixelSize: 15
                        font.family: "Outfit"
                        color: ShellState.dndEnabled ? Theme.fgDark : (notificationSquare.hasNotifications ? Theme.red : Theme.fgMuted)
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }

                    // Numeric Badge Count
                    Rectangle {
                        anchors.top: parent.top; anchors.topMargin: -2
                        anchors.right: parent.right; anchors.rightMargin: -2
                        width: 14; height: 14; radius: 7
                        color: Theme.red
                        visible: notificationSquare.hasNotifications && !ShellState.dndEnabled
                        
                        Text {
                            anchors.centerIn: parent
                            text: notificationSquare.notificationCount
                            font.pixelSize: 8; font.bold: true; font.family: "Outfit"; color: Theme.bg
                        }
                    }

                    MouseArea {
                        id: bellMouseArea
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        hoverEnabled: true
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.LeftButton) {
                                ShellState.notificationCenterVisible = !ShellState.notificationCenterVisible
                            } else if (mouse.button === Qt.RightButton) {
                                ShellState.dndEnabled = !ShellState.dndEnabled
                            }
                        }
                    }
                }
                
                // Clock / Date Toggle Control Center
                Rectangle {
                    id: clockButton
                    height: 32
                    Layout.preferredWidth: 165
                    radius: 6
                    color: clockHover.hovered ? Theme.bgSecondary : "transparent"
                    border.color: clockHover.hovered ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }
                    
                    RowLayout {
                        id: clockLayout
                        anchors.centerIn: parent
                        spacing: 6
                        
                        Text {
                            id: timeText
                            font.pixelSize: 12
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.fg
                        }
                        
                        Text {
                            id: dateText
                            font.pixelSize: 11
                            font.family: "Outfit"
                            color: Theme.red
                            opacity: 0.8
                        }
                    }
                    
                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        triggeredOnStart: true
                        onTriggered: {
                            var date = new Date()
                            timeText.text = date.toLocaleTimeString(Qt.locale(), "hh:mm:ss")
                            dateText.text = date.toLocaleDateString(Qt.locale(), "ddd MMM dd")
                        }
                    }
                    
                    HoverHandler {
                        id: clockHover
                    }
                    
                    TapHandler {
                        onTapped: ShellState.controlCenterVisible = !ShellState.controlCenterVisible
                    }
                }
                
                // Power / Session Menu Trigger
                Rectangle {
                    width: 32
                    height: 32
                    radius: 6
                    color: powerHover.hovered ? Theme.red : "transparent"
                    border.color: powerHover.hovered ? Theme.red : Theme.border
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Behavior on border.color { ColorAnimation { duration: 150 } }
                    
                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        font.pixelSize: 15
                        font.family: "Outfit"
                        color: powerHover.hovered ? Theme.bg : Theme.red
                        
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    
                    HoverHandler {
                        id: powerHover
                    }
                    
                    TapHandler {
                        onTapped: ShellState.sessionMenuVisible = !ShellState.sessionMenuVisible
                    }
                }
            }
        }
    }
}
