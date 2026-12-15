import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    function isCriticalMount(mount) {
        if (!mount) return false
        let m = mount.trim()
        return m === "/" || m.startsWith("/boot") || m.startsWith("/home") || m.startsWith("/efi") || m === "[SWAP]"
    }

    // Storage Sense & Disk Cleanup State
    property string cacheSize: "..."
    property string pacmanCacheSize: "..."
    property string logSize: "..."
    property string trashSize: "..."
    property bool analyzing: true
    property string activeTask: ""

    function runCleanup(taskName, cmd) {
        if (root.activeTask !== "") return
        root.activeTask = taskName
        cleanupAction.command = cmd
        cleanupAction.running = false
        cleanupAction.running = true
    }

    Process {
        id: cleanupAction
        stdout: StdioCollector {
            onStreamFinished: {
                root.activeTask = ""
                analyzeSpace()
            }
        }
    }

    function analyzeSpace() {
        root.analyzing = true
        querySizes.running = false
        querySizes.running = true
    }

    Process {
        id: querySizes
        command: ["sh", "-c", "echo \"$(du -sh ~/.cache 2>/dev/null | cut -f1 || echo '0B')\" && echo \"---\" && echo \"$(du -sh /var/cache/pacman/pkg 2>/dev/null | cut -f1 || echo '0B')\" && echo \"---\" && echo \"$(du -sh /var/log 2>/dev/null | cut -f1 || echo '0B')\" && echo \"---\" && echo \"$(du -sh ~/.local/share/Trash 2>/dev/null | cut -f1 || echo '0B')\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parts = text.split("---")
                    if (parts.length >= 4) {
                        root.cacheSize = parts[0].trim() || "0B"
                        root.pacmanCacheSize = parts[1].trim() || "0B"
                        root.logSize = parts[2].trim() || "0B"
                        root.trashSize = parts[3].trim() || "0B"
                    }
                } catch (e) {
                    console.log("Error parsing space size: " + e)
                }
                root.analyzing = false
            }
        }
    }

    ListModel { id: driveModel }

    Process {
        id: driveGetter
        command: ["lsblk", "-J", "-o", "NAME,SIZE,MOUNTPOINTS,FSUSED,FSUSE%,TYPE"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                driveModel.clear()
                try {
                    let data = JSON.parse(text)
                    if (data.blockdevices) {
                        data.blockdevices.forEach(dev => {
                            if (dev.children) {
                                dev.children.forEach(part => {
                                    if (part.type === "part") {
                                        let mount = part.mountpoints && part.mountpoints[0] ? part.mountpoints[0] : ""
                                        driveModel.append({
                                            name: part.name,
                                            size: part.size,
                                            mount: mount,
                                            used: part["fsuse%"] ? part["fsuse%"] : "0%",
                                            isMounted: mount !== ""
                                        })
                                    }
                                })
                            }
                        })
                    }
                } catch (e) { console.log("JSON Parse Error: " + e) }
            }
        }
    }

    Process {
        id: storageAction
        stdout: StdioCollector {
            onStreamFinished: {
                driveGetter.running = false
                driveGetter.running = true
            }
        }
    }

    function runAction(cmd) {
        storageAction.running = false
        storageAction.command = cmd
        storageAction.running = true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 8
        spacing: 24

        Text {
            text: "Storage & Mounts"
            font.pixelSize: 14
            font.bold: true
            color: Theme.fg
            font.family: Theme.fontFamily
        }

        ListView {
            id: storageList
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: driveModel
            spacing: 12
            footer: cleanupFooterComponent
            clip: true
            flickDeceleration: 4000
            maximumFlickVelocity: 6000
            delegate: Rectangle {
                width: parent.width
                height: 70
                radius: 10
                color: Theme.bgTertiary
                border.color: model.isMounted ? Theme.red : Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Text {
                        text: "󰋊"
                        font.pixelSize: 24
                        color: model.isMounted ? Theme.red : Theme.fgMuted
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Row {
                            spacing: 8
                            Text { text: model.name; font.pixelSize: 13; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: model.size; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        
                        // Usage Bar
                        Rectangle {
                            width: 150
                            height: 4
                            radius: 2
                            color: Theme.bgSecondary
                            visible: model.isMounted
                            Rectangle {
                                width: (parent.width * parseInt(model.used)) / 100
                                height: parent.height
                                radius: 2
                                color: Theme.red
                            }
                        }
                        Text { 
                            text: model.isMounted ? "Mounted at: " + model.mount : "Not Mounted"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        width: 80
                        height: 30
                        radius: 6
                        color: model.isMounted ? Theme.bgSecondary : Theme.redBg
                        border.color: model.isMounted ? Theme.border : Theme.red
                        border.width: 1
                        visible: !root.isCriticalMount(model.mount)

                        Text {
                            anchors.centerIn: parent
                            text: model.isMounted ? "Unmount" : "Mount"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                let cmd = model.isMounted ? ["udisksctl", "unmount", "-b", "/dev/" + model.name] : ["udisksctl", "mount", "-b", "/dev/" + model.name]
                                root.runAction(cmd)
                            }
                        }
                    }

                    // System Locked Badge
                    Rectangle {
                        width: 80
                        height: 30
                        radius: 6
                        color: "transparent"
                        visible: root.isCriticalMount(model.mount)
                        
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            Text { text: "󰌾"; font.pixelSize: 12; color: Theme.fgMuted }
                            Text { text: "System"; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                    }
                }
            }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: storageList
        anchorItem: storageList.parent
        topMargin: storageList.y + 80
    }

    // Dynamic Storage Sense / Safe Disk Cleanup Footer Component
    Component {
        id: cleanupFooterComponent
        
        ColumnLayout {
            width: storageList.width
            spacing: 16
            
            // Spacer to separate lists
            Item { height: 16 }
            
            Text {
                text: "Storage Sense & Cleanup"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }
            
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: cleanupCol.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                
                ColumnLayout {
                    id: cleanupCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14
                    
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "System Disk Space Analyzer"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: root.analyzing ? "Analyzing space..." : "Optimize and reclaim storage space safely."; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        
                        // Analyze button
                        Rectangle {
                            width: 80; height: 26; radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1
                            
                            Text {
                                anchors.centerIn: parent
                                text: root.analyzing ? "Analyzing..." : "Analyze"
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }
                            
                            TapHandler {
                                enabled: !root.analyzing
                                onTapped: root.analyzeSpace()
                            }
                        }
                    }
                    
                    Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }
                    
                    // Cleanup Rows (4 items)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        
                        // 1. User Cache
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "󰃟"; font.pixelSize: 14; color: Theme.red }
                            ColumnLayout {
                                spacing: 1
                                Text { text: "User Cache Files"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: "Temporary files created by user applications (~/.cache)"; font.pixelSize: 9; color: Theme.fgDark; font.family: Theme.fontFamily }
                            }
                            Item { Layout.fillWidth: true }
                            Text { text: root.cacheSize; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            
                            Rectangle {
                                width: 60; height: 24; radius: 5
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.cacheSize !== "0B" && root.cacheSize !== "..."
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: "Clean"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }
                                TapHandler {
                                    onTapped: root.runCleanup("User Cache", ["sh", "-c", "rm -rf ~/.cache/* 2>/dev/null"])
                                }
                            }
                        }
                        
                        // 2. Pacman Cache
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "󰏖"; font.pixelSize: 14; color: Theme.yellow }
                            ColumnLayout {
                                spacing: 1
                                Text { text: "Package Manager Cache"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: "Arch package cache files stored in /var/cache/pacman/pkg"; font.pixelSize: 9; color: Theme.fgDark; font.family: Theme.fontFamily }
                            }
                            Item { Layout.fillWidth: true }
                            Text { text: root.pacmanCacheSize; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            
                            Rectangle {
                                width: 60; height: 24; radius: 5
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.pacmanCacheSize !== "0B" && root.pacmanCacheSize !== "..."
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: "Clean"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }
                                TapHandler {
                                    onTapped: root.runCleanup("Package Cache", ["pkexec", "paccache", "-r", "-k", "1"])
                                }
                            }
                        }
                        
                        // 3. System Logs
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "󰥔"; font.pixelSize: 14; color: Theme.green }
                            ColumnLayout {
                                spacing: 1
                                Text { text: "System Logs"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: "Systemd journal logging cache under /var/log/journal"; font.pixelSize: 9; color: Theme.fgDark; font.family: Theme.fontFamily }
                            }
                            Item { Layout.fillWidth: true }
                            Text { text: root.logSize; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            
                            Rectangle {
                                width: 60; height: 24; radius: 5
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.logSize !== "0B" && root.logSize !== "..."
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: "Clean"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }
                                TapHandler {
                                    onTapped: root.runCleanup("System Logs", ["pkexec", "journalctl", "--vacuum-time=7d"])
                                }
                            }
                        }
                        
                        // 4. Trash Bin
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "󰩹"; font.pixelSize: 14; color: "#a855f7" }
                            ColumnLayout {
                                spacing: 1
                                Text { text: "Trash Bin"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: "Deleted files cached in the system trash folder"; font.pixelSize: 9; color: Theme.fgDark; font.family: Theme.fontFamily }
                            }
                            Item { Layout.fillWidth: true }
                            Text { text: root.trashSize; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            
                            Rectangle {
                                width: 60; height: 24; radius: 5
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.trashSize !== "0B" && root.trashSize !== "..."
                                
                                Text {
                                    anchors.centerIn: parent
                                    text: "Clean"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }
                                TapHandler {
                                    onTapped: root.runCleanup("Trash Bin", ["sh", "-c", "rm -rf ~/.local/share/Trash/*"])
                                }
                            }
                        }
                    }
                    
                    // Task Execution Banner
                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.redBg
                        border.color: Theme.red
                        border.width: 1
                        visible: root.activeTask !== ""
                        
                        Text {
                            anchors.centerIn: parent
                            text: "Executing Cleanup: " + root.activeTask + "... Please confirm password prompts if requested."
                            font.pixelSize: 9
                            color: Theme.red
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }
        }
    }
}
