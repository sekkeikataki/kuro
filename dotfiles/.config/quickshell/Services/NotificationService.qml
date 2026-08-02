pragma Singleton
import QtQuick
import Quickshell.Services.Notifications

QtObject {
    id: root

    // Instantiate the native Quickshell Notification Server
    // This automatically claims org.freedesktop.Notifications on DBus
    property NotificationServer server: NotificationServer {
        id: serverInstance
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        
        onNotification: (notification) => {
            console.log("[NotificationReceived] App: " + notification.appName + " | Summary: " + notification.summary)
            
            var sum = (notification.summary || "").toLowerCase()
            var app = (notification.appName || "").toLowerCase()
            
            // Exclude volume, brightness, sound, audio, and mute changes from tracked history
            if (sum.includes("volume") || 
                sum.includes("brightness") || 
                sum.includes("mute") || 
                sum.includes("audio") || 
                app.includes("volume") || 
                app.includes("brightness") || 
                app.includes("audio")) {
                notification.tracked = false
            } else {
                notification.tracked = true
            }
            
            // Fire the global signal for OSD popups to display it
            root.newNotification(notification)
        }
    }
    
    // Signal emitted when a new notification arrives
    signal newNotification(var notification)
}
