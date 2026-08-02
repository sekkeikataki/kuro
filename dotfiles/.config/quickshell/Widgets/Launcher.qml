import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: launcherWindow
    
    // Cover the entire screen to capture keyboard focus and draw backdrop
    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }
    
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    
    visible: ShellState.launcherVisible
    focusable: visible
    
    color: "#bf000000" // Premium semi-transparent dark backdrop (75% opacity)
    
    // Internal state variables
    property var allItems: []
    property var filteredItems: []
    property int selectedIndex: 0
    
    Shortcut {
        sequence: "Meta+Q"
        context: Qt.ApplicationShortcut
        onActivated: ShellState.launcherVisible = false
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: ShellState.launcherVisible = false
    }
    
    // Focus management: when shown, force focus to search input
    onVisibleChanged: {
        if (visible) {
            searchInput.text = ""
            selectedIndex = 0
            queryAppsAndWindows()
            searchInput.forceActiveFocus()
        }
    }
    
    // Query both installed applications and running window clients
    function queryAppsAndWindows() {
        allItems = []
        filteredItems = []
        appIndexerProcess.running = true
        windowQueryProcess.running = true
    }
    
    // Add standard system actions to search pool
    function addSystemActions() {
        var actions = [
            { "name": "Lock Screen", "exec": "hyprlock", "icon": "system-lock-screen", "type": "action", "detail": "Lock the current session" },
            { "name": "Suspend / Sleep", "exec": "systemctl suspend", "icon": "system-suspend", "type": "action", "detail": "Put system to sleep mode" },
            { "name": "Reboot System", "exec": "systemctl reboot", "icon": "system-reboot", "type": "action", "detail": "Restart the computer" },
            { "name": "Power Off", "exec": "systemctl poweroff", "icon": "system-shutdown", "type": "action", "detail": "Shutdown the computer" },
            { "name": "Exit Hyprland", "exec": "hyprctl dispatch exit", "icon": "system-log-out", "type": "action", "detail": "Exit graphical session" }
        ]
        for (var i = 0; i < actions.length; i++) {
            allItems.push(actions[i])
        }
        filterResults()
    }
    
    // Process to run the python applications indexer
    Process {
        id: appIndexerProcess
        command: ["/home/sekkei/.config/quickshell/scripts/launcher_indexer.py"]
        
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text)
                    for (var i = 0; i < parsed.length; i++) {
                        var item = parsed[i]
                        item.type = "app"
                        item.detail = item.comment ? item.comment : "Application"
                        allItems.push(item)
                    }
                } catch(e) {
                    console.log("Error parsing apps JSON: " + e)
                }
                filterResults()
            }
        }
    }
    
    // Process to query active windows from Hyprland
    Process {
        id: windowQueryProcess
        command: ["hyprctl", "clients", "-j"]
        
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text)
                    for (var i = 0; i < parsed.length; i++) {
                        var win = parsed[i]
                        if (win.title === "") continue
                        allItems.push({
                            "name": win.title,
                            "exec": "hyprctl dispatch focuswindow address:" + win.address,
                            "icon": win.class ? win.class.toLowerCase() : "application-x-executable",
                            "type": "window",
                            "detail": "Window on workspace " + win.workspace.name + " (" + win.class + ")"
                        })
                    }
                } catch(e) {
                    console.log("Error parsing windows JSON: " + e)
                }
                addSystemActions()
            }
        }
    }
    
    // Search filter function based on user text input
    function filterResults() {
        var query = searchInput.text.toLowerCase().trim()
        if (query === "") {
            // Show all windows first, then actions, then apps
            var windows = allItems.filter(item => item.type === "window")
            var actions = allItems.filter(item => item.type === "action")
            var apps = allItems.filter(item => item.type === "app")
            filteredItems = windows.concat(actions).concat(apps).slice(0, 100)
        } else {
            // Fuzzy/substring match based on name, detail and type
            filteredItems = allItems.filter(item => {
                return item.name.toLowerCase().indexOf(query) !== -1 || 
                       item.detail.toLowerCase().indexOf(query) !== -1 ||
                       item.type.toLowerCase().indexOf(query) !== -1
            }).slice(0, 100)
        }
        
        // Reset selection index to top if out of bounds
        if (selectedIndex >= filteredItems.length) {
            selectedIndex = 0
        }
        resultsModel.clear()
        for (var i = 0; i < filteredItems.length; i++) {
            resultsModel.append(filteredItems[i])
        }
    }
    
    // Execute the selected search item
    function executeSelected() {
        if (filteredItems.length === 0 || selectedIndex < 0 || selectedIndex >= filteredItems.length) {
            // Fallback: if search query exists, try running as direct terminal command
            var rawCmd = searchInput.text.trim()
            if (rawCmd !== "") {
                var p = Qt.createQmlObject('import Quickshell.Io; Process {}', launcherWindow)
                p.command = ["hyprctl", "dispatch", "exec", rawCmd]
                p.running = true
                ShellState.launcherVisible = false
            }
            return
        }
        
        var selected = filteredItems[selectedIndex]
        var execStr = selected.exec
        
        var process = Qt.createQmlObject('import Quickshell.Io; Process {}', launcherWindow)
        
        if (selected.type === "window") {
            // Focused window switch command
            process.command = ["bash", "-c", execStr]
        } else {
            // Exec app or action detached via Hyprland dispatcher for complete process safety
            process.command = ["hyprctl", "dispatch", "exec", execStr]
        }
        
        process.running = true
        ShellState.launcherVisible = false
    }
    
    // Clear and hide launcher when clicking backdrop
    TapHandler {
        onTapped: ShellState.launcherVisible = false
    }
    
    // Main Spotlight Container centered on screen
    Rectangle {
        id: container
        width: 650
        height: 480
        radius: 12
        color: Theme.bg
        border.color: Theme.red
        border.width: 1
        anchors.centerIn: parent
        
        // Block tap propagation to backdrop
        TapHandler {
            gesturePolicy: TapHandler.DragThreshold
        }
        
        // Subtle inner glowing border
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            radius: 12
            border.color: Theme.border
            border.width: 1
            anchors.margins: 1
        }
        
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12
            
            // Search Bar Area
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                
                Text {
                    text: "󰍉" // Search magnifying glass icon
                    font.pixelSize: 22
                    color: Theme.red
                    font.family: "Outfit"
                }
                
                // TextInput with native key handling
                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    font.pixelSize: 16
                    font.family: "Outfit"
                    color: Theme.fg
                    clip: true
                    
                    Text {
                        text: "Search apps, windows, actions or run commands..."
                        font.pixelSize: 15
                        font.family: "Outfit"
                        color: Theme.fgDark
                        visible: parent.text === ""
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                    }
                    
                    onTextChanged: filterResults()
                    
                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Escape) {
                            ShellState.launcherVisible = false
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            if (resultsModel.count > 0) {
                                selectedIndex = (selectedIndex + 1) % resultsModel.count
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            if (resultsModel.count > 0) {
                                selectedIndex = (selectedIndex - 1 + resultsModel.count) % resultsModel.count
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Tab) {
                            if (resultsModel.count > 0) {
                                selectedIndex = (selectedIndex + 1) % resultsModel.count
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
                            executeSelected()
                            event.accepted = true
                        }
                    }
                }
            }
            
            // Separator Line
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }
            
            // Results List
            ListModel {
                id: resultsModel
            }
            
            ListView {
                id: resultsList
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: resultsModel
                spacing: 4
                clip: true
                currentIndex: selectedIndex
                
                // Custom properties for smooth scrolling physics
                property real scrollTargetY: 0
                
                onContentHeightChanged: {
                    scrollTargetY = 0
                    resultsList.contentY = 0
                }
                
                onCurrentIndexChanged: {
                    if (currentIndex >= 0 && currentIndex < count) {
                        var itemTop = currentIndex * 56
                        var itemBottom = itemTop + 52
                        if (itemTop < scrollTargetY) {
                            scrollTargetY = itemTop
                        } else if (itemBottom > scrollTargetY + height) {
                            scrollTargetY = itemBottom - height
                        }
                        resultsList.contentY = scrollTargetY
                    }
                }
                
                Behavior on contentY {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }
                
                WheelHandler {
                    id: wheelHandler
                    target: resultsList
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        var delta = event.angleDelta.y
                        var newTarget = resultsList.scrollTargetY - delta
                        var maxScroll = Math.max(0, resultsList.contentHeight - resultsList.height)
                        resultsList.scrollTargetY = Math.max(0, Math.min(maxScroll, newTarget))
                        resultsList.contentY = resultsList.scrollTargetY
                    }
                }
                
                delegate: Rectangle {
                    width: resultsList.width
                    height: 52
                    radius: 8
                    
                    readonly property bool isSelected: index === selectedIndex
                    
                    color: isSelected ? Theme.redBg : (hoverHandler.hovered ? Theme.bgSecondary : "transparent")
                    border.color: isSelected ? Theme.red : (hoverHandler.hovered ? Theme.border : "transparent")
                    border.width: 1
                    
                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on border.color { ColorAnimation { duration: 100 } }
                    
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 12
                        
                        // Icon mapping
                        Rectangle {
                            width: 32
                            height: 32
                            radius: 6
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1
                            
                            Text {
                                anchors.centerIn: parent
                                text: model.type === "window" ? "󱂬" : (model.type === "action" ? "󰚗" : "󰵆")
                                font.pixelSize: 16
                                font.family: "Outfit"
                                color: isSelected ? Theme.red : Theme.fgMuted
                            }
                        }
                        
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            
                            Text {
                                text: model.name
                                font.pixelSize: 13
                                font.bold: true
                                font.family: "Outfit"
                                color: Theme.fg
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            
                            Text {
                                text: model.detail
                                font.pixelSize: 10
                                font.family: "Outfit"
                                color: Theme.fgMuted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                        
                        // Type pill tag
                        Rectangle {
                            width: 60
                            height: 18
                            radius: 9
                            color: isSelected ? Theme.red : Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1
                            
                            Text {
                                anchors.centerIn: parent
                                text: model.type.toUpperCase()
                                font.pixelSize: 8
                                font.bold: true
                                font.family: "Outfit"
                                color: isSelected ? Theme.bg : Theme.fgMuted
                            }
                        }
                    }
                    
                    HoverHandler {
                        id: hoverHandler
                        onHoveredChanged: {
                            if (hovered) {
                                selectedIndex = index
                            }
                        }
                    }
                    
                    TapHandler {
                        onTapped: {
                            selectedIndex = index
                            executeSelected()
                        }
                    }
                }
            }
            
            // Footer Hints
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                
                Text {
                    text: "󰌑 Enter to launch"
                    font.pixelSize: 10
                    font.family: "Outfit"
                    color: Theme.fgDark
                }
                
                Text {
                    text: "󰘳 Up/Down to navigate"
                    font.pixelSize: 10
                    font.family: "Outfit"
                    color: Theme.fgDark
                }
                
                Text {
                    text: "󱊷 Esc to close"
                    font.pixelSize: 10
                    font.family: "Outfit"
                    color: Theme.fgDark
                }
                
                Item { Layout.fillWidth: true }
                
                Text {
                    text: "SPOTLIGHT SEARCH"
                    font.pixelSize: 9
                    font.bold: true
                    font.family: "Outfit"
                    color: Theme.red
                    opacity: 0.6
                }
            }
        }
    }
}
