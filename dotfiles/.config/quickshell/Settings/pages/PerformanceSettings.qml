import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string activeProfile: "balanced"
    property string cpuName: "Loading..."

    Process { 
        id: performanceAction 
        stdout: StdioCollector {
            onStreamFinished: {
                getProfile.running = false
                getProfile.running = true
            }
        }
    }

    function runAction(cmd) {
        performanceAction.running = false
        performanceAction.command = cmd
        performanceAction.running = true
    }

    // Get current profile
    Process {
        id: getProfile
        command: ["sh", "-c", "busctl get-property net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile | cut -d' ' -f2 | tr -d '\"'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.activeProfile = text.trim()
        }
    }

    // Get CPU info
    Process {
        command: ["sh", "-c", "grep 'model name' /proc/cpuinfo | head -n1 | cut -d: -f2"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.cpuName = text.trim()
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
            spacing: 24

        Column {
            spacing: 4
            Layout.fillWidth: true
            Text { text: "Performance & Energy"; font.pixelSize: 14; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
            Text { 
                text: root.cpuName
                font.pixelSize: 10
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                elide: Text.ElideRight
                width: parent.width
            }
        }

        // Power Profiles
        Rectangle {
            Layout.fillWidth: true
            height: 100
            radius: 10
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                Text { text: "Power Profile"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    
                    Repeater {
                        model: ["performance", "balanced", "power-saver"]
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 36
                            radius: 6
                            color: root.activeProfile === modelData ? Theme.redBg : Theme.bgSecondary
                            border.color: root.activeProfile === modelData ? Theme.red : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                font.pixelSize: 11
                                font.bold: root.activeProfile === modelData
                                color: root.activeProfile === modelData ? Theme.fg : Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                onTapped: {
                                    root.runAction(["busctl", "set-property", "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles", "ActiveProfile", "s", modelData])
                                }
                            }
                        }
                    }
                }
            }
        }

        // Resource Monitoring
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 16

            Text { text: "Resource Utilization"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }

            // CPU Bar
            Column {
                Layout.fillWidth: true
                spacing: 8
                Row {
                    width: parent.width
                    Text { text: "CPU Load"; font.pixelSize: 11; color: Theme.fg; font.family: Theme.fontFamily }
                    Item { width: 10; height: 1 }
                    Text { text: SystemStats.cpu + "%"; font.pixelSize: 11; color: Theme.red; font.family: Theme.fontFamily; font.bold: true }
                }
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Theme.bgTertiary
                    Rectangle {
                        width: (parent.width * SystemStats.cpu) / 100
                        height: parent.height
                        radius: 4
                        color: Theme.red
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }
            }

            // RAM Bar
            Column {
                Layout.fillWidth: true
                spacing: 8
                Row {
                    width: parent.width
                    Text { text: "Memory Usage"; font.pixelSize: 11; color: Theme.fg; font.family: Theme.fontFamily }
                    Item { width: 10; height: 1 }
                    Text { text: SystemStats.ram + "%"; font.pixelSize: 11; color: Theme.red; font.family: Theme.fontFamily; font.bold: true }
                }
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Theme.bgTertiary
                    Rectangle {
                        width: (parent.width * SystemStats.ram) / 100
                        height: parent.height
                        radius: 4
                        color: Theme.red
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }
            }

            // GPU Bar (NEW FEATURE!)
            Column {
                Layout.fillWidth: true
                spacing: 8
                Row {
                    width: parent.width
                    Text { text: "GPU Load"; font.pixelSize: 11; color: Theme.fg; font.family: Theme.fontFamily }
                    Item { width: 10; height: 1 }
                    Text { text: SystemStats.gpu + "%"; font.pixelSize: 11; color: Theme.red; font.family: Theme.fontFamily; font.bold: true }
                }
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Theme.bgTertiary
                    Rectangle {
                        width: (parent.width * SystemStats.gpu) / 100
                        height: parent.height
                        radius: 4
                        color: Theme.red
                        Behavior on width { NumberAnimation { duration: 300 } }
                    }
                }
            }

            // System Temperatures (NEW FEATURE!)
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Layout.topMargin: 8

                // CPU Temp Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 50
                    radius: 8
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        Text { text: "󰏈"; font.pixelSize: 18; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 1
                            Text { text: "CPU Temp"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: SystemStats.cpuTemp + "°C"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }
                }

                // GPU Temp Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 50
                    radius: 8
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 10

                        Text { text: "󰢮"; font.pixelSize: 18; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 1
                            Text { text: "GPU Temp"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: SystemStats.gpuTemp + "°C"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }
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
