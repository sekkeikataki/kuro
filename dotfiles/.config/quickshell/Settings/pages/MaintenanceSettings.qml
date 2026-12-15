import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property int updateCount: 0
    property string orphanCount: "0"
    property string runningTask: ""

    Process { 
        id: maintenanceAction
        stdout: StdioCollector {
            onStreamFinished: {
                root.runningTask = ""
                checkUpdates.running = false
                checkUpdates.running = true
                checkOrphans.running = false
                checkOrphans.running = true
            }
        }
    }

    function runAction(task, cmd) {
        root.runningTask = task
        maintenanceAction.running = false
        maintenanceAction.command = cmd
        maintenanceAction.running = true
    }

    // Check for updates
    Process {
        id: checkUpdates
        command: ["sh", "-c", "checkupdates | wc -l"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var count = parseInt(text.trim())
                if (!isNaN(count)) root.updateCount = count
            }
        }
    }

    // Check for orphans
    Process {
        id: checkOrphans
        command: ["sh", "-c", "pacman -Qdtq | wc -l"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var count = text.trim()
                root.orphanCount = count !== "" ? count : "0"
            }
        }
    }

    Flickable {
        id: pageFlickable
        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 40
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol
            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 20

        Text {
            text: "System Maintenance"
            font.pixelSize: 14
            font.bold: true
            color: Theme.fg
            font.family: Theme.fontFamily
        }

        // Status Card
        Rectangle {
            Layout.fillWidth: true
            height: 100
            radius: 12
            color: Theme.bgTertiary
            border.color: root.updateCount > 0 ? Theme.red : Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                // Update Icon/Count
                Rectangle {
                    width: 50
                    height: 50
                    radius: 25
                    color: root.updateCount > 0 ? Theme.redBg : Theme.bgSecondary
                    
                    Text {
                        anchors.centerIn: parent
                        text: "󰚑"
                        font.pixelSize: 20
                        color: root.updateCount > 0 ? Theme.red : Theme.fgMuted
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    
                    Text { 
                        text: root.runningTask !== "" ? "Executing Optimization: " + root.runningTask.toUpperCase() + "..." : (root.updateCount + " Updates Pending")
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                    Text { 
                        text: root.runningTask !== "" ? "Please complete auth prompts if requested." : "Arch Linux repositories are synchronized."
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                }
            }
        }

        Text {
            text: "Quick Maintenance Dashboard"
            font.pixelSize: 12
            font.bold: true
            color: Theme.fgMuted
            font.family: Theme.fontFamily
        }

        // Action Grid (6 Columns/Rows)
        GridLayout {
            columns: 2
            Layout.fillWidth: true
            columnSpacing: 10
            rowSpacing: 10

            // 1. Clean Cache
            Rectangle {
                id: cleanButton
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: cleanMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                border.color: root.runningTask === "clean" ? Theme.red : Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Text { text: "Clean Pacman Cache"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Run paccache -r to free space"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true }
                }

                MouseArea {
                    id: cleanMouse
                    anchors.fill: parent
                    onClicked: root.runAction("clean", ["pkexec", "paccache", "-r"])
                }
            }

            // 2. Remove Orphans
            Rectangle {
                id: orphanButton
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: orphanMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                border.color: root.runningTask === "orphans" ? Theme.red : Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Text { text: "Remove Orphans (" + root.orphanCount + ")"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Clear unused dependencies"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true }
                }

                MouseArea {
                    id: orphanMouse
                    anchors.fill: parent
                    onClicked: root.runAction("orphans", ["pkexec", "sh", "-c", "pacman -Qdtq | pacman -Rns --noconfirm -"])
                }
            }

            // 3. Vacuum Systemd Logs
            Rectangle {
                id: logsButton
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: logsMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                border.color: root.runningTask === "logs" ? Theme.red : Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Text { text: "Vacuum Systemd Logs"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Cap system logs size to 100M"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true }
                }

                MouseArea {
                    id: logsMouse
                    anchors.fill: parent
                    onClicked: root.runAction("logs", ["pkexec", "journalctl", "--vacuum-size=100M"])
                }
            }

            // 4. SSD Trim Sectors
            Rectangle {
                id: trimButton
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: trimMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                border.color: root.runningTask === "trim" ? Theme.red : Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Text { text: "SSD Trim Optimization"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Run fstrim across mounts"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true }
                }

                MouseArea {
                    id: trimMouse
                    anchors.fill: parent
                    onClicked: root.runAction("trim", ["pkexec", "fstrim", "-va"])
                }
            }

            // 5. Flatpak Purge
            Rectangle {
                id: flatpakButton
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: flatpakMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                border.color: root.runningTask === "flatpak" ? Theme.red : Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Text { text: "Flatpak Pruning"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Update & clean unused Flatpaks"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true }
                }

                MouseArea {
                    id: flatpakMouse
                    anchors.fill: parent
                    onClicked: root.runAction("flatpak", ["sh", "-c", "flatpak update -y && flatpak uninstall --unused -y"])
                }
            }

            // 6. Pacman DB Sync
            Rectangle {
                id: syncButton
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: syncMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                border.color: root.runningTask === "sync" ? Theme.red : Theme.border
                border.width: 1
                
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4
                    Text { text: "Sync Repositories"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Download latest package databases"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                    Item { Layout.fillHeight: true }
                }

                MouseArea {
                    id: syncMouse
                    anchors.fill: parent
                    onClicked: root.runAction("sync", ["pkexec", "pacman", "-Sy"])
                }
            }
        }

        Item { height: 20 }
        }
    }
    // Smooth Scrollbar with coordinate-mapping drag physics

    Scrollbar {

        target: pageFlickable

        topMargin: 80

    }
}
