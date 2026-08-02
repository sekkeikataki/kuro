import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../Modules"
import "../Services"

PanelWindow {
    id: osdWindow
    
    // Position at top-right, just below the top bar (similar to ControlCenter)
    anchors {
        right: true
        top: true
    }
    margins {
        top: 48
        right: 12
    }
    implicitWidth: 360
    implicitHeight: 600
    
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    
    // Transparent window so we only see the floating toasts
    color: "transparent"
    
    // Visible only if we have active toasts, so we don't capture click events elsewhere
    visible: toastsModel.count > 0
    
    ListModel {
        id: toastsModel
    }
    
    // Listen to new notifications from the service
    Connections {
        target: NotificationService
        
        function onNewNotification(notification) {
            if (ShellState.dndEnabled) return;
            var summaryStr = notification.summary || ""
            var summaryLower = summaryStr.toLowerCase()
            var isVolumeOrBrightness = summaryLower.includes("volume") || summaryLower.includes("brightness")
            
            // Deduplicate spammy notifications like Volume or Brightness
            if (isVolumeOrBrightness) {
                for (var i = 0; i < toastsModel.count; i++) {
                    var existingSum = (toastsModel.get(i).summary || "").toLowerCase()
                    if ((existingSum.includes("volume") && summaryLower.includes("volume")) ||
                        (existingSum.includes("brightness") && summaryLower.includes("brightness"))) {
                        // Update existing toast instead of stacking
                        toastsModel.setProperty(i, "summary", summaryStr)
                        toastsModel.setProperty(i, "body", notification.body || "")
                        toastsModel.setProperty(i, "notificationId", notification.id)
                        return;
                    }
                }
            }
            
            toastsModel.append({
                "notificationId": notification.id,
                "appName": notification.appName || "Notification",
                "appIcon": notification.appIcon || "dialog-information",
                "summary": summaryStr,
                "body": notification.body || "",
                "expireTimeout": notification.expireTimeout > 0 ? notification.expireTimeout : 5000,
                "nRef": notification
            })
        }
    }
    
    // Scrollable/layout view of toasts
    ListView {
        id: toastsView
        anchors.fill: parent
        spacing: 10
        model: toastsModel
        interactive: false // Click through to background window except on toast items
        
        delegate: Item {
            id: delegateRoot
            width: 360
            height: toastContainer.height
            
            // Manage lifecycle of the toast item
            property int timeout: model.expireTimeout
            property var nRef: model.nRef
            
            readonly property bool isVolumeOrBrightness: {
                var sum = (model.summary || "").toLowerCase();
                return sum.includes("volume") || sum.includes("brightness");
            }
            
            Timer {
                id: decayTimer
                interval: delegateRoot.timeout
                running: true
                repeat: false
                onTriggered: {
                    dismissToast()
                }
            }
            
            function dismissToast() {
                fadeOutAnimation.start()
            }
            
            // Elegant exit fade and slide out
            NumberAnimation {
                id: fadeOutAnimation
                target: toastContainer
                property: "opacity"
                to: 0
                duration: 250
                onFinished: {
                    // Remove from active model
                    for (var i = 0; i < toastsModel.count; i++) {
                        if (toastsModel.get(i).notificationId === model.notificationId) {
                            toastsModel.remove(i)
                            break
                        }
                    }
                }
            }
            
            // Dynamic slide-in on creation
            Component.onCompleted: {
                slideInAnimation.start()
            }
            
            NumberAnimation {
                id: slideInAnimation
                target: toastContainer
                property: "x"
                from: 360
                to: 0
                duration: 200
                easing.type: Easing.OutQuad
            }
            
            Rectangle {
                id: toastContainer
                width: 360
                height: contentLayout.implicitHeight + 20
                radius: 8
                color: Theme.bg
                border.color: Theme.border
                border.width: 1
                
                x: 0
                opacity: 1
                
                Behavior on border.color { ColorAnimation { duration: 150 } }
                
                // Red Accent Glow Indicator on the Left Side
                Rectangle {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 4
                    radius: 8
                    color: Theme.red
                    
                    // Round only left corners
                    visible: true
                }
                
                // Pause decay on mouse hover so user can read / click
                HoverHandler {
                    id: toastHover
                    onHoveredChanged: {
                        if (hovered) {
                            decayTimer.stop()
                            toastContainer.border.color = Theme.red
                        } else {
                            decayTimer.start()
                            toastContainer.border.color = Theme.border
                        }
                    }
                }
                
                ColumnLayout {
                    id: contentLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    anchors.leftMargin: 16 // Margin to clear the left accent bar
                    spacing: 8
                    
                    // Header: Icon, App Name, Close Button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        
                        // App Icon (fallback to generic if not found or system default)
                        Text {
                            text: "󰂚" // FontAwesome or NerdFont notification bell
                            font.pixelSize: 14
                            color: Theme.red
                            font.family: "Outfit"
                        }
                        
                        Text {
                            text: model.appName.toUpperCase()
                            font.pixelSize: 10
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.red
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }
                        
                        // Close / Dismiss Button
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 4
                            color: closeHover.hovered ? Theme.bgSecondary : "transparent"
                            
                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                font.pixelSize: 12
                                font.family: "Outfit"
                                color: closeHover.hovered ? Theme.fg : Theme.fgMuted
                            }
                            
                            HoverHandler { id: closeHover }
                            TapHandler {
                                onTapped: {
                                    if (model.nRef) {
                                        model.nRef.dismiss()
                                    }
                                    dismissToast()
                                }
                            }
                        }
                    }
                    
                    // Notification Content (Standard)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        visible: !delegateRoot.isVolumeOrBrightness
                        
                        Text {
                            text: model.summary
                            font.pixelSize: 13
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.fg
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                        }
                        
                        Text {
                            text: model.body
                            font.pixelSize: 11
                            font.family: "Outfit"
                            color: Theme.fgMuted
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                        }
                    }
                    
                    // Notification Content (OSD: Volume / Brightness)
                    RowLayout {
                        Layout.fillWidth: true
                        visible: delegateRoot.isVolumeOrBrightness
                        
                        Text {
                            text: model.summary
                            font.pixelSize: 22
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.fg
                        }
                        
                        Item { 
                            Layout.fillWidth: true 
                            Layout.minimumHeight: 30
                            
                            Text {
                                anchors.centerIn: parent
                                // Convert "Level: 33%" to just "33%"
                                text: model.body.replace("Level: ", "")
                                font.pixelSize: 26
                                font.bold: true
                                font.family: "Outfit"
                                color: Theme.red
                            }
                        }
                    }
                    
                    // Render action buttons if present
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        visible: delegateRoot.nRef && delegateRoot.nRef.actions.length > 0
                        
                        Repeater {
                            model: delegateRoot.nRef ? delegateRoot.nRef.actions : []
                            
                            delegate: Rectangle {
                                Layout.preferredHeight: 24
                                Layout.fillWidth: true
                                radius: 4
                                color: btnHover.hovered ? Theme.redBg : Theme.bgSecondary
                                border.color: btnHover.hovered ? Theme.red : Theme.border
                                border.width: 1
                                
                                Behavior on color { ColorAnimation { duration: 100 } }
                                Behavior on border.color { ColorAnimation { duration: 100 } }
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.text
                                    font.pixelSize: 10
                                    font.bold: true
                                    font.family: "Outfit"
                                    color: btnHover.hovered ? Theme.red : Theme.fg
                                }
                                
                                HoverHandler { id: btnHover }
                                TapHandler {
                                    onTapped: {
                                        modelData.invoke()
                                        dismissToast()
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
