import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string hostname: ""
    property string cpu: ""
    property string ram: ""
    property string gpu: ""
    property string os: ""
    property string kernel: ""
    property bool copied: false

    // Load specs on startup using printf JSON generator
    Process {
        id: specLoader
        command: [
            "sh", "-c", 
            "printf '{\n  \"hostname\": \"%s\",\n  \"cpu\": \"%s\",\n  \"ram\": \"%s\",\n  \"gpu\": \"%s\",\n  \"os\": \"%s\",\n  \"kernel\": \"%s\"\n}\n' \"$(cat /etc/hostname)\" \"$(lscpu | grep 'Model name' | cut -d: -f2 | xargs)\" \"$(free -h | awk '/^Mem:/ {print $2}')\" \"$(lspci | grep -iE 'vga|3d' | cut -d: -f3 | head -n 1 | xargs)\" \"$(grep PRETTY_NAME /etc/os-release | cut -d= -f2 | tr -d '\"')\" \"$(uname -r)\""
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text);
                    root.hostname = data.hostname;
                    root.cpu = data.cpu;
                    root.ram = data.ram;
                    root.gpu = data.gpu;
                    root.os = data.os;
                    root.kernel = data.kernel;
                    
                    hostnameInput.text = data.hostname;
                } catch (e) {
                    console.log("Specs parse error: " + e);
                }
            }
        }
    }

    // Rename PC process using pkexec
    Process {
        id: renameProcess
        stdout: StdioCollector {
            onStreamFinished: {
                // Refresh specifications
                specLoader.running = false;
                specLoader.running = true;
            }
        }
    }

    // Spec clipboard copier process
    Process {
        id: specCopier
    }

    Timer {
        id: copyFeedbackTimer
        interval: 2000
        onTriggered: root.copied = false;
    }

    function renameDevice(newName) {
        if (newName.trim() === "" || newName.trim() === root.hostname) return;
        renameProcess.running = false;
        renameProcess.command = ["pkexec", "hostnamectl", "set-hostname", newName.trim()];
        renameProcess.running = true;
    }

    function copySpecs() {
        let specStr = "Device Specifications:\n" +
                      "----------------------\n" +
                      "Device Name:   " + root.hostname + "\n" +
                      "Processor:     " + root.cpu + "\n" +
                      "Installed RAM: " + root.ram + "\n" +
                      "Graphics Card: " + root.gpu + "\n" +
                      "OS Edition:    " + root.os + "\n" +
                      "Kernel:        " + root.kernel;

        let escaped = specStr.replace(/'/g, "'\\''");
        specCopier.running = false;
        specCopier.command = ["sh", "-c", "printf '%s' '" + escaped + "' | wl-copy"];
        specCopier.running = true;
        
        root.copied = true;
        copyFeedbackTimer.restart();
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
            spacing: 16

        // Device header card
        Rectangle {
            Layout.fillWidth: true
            height: 100
            radius: 12
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 16

                Rectangle {
                    width: 50
                    height: 50
                    radius: 25
                    color: Theme.redBg
                    
                    Text {
                        anchors.centerIn: parent
                        text: "󰍹"
                        font.pixelSize: 22
                        color: Theme.red
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: root.hostname ? root.hostname : "Loading host..."
                        font.pixelSize: 18
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.os + " • " + root.kernel
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                }
            }
        }

        // Specifications List and Rename Panel
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: innerCol.implicitHeight + 32
            radius: 12
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1
            clip: true

            ColumnLayout {
                id: innerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12

                // Section Title: Rename PC
                Text {
                    text: "Device Rename Utility"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Hostname Input
                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: 8
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        TextInput {
                            id: hostnameInput
                            anchors.fill: parent
                            anchors.margins: 10
                            color: Theme.fg
                            font.pixelSize: 12
                            font.family: Theme.fontFamily
                            selectByMouse: true
                            
                            Text {
                                text: "Enter new PC hostname..."
                                color: Theme.fgDark
                                font.pixelSize: 12
                                font.family: Theme.fontFamily
                                visible: hostnameInput.text === ""
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }

                    // Action Button
                    Rectangle {
                        width: 100
                        height: 38
                        radius: 8
                        color: hostnameInput.text !== root.hostname && hostnameInput.text.trim() !== "" ? Theme.redBg : Theme.bgSecondary
                        border.color: hostnameInput.text !== root.hostname && hostnameInput.text.trim() !== "" ? Theme.red : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Rename PC"
                            font.pixelSize: 11
                            font.bold: true
                            color: hostnameInput.text !== root.hostname && hostnameInput.text.trim() !== "" ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                root.renameDevice(hostnameInput.text);
                            }
                        }
                    }
                }

                // Divider Line
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                    Layout.topMargin: 4
                    Layout.bottomMargin: 4
                }

                // System Specifications
                Text {
                    text: "System Specifications"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                // Specs list items directly
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // CPU Item
                    RowLayout {
                        spacing: 12
                        Text { text: "󰘚"; font.pixelSize: 16; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Processor"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: root.cpu ? root.cpu : "Loading processor model..."; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

                    // RAM Item
                    RowLayout {
                        spacing: 12
                        Text { text: "󰍛"; font.pixelSize: 16; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Installed RAM"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: root.ram ? root.ram : "Loading memory info..."; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }

                    // GPU Item
                    RowLayout {
                        spacing: 12
                        Text { text: "󰢮"; font.pixelSize: 16; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Graphics Card"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: root.gpu ? root.gpu : "Loading graphics controller..."; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

                    // OS Item
                    RowLayout {
                        spacing: 12
                        Text { text: "󰣇"; font.pixelSize: 16; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Operating System"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: root.os ? root.os : "Loading operating system..."; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }

                    // Kernel Item
                    RowLayout {
                        spacing: 12
                        Text { text: "󰒍"; font.pixelSize: 16; color: Theme.red; font.family: Theme.fontFamily }
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Kernel Version"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Text { text: root.kernel ? root.kernel : "Loading kernel version..."; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }
                }

                // Copy specifications row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Layout.topMargin: 8

                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: 8
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "󰆏"
                                font.pixelSize: 14
                                font.family: Theme.fontFamily
                                color: root.copied ? Theme.green : Theme.red
                            }

                            Text {
                                text: root.copied ? "Specifications copied to clipboard!" : "Copy full system specifications"
                                font.pixelSize: 11
                                font.bold: root.copied
                                color: root.copied ? Theme.green : Theme.fg
                                font.family: Theme.fontFamily
                            }
                        }

                        TapHandler {
                            onTapped: root.copySpecs()
                        }
                    }
                }
            }
        }
        }
    }
    // Smooth Scrollbar with coordinate-mapping drag physics

    Scrollbar {

        target: pageFlickable

        topMargin: 80

    }
}
