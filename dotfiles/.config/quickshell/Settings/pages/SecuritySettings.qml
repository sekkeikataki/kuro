import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property bool ufwActive: false
    property string ufwStatusStr: "Inactive"
    property string activeLSMs: "capability, landlock, yama"
    property bool coreDumpsEnabled: false

    ListModel { id: firewallRulesModel }
    ListModel { id: listeningPortsModel }

    Process {
        id: securityAction
        stdout: StdioCollector {
            onStreamFinished: {
                refreshTimer.running = true
            }
        }
    }

    function runAction(cmd) {
        securityAction.running = false
        securityAction.command = cmd
        securityAction.running = true
    }

    Timer {
        id: refreshTimer
        interval: 300
        running: false
        repeat: false
        onTriggered: queryState()
    }

    function queryState() {
        checkUfw.running = false; checkUfw.running = true
        checkLSM.running = false; checkLSM.running = true
        checkPorts.running = false; checkPorts.running = true
    }

    // Check UFW status
    Process {
        id: checkUfw
        command: ["systemctl", "is-active", "ufw"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let active = text.trim() === "active"
                root.ufwActive = active
                root.ufwStatusStr = active ? "PROTECTED (Active)" : "EXPOSED (Inactive)"
                if (active) {
                    checkUfwRules.running = false
                    checkUfwRules.running = true
                } else {
                    firewallRulesModel.clear()
                }
            }
        }
    }

    // Check detailed rules (needs pkexec, will query only if active)
    Process {
        id: checkUfwRules
        command: ["pkexec", "ufw", "status", "numbered"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                firewallRulesModel.clear()
                try {
                    let lines = text.trim().split("\n")
                    lines.forEach(line => {
                        let l = line.trim()
                        if (l.startsWith("[") && l.includes("]")) {
                            let match = l.match(/^\[\s*(\d+)\]\s+(.*?)\s+(ALLOW|DENY|LIMIT)\s+(IN|OUT)?\s*(.*?)$/i)
                            if (match) {
                                firewallRulesModel.append({
                                    num: match[1],
                                    port: match[2].trim(),
                                    action: match[3].toUpperCase(),
                                    direction: match[4] ? match[4].trim() : "IN",
                                    source: match[5] ? match[5].trim() : "Anywhere"
                                })
                            } else {
                                // Fallback simplified parse
                                let parts = l.replace(/\[\s*\d+\s*\]/, "").trim().split(/\s{2,}/)
                                if (parts.length >= 2) {
                                    firewallRulesModel.append({
                                        num: "Rule",
                                        port: parts[0],
                                        action: parts[1].includes("ALLOW") ? "ALLOW" : "DENY",
                                        direction: "IN",
                                        source: parts[2] || "Anywhere"
                                    })
                                }
                            }
                        }
                    })
                } catch (e) {}
            }
        }
    }

    // Check Linux Security Modules (LSM)
    Process {
        id: checkLSM
        command: ["cat", "/sys/kernel/security/lsm"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let modules = text.trim()
                if (modules !== "") root.activeLSMs = modules
            }
        }
    }

    // Check Listening Sockets
    Process {
        id: checkPorts
        command: ["ss", "-tuln"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                listeningPortsModel.clear()
                try {
                    let lines = text.trim().split("\n")
                    // Skip header
                    for (let i = 1; i < lines.length; i++) {
                        let parts = lines[i].trim().split(/\s+/)
                        if (parts.length >= 5) {
                            let type = parts[0].toUpperCase()
                            let state = parts[1].toUpperCase()
                            let localAddr = parts[4]
                            
                            // Parse Port
                            let portIdx = localAddr.lastIndexOf(":")
                            let port = localAddr.substring(portIdx + 1)
                            let addr = localAddr.substring(0, portIdx)
                            
                            // Identify common services
                            let label = "Unknown Service"
                            if (port === "22") label = "SSH Daemon"
                            else if (port === "80") label = "HTTP Web Server"
                            else if (port === "443") label = "HTTPS Secure Web Server"
                            else if (port === "5432") label = "PostgreSQL Database"
                            else if (port === "11434") label = "Ollama Local AI API"
                            else if (port === "27036" || port === "27060") label = "Steam Client"
                            else if (port === "631") label = "CUPS Printing Service"
                            else if (port === "53" || port === "5353") label = "DNS / MDNS multicast"

                            // Skip redundant loopbacks to keep list clean
                            if (addr.startsWith("[::1]") || addr.startsWith("127.0.0.1")) {
                                if (port !== "11434" && port !== "5432" && port !== "631") continue
                            }

                            listeningPortsModel.append({
                                type: type,
                                port: port,
                                addr: addr === "*" || addr === "0.0.0.0" || addr === "[::]" ? "All Interfaces" : addr,
                                service: label
                            })
                        }
                    }
                } catch (e) {}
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
                text: "Security & Protection Dashboard"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // FIREWALL STATUS CARD
            Rectangle {
                Layout.fillWidth: true
                height: 100
                radius: 12
                color: Theme.bgTertiary
                border.color: root.ufwActive ? Theme.green : Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 50
                        height: 50
                        radius: 25
                        color: root.ufwActive ? "#153315" : "#3b1a1a"
                        
                        Text {
                            anchors.centerIn: parent
                            text: "󰒃"
                            font.pixelSize: 22
                            color: root.ufwActive ? Theme.green : Theme.red
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "UFW Network Firewall"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Status: " + root.ufwStatusStr
                            font.pixelSize: 11
                            font.bold: true
                            color: root.ufwActive ? Theme.green : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                        
                        Text {
                            text: "Controls incoming network sockets to shield system ports."
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }

                    Rectangle {
                        width: 100
                        height: 30
                        radius: 6
                        color: root.ufwActive ? Theme.bgSecondary : Theme.redBg
                        border.color: root.ufwActive ? Theme.border : Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: root.ufwActive ? "Turn Off" : "Turn On"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                if (root.ufwActive) {
                                    root.runAction(["pkexec", "ufw", "disable"])
                                } else {
                                    root.runAction(["pkexec", "ufw", "enable"])
                                }
                            }
                        }
                    }
                }
            }

            // FIREWALL ADVANCED RULES GRID
            Text {
                text: "Active Network Rules & Access Control"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                visible: root.ufwActive
            }

            Rectangle {
                Layout.fillWidth: true
                height: 180
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.ufwActive

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Authorized Sockets"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Item { Layout.fillWidth: true }
                        // Quick Rule Buttons
                        Rectangle {
                            height: 24; width: 90; radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "+ Allow SSH (22)"; font.pixelSize: 9; color: Theme.fg; font.family: Theme.fontFamily }
                            TapHandler { onTapped: root.runAction(["pkexec", "ufw", "allow", "22"]) }
                        }
                        Rectangle {
                            height: 24; width: 90; radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1
                            Text { anchors.centerIn: parent; text: "+ Allow Web (80)"; font.pixelSize: 9; color: Theme.fg; font.family: Theme.fontFamily }
                            TapHandler { onTapped: root.runAction(["pkexec", "ufw", "allow", "80"]) }
                        }
                    }

                    ListView {
                        id: rulesList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: firewallRulesModel
                        delegate: Rectangle {
                            width: rulesList.width
                            height: 28
                            radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Text { text: model.action === "ALLOW" ? "󰄲" : "󰂭"; font.pixelSize: 11; color: model.action === "ALLOW" ? Theme.green : Theme.red }
                                Text { text: "Port/Service: " + model.port; font.pixelSize: 10; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: "Dir: " + model.direction; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Text { text: "Source: " + model.source; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: "✕ Delete"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                TapHandler {
                                    onTapped: {
                                        root.runAction(["pkexec", "ufw", "delete", model.num])
                                    }
                                }
                            }
                        }
                    }
                    
                    Text {
                        visible: firewallRulesModel.count === 0
                        text: "No active rules found. Defaulting to block all incoming traffic."
                        font.pixelSize: 9
                        font.italic: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }
                }
            }

            // LSM SANDBOXING STATUS
            Text {
                text: "Kernel Sandbox & LSM Integrity"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    RowLayout {
                        spacing: 8
                        Text { text: "󰞯"; font.pixelSize: 18; color: Theme.red }
                        ColumnLayout {
                            spacing: 1
                            Text { text: "Linux Security Modules (LSM)"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: root.activeLSMs; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Save Storage (Disable Core Dumps)"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: "Stops writing massive crash dumps to disk to free space"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 40; height: 20; radius: 10
                            color: root.coreDumpsEnabled ? Theme.redBg : Theme.bgSecondary
                            border.color: root.coreDumpsEnabled ? Theme.red : Theme.border
                            border.width: 1
                            Rectangle {
                                x: root.coreDumpsEnabled ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: root.coreDumpsEnabled ? Theme.red : Theme.fgDark
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            TapHandler {
                                onTapped: {
                                    root.coreDumpsEnabled = !root.coreDumpsEnabled
                                    let limit = root.coreDumpsEnabled ? "unlimited" : "0"
                                    root.runAction(["pkexec", "sh", "-c", "echo '* hard core " + limit + "' > /etc/security/limits.d/99-coredumps.conf"])
                                }
                            }
                        }
                    }
                }
            }

            // NETWORK PORT AUDIT (Premium visual listening sockets)
            Text {
                text: "Network Sockets Audit (Listening Services)"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 180
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10

                    Text { text: "Active Sockets Listeners"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }

                    ListView {
                        id: portsList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: listeningPortsModel
                        delegate: Rectangle {
                            width: portsList.width
                            height: 32
                            radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    width: 16; height: 16; radius: 3
                                    color: model.type === "TCP" ? "#1e2e4a" : "#2a1e4a"
                                    Text { anchors.centerIn: parent; text: model.type; font.pixelSize: 7; font.bold: true; color: model.type === "TCP" ? "#38bdf8" : "#c084fc" }
                                }

                                Text { text: "Port " + model.port; font.pixelSize: 10; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: model.service; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: model.addr; font.pixelSize: 8; color: Theme.fgDark; font.family: Theme.fontFamily }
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
