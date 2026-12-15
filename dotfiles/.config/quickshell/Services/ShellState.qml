pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property bool barVisible: true
    property bool controlCenterVisible: false
    property bool launcherVisible: false
    property bool sessionMenuVisible: false
    property bool systemMonitorVisible: false
    property bool notificationCenterVisible: false
    property bool settingsVisible: false
    property bool wallpaperPickerVisible: false
    property bool windowOverviewVisible: false
    property bool dndEnabled: false
    property bool dndLoaded: false

    // Native OSD state (volume / brightness / custom)
    property bool osdVisible: false
    property string osdIcon: "󰕾"
    property string osdLabel: "Volume"
    property real osdValue: 0.0
    property bool osdMuted: false

    onDndEnabledChanged: {
        if (dndLoaded) persistDnd()
    }

    property Process dndLoader: Process {
        command: ["sh", "-c", "cat ~/.config/quickshell/dnd_enabled 2>/dev/null || echo 'false'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.dndEnabled = text.trim() === "true"
                root.dndLoaded = true
            }
        }
    }

    property Process dndWriter: Process {}

    function persistDnd() {
        dndWriter.running = false
        dndWriter.command = ["sh", "-c", "printf '%s\\n' \"$1\" > \"$HOME/.config/quickshell/dnd_enabled\"", "sh", dndEnabled ? "true" : "false"]
        dndWriter.running = true
    }

    function showOsd(icon, label, value, muted) {
        osdIcon = icon
        osdLabel = label
        osdValue = Math.max(0, Math.min(1.5, value))
        osdMuted = !!muted
        osdVisible = true
        osdHideTimer.restart()
    }

    property Timer osdHideTimer: Timer {
        interval: 1800
        onTriggered: root.osdVisible = false
    }
}
