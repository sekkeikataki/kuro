pragma Singleton
import QtQuick

QtObject {
    property bool barVisible: true
    property bool controlCenterVisible: false
    property bool launcherVisible: false
    property bool sessionMenuVisible: false
    property bool systemMonitorVisible: false
    property bool notificationCenterVisible: false
    property bool aiSidebarVisible: false
    property bool settingsVisible: false
    property bool dndEnabled: false
    
    // Workspace management
    property string activeWorkspace: "system"
    property var workspaces: ["system"]
    
    property string activeAiSession: "default"
    // Set "Auto (Gemini 3)" as default model
    property string activeAiModel: "gemini:auto-gemini-3"
    // SET YOLO MODE AS DEFAULT
    property bool aiAutonomous: true
    
    // AI Usage statistics
    property bool aiUsageVisible: true
    property string activeUserEmail: "lejusterino@gmail.com"
    property string activeUserTier: "Developer Pay-as-you-go"
    property int sessionInputTokens: 0
    property int sessionOutputTokens: 0
    property int sessionTotalTokens: 0
    property int sessionRemainingTokens: 5000000
    property int sessionLimit: 5000000
    property int quotaResetsIn: 59
    property int sessionElapsedSeconds: 0
    property string sessionElapsedText: "00m 00s"

    // Per-model usage stats
    property var modelUsage: []

    // Agent Details (Terminal-like view)
    property bool aiDetailsVisible: false
    property var agentEvents: []
}
