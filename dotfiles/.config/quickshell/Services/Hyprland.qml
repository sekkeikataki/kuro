pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property int activeWorkspace: 1
    property string activeTitle: ""
    property var workspaces: ([1, 2, 3, 4, 5, 6, 7, 8, 9, 10])
    property var activeWorkspacesList: ([1])

    property Process socketListener: Process {
        command: ["bash", "-c", "socat -U - UNIX-CONNECT:$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"]
        running: true
        
        stdout: SplitParser {
            onRead: data => {
                var line = data.trim()
                if (line === "") return
                
                var parts = line.split(">>")
                if (parts.length < 2) return
                
                var event = parts[0]
                var arg = parts[1]
                
                if (event === "workspace") {
                    root.activeWorkspace = parseInt(arg)
                } else if (event === "focusedmon") {
                    var monArgs = arg.split(",")
                    if (monArgs.length >= 2) {
                        root.activeWorkspace = parseInt(monArgs[1])
                    }
                } else if (event === "activewindowv2") {
                    var titleIndex = arg.indexOf(",")
                    if (titleIndex !== -1) {
                        root.activeTitle = arg.substring(titleIndex + 1)
                    }
                } else if (event === "createworkspace") {
                    var ws = parseInt(arg)
                    if (root.activeWorkspacesList.indexOf(ws) === -1) {
                        var newList = root.activeWorkspacesList.slice()
                        newList.push(ws)
                        newList.sort((a,b) => a - b)
                        root.activeWorkspacesList = newList
                    }
                } else if (event === "destroyworkspace") {
                    var ws = parseInt(arg)
                    var index = root.activeWorkspacesList.indexOf(ws)
                    if (index !== -1) {
                        var newList = root.activeWorkspacesList.slice()
                        newList.splice(index, 1)
                        root.activeWorkspacesList = newList
                    }
                }
            }
        }
    }

    property Process activeWorkspaceQuery: Process {
        command: ["hyprctl", "-j", "activeworkspace"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var obj = JSON.parse(text)
                    root.activeWorkspace = obj.id
                } catch(e) {}
            }
        }
    }

    property Process workspacesQuery: Process {
        command: ["hyprctl", "-j", "workspaces"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(text)
                    var activeList = []
                    for (var i = 0; i < list.length; i++) {
                        activeList.push(list[i].id)
                    }
                    activeList.sort((a,b) => a - b)
                    root.activeWorkspacesList = activeList
                } catch(e) {}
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
                    root.activeTitle = obj.title
                } catch(e) {}
            }
        }
    }
    
    function switchWorkspace(id) {
        var p = Qt.createQmlObject('import Quickshell.Io; Process { command: ["hyprctl", "dispatch", "workspace", "' + id + '"] }', root)
        p.running = true
    }
}
