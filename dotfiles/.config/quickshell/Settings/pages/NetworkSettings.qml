import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Wi-Fi properties
    property bool wifiEnabled: false
    property bool scanning: false
    property var wifiNetworks: []

    // Ethernet properties
    property var ethernetDevices: []

    // VPN properties
    property var vpns: []

    // Connection modal state
    property bool showPasswordModal: false
    property string selectedSsid: ""
    property string connectionStatus: ""
    property string connectionMessage: ""

    // Check wifi radio power status
    Process {
        id: checkWifiRadio
        command: ["nmcli", "radio", "wifi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = text.trim() === "enabled"
            }
        }
    }

    // Toggle wifi radio power
    Process {
        id: toggleWifiRadio
        stdout: StdioCollector {
            onStreamFinished: {
                checkWifiRadio.running = false
                checkWifiRadio.running = true
                if (root.wifiEnabled) {
                    root.scanWifi()
                } else {
                    root.wifiNetworks = []
                }
            }
        }
    }

    function toggleWifi(enable) {
        toggleWifiRadio.running = false
        toggleWifiRadio.command = ["nmcli", "radio", "wifi", enable ? "on" : "off"]
        toggleWifiRadio.running = true
    }

    // Wi-Fi Access Points Scanner
    Process {
        id: wifiListScanner
        command: ["nmcli", "-t", "-f", "SSID,SIGNAL,SECURITY,ACTIVE", "device", "wifi", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.wifiEnabled) {
                    root.wifiNetworks = []
                    root.scanning = false
                    return
                }

                let lines = text.trim().split("\n")
                let results = []
                let ssidsSeen = {} // deduplicate SSID

                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim()
                    if (line === "") continue

                    // Parse nmcli -t colon-escaped string safely
                    let cleanLine = line.replace(/\\:/g, "__COLON__")
                    let parts = cleanLine.split(":")
                    if (parts.length >= 4) {
                        let ssid = parts[0].replace(/__COLON__/g, ":").trim()
                        if (ssid === "") continue

                        let signal = parseInt(parts[1]) || 0
                        let security = parts[2].replace(/__COLON__/g, ":").trim()
                        let active = parts[3] === "yes"

                        // Deduplicate: active first, or stronger signal
                        if (ssidsSeen[ssid] !== undefined) {
                            let existing = results[ssidsSeen[ssid]]
                            if (active || (!existing.active && signal > existing.signal)) {
                                results[ssidsSeen[ssid]] = {
                                    ssid: ssid,
                                    signal: signal,
                                    security: security,
                                    active: active
                                }
                            }
                        } else {
                            ssidsSeen[ssid] = results.length
                            results.push({
                                ssid: ssid,
                                signal: signal,
                                security: security,
                                active: active
                            })
                        }
                    }
                }

                // Sort: active network first, then by signal strength
                results.sort((a, b) => {
                    if (a.active !== b.active) return a.active ? -1 : 1
                    return b.signal - a.signal
                })

                root.wifiNetworks = results
                root.scanning = false
            }
        }
    }

    // Trigger Wi-Fi scan
    Process {
        id: wifiRescanner
        command: ["nmcli", "device", "wifi", "rescan"]
        stdout: StdioCollector {
            onStreamFinished: {
                wifiListScanner.running = false
                wifiListScanner.running = true
            }
        }
    }

    function scanWifi() {
        if (!root.wifiEnabled) return
        if (root.scanning) return
        root.scanning = true
        wifiRescanner.running = false
        wifiRescanner.running = true
    }

    // Connect to Wi-Fi connection
    Process {
        id: wifiConnector
        stdout: StdioCollector {
            onStreamFinished: {
                let output = text.trim()
                if (output.includes("successfully activated") || output.includes("success") || output === "") {
                    root.connectionStatus = "Success"
                    root.connectionMessage = "Connected successfully!"
                    root.scanWifi()
                    closeTimer.start()
                } else {
                    root.connectionStatus = "Error"
                    root.connectionMessage = output || "Connection failed. Please check password."
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    root.connectionStatus = "Error"
                    root.connectionMessage = text.trim()
                }
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 1500
        running: false
        repeat: false
        onTriggered: {
            root.showPasswordModal = false
            root.connectionStatus = ""
            root.connectionMessage = ""
            passwordInput.text = ""
        }
    }

    // Ethernet status fetcher
    Process {
        id: ethernetInfoFetcher
        command: ["sh", "-c", "nmcli -t -f DEVICE,TYPE,STATE device | while IFS=: read -r dev type state; do if [ \"$type\" = \"ethernet\" ] && [ \"$state\" = \"connected\" ]; then ip=$(nmcli -g IP4.ADDRESS device show \"$dev\" | head -n1 | cut -d/ -f1); speed=$(cat /sys/class/net/\"$dev\"/speed 2>/dev/null); echo \"$dev:$ip:$speed\"; fi; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n")
                let eths = []
                lines.forEach(line => {
                    let parts = line.split(":")
                    if (parts.length >= 3 && parts[0] !== "") {
                        eths.push({
                            device: parts[0],
                            ip: parts[1] || "N/A",
                            speed: parts[2] ? parts[2] + " Mbps" : "Unknown"
                        })
                    }
                })
                root.ethernetDevices = eths
            }
        }
    }

    // VPN connection list fetcher
    Process {
        id: vpnFetcher
        command: ["sh", "-c", "nmcli -t -f NAME,UUID,TYPE,ACTIVE connection show | grep :vpn: || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n")
                let list = []
                lines.forEach(line => {
                    let parts = line.split(":")
                    if (parts.length >= 4) {
                        list.push({
                            name: parts[0],
                            uuid: parts[1],
                            active: parts[3] === "yes"
                        })
                    }
                })
                root.vpns = list
            }
        }
    }

    // Toggle VPN state
    Process {
        id: vpnToggleAction
        stdout: StdioCollector {
            onStreamFinished: {
                vpnFetcher.running = false
                vpnFetcher.running = true
            }
        }
    }

    function toggleVpn(uuid, active) {
        vpnToggleAction.running = false
        if (active) {
            vpnToggleAction.command = ["nmcli", "connection", "down", uuid]
        } else {
            vpnToggleAction.command = ["nmcli", "connection", "up", uuid]
        }
        vpnToggleAction.running = true
    }

    // Global poll timer
    Timer {
        id: pollTimer
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            checkWifiRadio.running = false
            checkWifiRadio.running = true
            ethernetInfoFetcher.running = false
            ethernetInfoFetcher.running = true
            vpnFetcher.running = false
            vpnFetcher.running = true

            if (root.wifiEnabled && !root.scanning) {
                wifiListScanner.running = false
                wifiListScanner.running = true
            }
        }
    }

    Component.onCompleted: {
        root.scanWifi()
    }

    onWifiEnabledChanged: {
        if (root.wifiEnabled) {
            root.scanWifi()
        } else {
            root.wifiNetworks = []
        }
    }

    // Premium Scrollable Layout
    Flickable {
        id: networkList
        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 60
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
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            spacing: 28

            // Header Section
            Column {
                spacing: 6
                Text {
                    text: "Network Manager"
                    font.pixelSize: 18
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }
                Text {
                    text: "Manage your Wi-Fi, Ethernet, and VPN connections."
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }
            }

            // Wi-Fi Power Toggle Card
            Rectangle {
                Layout.fillWidth: true
                height: 70
                radius: 12
                color: root.wifiEnabled ? Theme.redBg : Theme.bgTertiary
                border.color: root.wifiEnabled ? Theme.red : Theme.border
                border.width: 1

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 16

                    Text {
                        text: "󰖩"
                        font.pixelSize: 24
                        color: root.wifiEnabled ? Theme.red : Theme.fgMuted
                    }

                    Column {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "Wi-Fi Network"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }
                        Text {
                            text: root.wifiEnabled ? "Active & Scanning" : "Disabled"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                    }

                    // Elegant Switch
                    Rectangle {
                        width: 44
                        height: 24
                        radius: 12
                        color: root.wifiEnabled ? Theme.redBg : Theme.bgSecondary
                        border.color: root.wifiEnabled ? Theme.red : Theme.border
                        border.width: 1

                        Rectangle {
                            x: root.wifiEnabled ? 22 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 20
                            height: 20
                            radius: 10
                            color: root.wifiEnabled ? Theme.red : Theme.fgDark
                            Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
                        }

                        TapHandler {
                            onTapped: {
                                root.toggleWifi(!root.wifiEnabled)
                            }
                        }
                    }
                }
            }

            // Wi-Fi Access Points Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: root.wifiEnabled

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Available Wireless Networks"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                    Item { Layout.fillWidth: true }

                    // Elegant scan button
                    Rectangle {
                        id: scanButton
                        width: 80
                        height: 26
                        radius: 6
                        color: root.scanning ? Theme.bgTertiary : (scanHover.hovered ? Theme.redBg : Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.08))
                        border.color: root.scanning ? Theme.border : Theme.red
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            anchors.centerIn: parent
                            text: root.scanning ? "Scanning..." : "Scan"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler { id: scanHover }
                        TapHandler { onTapped: root.scanWifi() }
                    }
                }

                // Wifi List Repeater
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.wifiNetworks.length > 0

                    Repeater {
                        model: root.wifiNetworks
                        delegate: Rectangle {
                            id: wifiCard
                            Layout.fillWidth: true
                            height: 52
                            radius: 10
                            color: modelData.active ? Theme.redBg : (wifiCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                            border.color: modelData.active ? Theme.red : (wifiCardHover.hovered ? Theme.borderActive : Theme.border)
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 14

                                // Graphical signal strength indicator
                                Row {
                                    spacing: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    Repeater {
                                        model: 4
                                        Rectangle {
                                            width: 3
                                            height: (index + 1) * 3 + 2
                                            radius: 1
                                            color: (modelData.signal >= (index + 1) * 25 - 10)
                                                ? (modelData.active ? Theme.red : Theme.fg)
                                                : Theme.fgDark
                                        }
                                    }
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: modelData.ssid
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.active ? "Connected" : "Signal: " + modelData.signal + "%" + (modelData.security !== "" ? " • Secure" : " • Open")
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }
                                }

                                // Security Lock
                                Text {
                                    text: "󰌾"
                                    font.pixelSize: 14
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    visible: modelData.security !== ""
                                }

                                // Active network badge
                                Rectangle {
                                    visible: modelData.active
                                    width: 58
                                    height: 18
                                    radius: 9
                                    color: Theme.red

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Active"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: "white"
                                        font.family: Theme.fontFamily
                                    }
                                }
                            }

                            HoverHandler { id: wifiCardHover }
                            TapHandler {
                                onTapped: {
                                    if (modelData.active) return

                                    if (modelData.security === "") {
                                        root.connectionStatus = "Connecting"
                                        root.connectionMessage = "Connecting to open network..."
                                        root.selectedSsid = modelData.ssid
                                        root.showPasswordModal = true
                                        wifiConnector.running = false
                                        wifiConnector.command = ["nmcli", "device", "wifi", "connect", modelData.ssid]
                                        wifiConnector.running = true
                                    } else {
                                        root.selectedSsid = modelData.ssid
                                        root.connectionStatus = ""
                                        root.connectionMessage = ""
                                        passwordInput.text = ""
                                        root.showPasswordModal = true
                                        passwordInput.forceActiveFocus()
                                    }
                                }
                            }
                        }
                    }
                }

                // Empty state if no access points detected
                Rectangle {
                    Layout.fillWidth: true
                    height: 80
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    visible: root.wifiNetworks.length === 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        Text {
                            text: "󰖪"
                            font.pixelSize: 32
                            color: Theme.fgDark
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: root.scanning ? "Scanning for Networks..." : "No Networks Found"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                            Text {
                                text: root.scanning ? "Searching nearby wireless access points." : "Ensure your Wi-Fi device is connected and retry scanning."
                                font.pixelSize: 10
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }
                        }
                    }
                }
            }

            // Ethernet Connection Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Ethernet Connections"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Repeater {
                    model: root.ethernetDevices.length > 0 ? root.ethernetDevices : [{device: "Ethernet", ip: "Disconnected", speed: "No link", inactive: true}]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 70
                        radius: 10
                        color: modelData.inactive ? Theme.bgTertiary : Theme.bgSecondary
                        border.color: modelData.inactive ? Theme.border : Theme.redBg
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 16

                            Text {
                                text: "󰈀"
                                font.pixelSize: 28
                                color: modelData.inactive ? Theme.fgDark : Theme.red
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 4
                                Text {
                                    text: modelData.device
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }
                                Text {
                                    text: modelData.inactive ? "No ethernet connection detected." : "IP: " + modelData.ip + " • Speed: " + modelData.speed
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }
                            }

                            Rectangle {
                                width: 72
                                height: 22
                                radius: 11
                                color: modelData.inactive ? Theme.bgSecondary : Theme.redBg
                                border.color: modelData.inactive ? Theme.border : Theme.red
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.inactive ? "Inactive" : "Connected"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: modelData.inactive ? Theme.fgMuted : Theme.red
                                    font.family: Theme.fontFamily
                                }
                            }
                        }
                    }
                }
            }

            // VPN Connections Manager Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Virtual Private Networks (VPN)"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.vpns.length > 0

                    Repeater {
                        model: root.vpns
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 60
                            radius: 10
                            color: modelData.active ? Theme.redBg : Theme.bgSecondary
                            border.color: modelData.active ? Theme.red : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 16
                                spacing: 16

                                Text {
                                    text: "󰦝"
                                    font.pixelSize: 24
                                    color: modelData.active ? Theme.red : Theme.fgMuted
                                }

                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Text {
                                        text: modelData.name
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: modelData.active ? "Status: Connected" : "Status: Disconnected"
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }
                                }

                                // Toggle Switch
                                Rectangle {
                                    width: 44
                                    height: 24
                                    radius: 12
                                    color: modelData.active ? Theme.redBg : Theme.bgSecondary
                                    border.color: modelData.active ? Theme.red : Theme.border
                                    border.width: 1

                                    Rectangle {
                                        x: modelData.active ? 22 : 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 20
                                        height: 20
                                        radius: 10
                                        color: modelData.active ? Theme.red : Theme.fgDark
                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.toggleVpn(modelData.uuid, modelData.active)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Placeholder if no VPNs
                Rectangle {
                    Layout.fillWidth: true
                    height: 80
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    visible: root.vpns.length === 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        Text {
                            text: "󰘾"
                            font.pixelSize: 32
                            color: Theme.fgDark
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: "No Configured VPNs"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                            Text {
                                text: "Configure a VPN using connection settings or nmcli."
                                font.pixelSize: 10
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }
                        }
                    }
                }
            }

            Item { height: 10 }
        }
    }

    // Sleek overlay for locked Wi-Fi connection capturing TextInput
    Rectangle {
        id: passwordModal
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: root.showPasswordModal
        z: 100

        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (root.connectionStatus !== "Connecting") {
                    root.showPasswordModal = false
                }
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: 340
            height: 220
            radius: 12
            color: Theme.bgSecondary
            border.color: Theme.border
            border.width: 1

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 16

                Column {
                    Layout.fillWidth: true
                    spacing: 4
                    Text {
                        text: "Connect to Wi-Fi"
                        font.pixelSize: 15
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                    Text {
                        text: root.selectedSsid
                        font.pixelSize: 12
                        color: Theme.red
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Password"
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 6
                        color: Theme.bgTertiary
                        border.color: passwordInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: passwordInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            echoMode: TextInput.Password
                            focus: true
                            verticalAlignment: TextInput.AlignVCenter

                            Text {
                                text: "Enter Wi-Fi password..."
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                visible: passwordInput.text === "" && !passwordInput.activeFocus
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.connectionMessage
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                    color: root.connectionStatus === "Error" ? "#ff4444" : (root.connectionStatus === "Success" ? Theme.green : Theme.fgMuted)
                    visible: root.connectionMessage !== ""
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 12
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                if (root.connectionStatus !== "Connecting") {
                                    root.showPasswordModal = false
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: root.connectionStatus === "Connecting" ? Theme.bgTertiary : Theme.red

                        Text {
                            anchors.centerIn: parent
                            text: root.connectionStatus === "Connecting" ? "Connecting..." : "Connect"
                            font.pixelSize: 12
                            font.bold: true
                            color: root.connectionStatus === "Connecting" ? Theme.fgMuted : "white"
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            enabled: root.connectionStatus !== "Connecting"
                            onTapped: {
                                root.connectionStatus = "Connecting"
                                root.connectionMessage = "Initiating connection..."
                                wifiConnector.running = false
                                wifiConnector.command = ["nmcli", "device", "wifi", "connect", root.selectedSsid, "password", passwordInput.text]
                                wifiConnector.running = true
                            }
                        }
                    }
                }
            }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: networkList
        topMargin: 80
    }
}
