import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../Modules"
import "../Services"

PanelWindow {
    id: ncWindow
    
    // Position at top-right, just below the 44px top bar (identical to ControlCenter)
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
    
    visible: ShellState.notificationCenterVisible
    color: "transparent"
    
    // Close other overlay panel if toggled
    onVisibleChanged: {
        if (visible) {
            ShellState.controlCenterVisible = false
        }
    }
    
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        radius: 12
        border.color: Theme.red
        border.width: 1
        clip: true
        
        // Header Panel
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
                text: "NOTIFICATIONS"
                font.pixelSize: 13
                font.bold: true
                font.family: "Outfit"
                color: Theme.red
            }
            
            // Clear All Button
            Rectangle {
                id: clearAllBtn
                anchors.right: closeBtn.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                height: 24
                width: clearLayout.width + 12
                radius: 4
                
                readonly property bool hasNotifications: (NotificationService.server && NotificationService.server.trackedNotifications && NotificationService.server.trackedNotifications.values) ? (NotificationService.server.trackedNotifications.values.length > 0) : false
                
                color: (clearHover.hovered && hasNotifications) ? Theme.redBg : "transparent"
                border.color: (clearHover.hovered && hasNotifications) ? Theme.red : "transparent"
                border.width: 1
                
                visible: true
                opacity: hasNotifications ? 1.0 : 0.4
                
                Row {
                    id: clearLayout
                    anchors.centerIn: parent
                    spacing: 4
                    Text { 
                        text: "󰎟"
                        font.pixelSize: 11
                        font.family: "Outfit"
                        color: clearAllBtn.hasNotifications ? Theme.red : Theme.fgMuted 
                    }
                    Text { 
                        text: "Clear All"
                        font.pixelSize: 9
                        font.bold: true
                        font.family: "Outfit"
                        color: clearAllBtn.hasNotifications ? Theme.fg : Theme.fgMuted 
                    }
                }
                
                HoverHandler { id: clearHover }
                TapHandler {
                    enabled: clearAllBtn.hasNotifications
                    onTapped: {
                        var list = NotificationService.server.trackedNotifications.values
                        var items = []
                        for (var i = 0; i < list.length; i++) {
                            items.push(list[i])
                        }
                        for (var j = 0; j < items.length; j++) {
                            if (items[j]) items[j].dismiss()
                        }
                    }
                }
            }
            
            // Mute All Button
            Rectangle {
                id: muteAllBtn
                anchors.right: clearAllBtn.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 24
                width: muteLayout.width + 12
                radius: 4
                
                readonly property bool isMuted: ShellState.dndEnabled
                
                color: isMuted ? Theme.redBg : (muteHover.hovered ? Theme.bgSecondary : "transparent")
                border.color: isMuted ? Theme.red : (muteHover.hovered ? Theme.border : "transparent")
                border.width: 1
                
                Row {
                    id: muteLayout
                    anchors.centerIn: parent
                    spacing: 4
                    Text { 
                        text: muteAllBtn.isMuted ? "󰂛" : "󰂚"
                        font.pixelSize: 11
                        font.family: "Outfit"
                        color: muteAllBtn.isMuted ? Theme.red : Theme.fgMuted 
                    }
                    Text { 
                        text: muteAllBtn.isMuted ? "Muted" : "Mute All"
                        font.pixelSize: 9
                        font.bold: true
                        font.family: "Outfit"
                        color: muteAllBtn.isMuted ? Theme.fg : Theme.fgMuted 
                    }
                }
                
                HoverHandler { id: muteHover }
                TapHandler {
                    onTapped: ShellState.dndEnabled = !ShellState.dndEnabled
                }
            }
            
            // Close Button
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
                    onTapped: ShellState.notificationCenterVisible = false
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
        
        // Notification List
        ListView {
            id: ncList
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 12
            spacing: 8
            clip: true
            
            model: NotificationService.server.trackedNotifications
            
            // Empty state placeholder
            Text {
                anchors.centerIn: parent
                visible: ncList.count === 0
                
                text: "󰂛\nNo Notifications"
                font.pixelSize: 14
                font.family: "Outfit"
                color: Theme.fgMuted
                horizontalAlignment: Text.AlignHCenter
                lineHeight: 1.5
            }
            
            delegate: Rectangle {
                width: ncList.width
                height: cardLayout.implicitHeight + 16
                radius: 8
                color: cardHover.hovered ? Theme.bgSecondary : Theme.bg
                border.color: cardHover.hovered ? Theme.red : Theme.border
                border.width: 1
                
                Behavior on color { ColorAnimation { duration: 100 } }
                Behavior on border.color { ColorAnimation { duration: 100 } }
                
                HoverHandler { id: cardHover }
                
                ColumnLayout {
                    id: cardLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    spacing: 6
                    
                    // App title & time row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        
                        Text {
                            text: "󰂚"
                            font.pixelSize: 12
                            color: Theme.red
                            font.family: "Outfit"
                        }
                        
                        Text {
                            text: (modelData.appName || "Notification").toUpperCase()
                            font.pixelSize: 9
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.red
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        
                        // Delete individual notification button
                        Rectangle {
                            width: 16
                            height: 16
                            radius: 3
                            color: delHover.hovered ? Theme.redBg : "transparent"
                            
                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.pixelSize: 10
                                font.family: "Outfit"
                                color: delHover.hovered ? Theme.red : Theme.fgMuted
                            }
                            
                            HoverHandler { id: delHover }
                            TapHandler {
                                onTapped: {
                                    modelData.dismiss()
                                }
                            }
                        }
                    }
                    
                    // Notification Content
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        
                        Text {
                            text: modelData.summary || ""
                            font.pixelSize: 12
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.fg
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                        }
                        
                        Text {
                            text: modelData.body || ""
                            font.pixelSize: 10
                            font.family: "Outfit"
                            color: Theme.fgMuted
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                        }
                    }
                    
                    // Action Buttons Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: modelData.actions.length > 0
                        
                        Repeater {
                            model: modelData.actions
                            
                            delegate: Rectangle {
                                Layout.preferredHeight: 20
                                Layout.fillWidth: true
                                radius: 3
                                color: btnHover.hovered ? Theme.redBg : Theme.bgTertiary
                                border.color: btnHover.hovered ? Theme.red : Theme.border
                                border.width: 1
                                
                                Behavior on color { ColorAnimation { duration: 100 } }
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.text
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.family: "Outfit"
                                    color: btnHover.hovered ? Theme.red : Theme.fg
                                }
                                
                                HoverHandler { id: btnHover }
                                TapHandler {
                                    onTapped: {
                                        modelData.invoke()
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
