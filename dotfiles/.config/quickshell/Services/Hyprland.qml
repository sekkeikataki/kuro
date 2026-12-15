pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property int activeWorkspace: 1
    property string activeMonitor: ""
    property string activeWindowAddress: ""
    property string activeTitle: ""
    property var monitorWorkspaces: ({})
    property var workspaces: ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    property var activeWorkspacesList: ([])

    property Process socketListener: Process {
        command: ["bash", "-c", "socat -U - UNIX-CONNECT:$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"]
        running: true

        stdout: SplitParser {
            onRead: data => root.handleEvent(data)
        }
    }

    property Timer socketReconnect: Timer {
        interval: 2000
        repeat: true
        running: !socketListener.running
        onTriggered: {
            root.refreshState()
            socketListener.running = true
        }
    }

    property Process monitorsQuery: Process {
        command: ["hyprctl", "-j", "monitors"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") return
                try {
                    var list = JSON.parse(text)
                    var byMonitor = {}
                    for (var i = 0; i < list.length; i++) {
                        var monitor = list[i]
                        if (monitor.activeWorkspace)
                            byMonitor[monitor.name] = monitor.activeWorkspace.id
                        if (monitor.focused) {
                            root.activeMonitor = monitor.name
                            root.activeWorkspace = monitor.activeWorkspace.id
                        }
                    }
                    root.monitorWorkspaces = byMonitor
                } catch (e) {
                    console.warn("Hyprland: invalid monitors response")
                }
            }
        }
    }

    property Process workspacesQuery: Process {
        command: ["hyprctl", "-j", "workspaces"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") return
                try {
                    var list = JSON.parse(text)
                    var occupied = []
                    for (var i = 0; i < list.length; i++) {
                        if (list[i].id > 0)
                            occupied.push(list[i].id)
                    }
                    occupied.sort((a, b) => a - b)
                    root.activeWorkspacesList = occupied
                } catch (e) {
                    console.warn("Hyprland: invalid workspaces response")
                }
            }
        }
    }

    property Process activeWindowQuery: Process {
        command: ["hyprctl", "-j", "activewindow"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var obj = JSON.parse(text)
                    root.activeWindowAddress = root.normalizeAddress(obj.address || "")
                    root.activeTitle = obj.title || ""
                } catch (e) {
                    root.activeWindowAddress = ""
                    root.activeTitle = ""
                }
            }
        }
    }

    property Process workspaceDispatcher: Process {
        stdout: StdioCollector {
            onStreamFinished: root.refreshMonitors()
        }
    }

    function handleEvent(data) {
        var line = data.trim()
        var separator = line.indexOf(">>")
        if (separator === -1) return

        var event = line.substring(0, separator)
        var arg = line.substring(separator + 2)

        if (event === "workspace") {
            root.activeWorkspace = parseInt(arg)
            root.refreshMonitors()
        } else if (event === "focusedmon") {
            var monArgs = arg.split(",")
            if (monArgs.length >= 2) {
                var updated = Object.assign({}, root.monitorWorkspaces)
                updated[monArgs[0]] = parseInt(monArgs[1])
                root.monitorWorkspaces = updated
                root.activeMonitor = monArgs[0]
                root.activeWorkspace = parseInt(monArgs[1])
            }
        } else if (event === "activewindow") {
            var activeTitleIndex = arg.indexOf(",")
            root.activeTitle = activeTitleIndex === -1 ? "" : arg.substring(activeTitleIndex + 1)
        } else if (event === "activewindowv2") {
            root.activeWindowAddress = root.normalizeAddress(arg)
        } else if (event === "windowtitlev2") {
            var titleIndex = arg.indexOf(",")
            if (titleIndex !== -1 && root.normalizeAddress(arg.substring(0, titleIndex)) === root.activeWindowAddress)
                root.activeTitle = arg.substring(titleIndex + 1)
        } else if (event === "createworkspace" || event === "destroyworkspace") {
            root.refreshWorkspaces()
        } else if (event === "monitoradded" || event === "monitorremoved") {
            root.refreshMonitors()
        }
    }

    function normalizeAddress(address) {
        return address.replace(/^0x/, "")
    }

    function refreshMonitors() {
        monitorsQuery.running = false
        monitorsQuery.running = true
    }

    function refreshWorkspaces() {
        workspacesQuery.running = false
        workspacesQuery.running = true
    }

    function refreshState() {
        refreshMonitors()
        refreshWorkspaces()
        activeWindowQuery.running = false
        activeWindowQuery.running = true
    }

    function switchWorkspace(id, monitor) {
        var workspaceId = parseInt(id)
        if (!isFinite(workspaceId)) return

        workspaceDispatcher.running = false
        workspaceDispatcher.command = ["python3", "/home/sekkei/.config/quickshell/scripts/workspace_router.py", "route", workspaceId.toString()]
        workspaceDispatcher.running = true
    }
}
