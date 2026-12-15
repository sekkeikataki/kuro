import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Scope state: false = System, true = User
    property bool isUserScope: false

    // Control action pending state
    property string activeActionUnit: ""
    property string activeActionType: "" // "start", "stop", "restart", "enable", "disable"

    // Selected service for logs bottom sheet
    property string selectedUnit: ""
    property string selectedUnitDescription: ""
    property string selectedUnitActive: ""
    property bool selectedUnitEnabled: false
    property bool logsLoading: false
    property bool showLogsSheet: false

    ListModel { id: criticalModel }
    ListModel { id: otherModel }

    // Helper functions for names and fallback descriptions
    function getDisplayName(name) {
        let mapping = {
            "docker": "Docker Daemon",
            "bluetooth": "Bluetooth Service",
            "NetworkManager": "Network Manager",
            "cups": "CUPS Printer Server",
            "sshd": "SSH Daemon",
            "sddm": "SDDM Login Manager",
            "tailscaled": "Tailscale VPN",
            "systemd-journald": "Systemd Journald",
            "ufw": "UFW Firewall",
            "firewalld": "FirewallD Daemon",
            "pipewire": "PipeWire Audio",
            "pipewire-pulse": "PipeWire PulseAudio",
            "wireplumber": "WirePlumber Session",
            "dunst": "Dunst Notifications",
            "gpg-agent": "GPG Keychain Agent",
            "ssh-agent": "SSH Auth Agent",
            "syncthing": "Syncthing Sync"
        }
        return mapping[name] || name;
    }

    function getFallbackDescription(name) {
        let mapping = {
            "docker": "Manage Linux containers and application virtualization.",
            "bluetooth": "Enables wireless connectivity for Bluetooth peripherals.",
            "NetworkManager": "Network daemon to automatically configure and connect networks.",
            "cups": "Enables document and page printing services.",
            "sshd": "Secure Shell daemon for remote terminal access.",
            "sddm": "Display manager and login screen host.",
            "tailscaled": "Mesh VPN agent to securely interconnect servers and nodes.",
            "systemd-journald": "Collects and manages system logging databases.",
            "ufw": "Manage simple packet filtering firewall rules.",
            "firewalld": "Dynamic firewall daemon with D-Bus support.",
            "pipewire": "Next-generation multimedia processing and routing engine.",
            "pipewire-pulse": "Provides backward compatibility for PulseAudio applications.",
            "wireplumber": "Modular session manager for PipeWire clients.",
            "dunst": "Customizable, lightweight notification server.",
            "gpg-agent": "Cryptographic key agent for GNU Privacy Guard.",
            "ssh-agent": "Manages private keys for public-key authentication.",
            "syncthing": "Continuous, decentralized file synchronization service."
        }
        return mapping[name] || "System service daemon.";
    }

    function isCriticalService(name) {
        let list = isUserScope ? ["pipewire", "pipewire-pulse", "wireplumber", "dunst", "gpg-agent", "ssh-agent", "syncthing"]
                               : ["docker", "bluetooth", "NetworkManager", "cups", "sshd", "sddm", "tailscaled"];
        return list.indexOf(name) !== -1;
    }

    function getCriticalServicesList() {
        if (isUserScope) {
            return ["pipewire", "pipewire-pulse", "wireplumber", "dunst", "gpg-agent", "ssh-agent", "syncthing"];
        } else {
            return ["docker", "bluetooth", "NetworkManager", "cups", "sshd", "sddm", "tailscaled"];
        }
    }

    // Process to load critical services details (show command)
    Process {
        id: criticalGetter
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                criticalModel.clear()
                let lines = text.split("\n")
                let currentItem = null;
                let items = [];

                lines.forEach(line => {
                    line = line.trim();
                    if (line === "") {
                        if (currentItem) {
                            items.push(currentItem);
                            currentItem = null;
                        }
                        return;
                    }
                    
                    let eqIdx = line.indexOf("=")
                    if (eqIdx !== -1) {
                        if (!currentItem) currentItem = {};
                        let key = line.substring(0, eqIdx);
                        let val = line.substring(eqIdx + 1);
                        currentItem[key] = val;
                    }
                });
                if (currentItem) {
                    items.push(currentItem);
                }

                items.forEach(item => {
                    if (item.Id && item.LoadState !== "not-found") {
                        let shortName = item.Id.replace(".service", "")
                        criticalModel.append({
                            name: shortName,
                            displayName: getDisplayName(shortName),
                            description: item.Description || getFallbackDescription(shortName),
                            active: item.ActiveState,
                            enabled: item.UnitFileState === "enabled" || item.UnitFileState === "enabled-runtime"
                        })
                    }
                })
            }
        }
    }

    // Process to load all other services (list-units command)
    Process {
        id: allGetter
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                otherModel.clear()
                let lines = text.trim().split("\n")
                lines.forEach(line => {
                    let parts = line.trim().split(/\s+/)
                    if (parts.length >= 4) {
                        let fullName = parts[0]
                        let name = fullName.replace(".service", "")
                        let load = parts[1]
                        let active = parts[2]
                        let sub = parts[3]
                        let desc = parts.slice(4).join(" ")

                        if (!isCriticalService(name) && name.indexOf("@") === -1) {
                            otherModel.append({
                                name: name,
                                fullName: fullName,
                                load: load,
                                active: active,
                                sub: sub,
                                description: desc || "No description provided."
                            })
                        }
                    }
                })
            }
        }
    }

    // Process to run daemon control actions asynchronously
    Process {
        id: controlProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.activeActionUnit = ""
                root.activeActionType = ""
                root.reloadServices()
                
                // If logs panel is open, update its state and refresh logs
                if (root.showLogsSheet) {
                    singleServiceShow.running = false
                    let showCmd = root.isUserScope ? ["systemctl", "--user", "show"] : ["systemctl", "show"]
                    showCmd = showCmd.concat([root.selectedUnit + ".service", "--property=ActiveState,UnitFileState"])
                    singleServiceShow.command = showCmd
                    singleServiceShow.running = true
                }
            }
        }
    }

    // Quick show process to update the bottom sheet details in real-time
    Process {
        id: singleServiceShow
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n")
                lines.forEach(line => {
                    let eqIdx = line.indexOf("=")
                    if (eqIdx !== -1) {
                        let key = line.substring(0, eqIdx)
                        let val = line.substring(eqIdx + 1)
                        if (key === "ActiveState") root.selectedUnitActive = val
                        else if (key === "UnitFileState") root.selectedUnitEnabled = (val === "enabled" || val === "enabled-runtime")
                    }
                })
                root.fetchLogs()
            }
        }
    }

    // Process to fetch journalctl logs asynchronously
    Process {
        id: journalProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                consoleLogs.text = text.trim() ? text.trim() : "No journal logs found for this service."
                logsLoading = false
            }
        }
    }

    // Master reload function
    function reloadServices() {
        let critList = getCriticalServicesList().map(name => name + ".service");
        
        criticalGetter.running = false
        let critCmd = isUserScope ? ["systemctl", "--user", "show"] : ["systemctl", "show"]
        critCmd = critCmd.concat(critList).concat(["--property=Id,ActiveState,UnitFileState,Description,LoadState"])
        criticalGetter.command = critCmd
        criticalGetter.running = true

        allGetter.running = false
        let allCmd = isUserScope ? ["systemctl", "--user", "list-units", "--type=service", "--all", "--no-legend", "--plain"]
                                 : ["systemctl", "list-units", "--type=service", "--all", "--no-legend", "--plain"]
        allGetter.command = allCmd
        allGetter.running = true
    }

    // Control action trigger
    function runControlAction(action, unitName) {
        activeActionUnit = unitName
        activeActionType = action
        
        controlProcess.running = false
        let args = []
        if (isUserScope) {
            args = ["systemctl", "--user", action, unitName + ".service"]
        } else {
            args = ["systemctl", action, unitName + ".service"]
        }
        controlProcess.command = args
        controlProcess.running = true
    }

    // Logs sheet trigger
    function openLogs(unitName, desc, active, enabled) {
        selectedUnit = unitName
        selectedUnitDescription = desc
        selectedUnitActive = active
        selectedUnitEnabled = enabled
        showLogsSheet = true
        fetchLogs()
    }

    function fetchLogs() {
        logsLoading = true
        consoleLogs.text = "Reading systemd journal logs..."
        journalProcess.running = false
        let args = []
        if (isUserScope) {
            args = ["journalctl", "--user", "-n", "15", "--no-pager", "-u", selectedUnit + ".service"]
        } else {
            args = ["journalctl", "-n", "15", "--no-pager", "-u", selectedUnit + ".service"]
        }
        journalProcess.command = args
        journalProcess.running = true
    }

    Component.onCompleted: {
        reloadServices()
    }

    // Main Layout container with support for unified scrolling
    Flickable {
        id: servicesFlickable
        anchors.fill: parent
        anchors.topMargin: 8
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        contentWidth: width
        contentHeight: mainColumn.implicitHeight + 160
        clip: true
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: mainColumn
            width: parent.width
            spacing: 24

            // Top Header & Title Bar
            RowLayout {
                Layout.fillWidth: true
                
                ColumnLayout {
                    spacing: 2
                    Text {
                        text: "Systemd Services"
                        font.pixelSize: 18
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                    Text {
                        text: "Manage background system and user daemons."
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                }

                Item { Layout.fillWidth: true }

                // Refresh Button
                Rectangle {
                    width: 80
                    height: 28
                    radius: 6
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    
                    Text {
                        anchors.centerIn: parent
                        text: "Refresh"
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                    
                    TapHandler {
                        onTapped: root.reloadServices()
                    }
                }
            }

            // Scope Toggle and Search Box Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                // System vs User Toggle Switch
                Rectangle {
                    id: scopeToggleContainer
                    width: 260
                    height: 36
                    radius: 18
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    
                    Rectangle {
                        id: selectorBg
                        x: root.isUserScope ? 130 : 4
                        y: 4
                        width: 126
                        height: 28
                        radius: 14
                        color: Theme.redBg
                        border.color: Theme.red
                        border.width: 1
                        
                        Behavior on x {
                            NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
                        }
                    }
                    
                    Row {
                        anchors.fill: parent
                        
                        Item {
                            width: 130
                            height: 36
                            
                            Text {
                                anchors.centerIn: parent
                                text: "System Scope"
                                font.pixelSize: 11
                                font.bold: !root.isUserScope
                                color: root.isUserScope ? Theme.fgMuted : Theme.fg
                                font.family: Theme.fontFamily
                            }
                            
                            TapHandler {
                                onTapped: {
                                    root.isUserScope = false
                                    root.reloadServices()
                                }
                            }
                        }
                        
                        Item {
                            width: 130
                            height: 36
                            
                            Text {
                                anchors.centerIn: parent
                                text: "User Scope"
                                font.pixelSize: 11
                                font.bold: root.isUserScope
                                color: root.isUserScope ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                            
                            TapHandler {
                                onTapped: {
                                    root.isUserScope = true
                                    root.reloadServices()
                                }
                            }
                        }
                    }
                }

                // Interactive Search Input
                Rectangle {
                    id: searchBarContainer
                    Layout.fillWidth: true
                    height: 36
                    radius: 10
                    color: Theme.bgSecondary
                    border.color: searchInput.activeFocus ? Theme.red : Theme.border
                    border.width: 1
                    
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        
                        Text {
                            text: "🔍"
                            font.pixelSize: 12
                            color: searchInput.activeFocus ? Theme.red : Theme.fgMuted
                        }
                        
                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            font.pixelSize: 12
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            verticalAlignment: TextInput.AlignVCenter
                            
                            Text {
                                text: "Search daemons..."
                                font.pixelSize: 12
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                visible: searchInput.text === ""
                            }
                        }
                        
                        Text {
                            text: "✕"
                            font.pixelSize: 12
                            color: Theme.fgMuted
                            visible: searchInput.text !== ""
                            TapHandler {
                                onTapped: searchInput.text = ""
                            }
                        }
                    }
                }
            }

            // SECTION 1: Critical Services
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: searchInput.text === ""

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Critical Services"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }
                    Rectangle {
                        height: 1
                        Layout.fillWidth: true
                        color: Theme.border
                    }
                }

                // Vertical List of Curated Critical Services
                Repeater {
                    model: criticalModel
                    delegate: Rectangle {
                        id: critCard
                        width: ListView.view ? ListView.view.width : parent.width
                        Layout.fillWidth: true
                        height: 72
                        radius: 12
                        color: hoverHandlerCrit.hovered ? Theme.bgTertiary : Theme.bgSecondary
                        border.color: root.activeActionUnit === model.name ? Theme.red : hoverHandlerCrit.hovered ? Theme.borderActive : Theme.border
                        border.width: 1
                        
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on border.color { ColorAnimation { duration: 150 } }

                        HoverHandler {
                            id: hoverHandlerCrit
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 14

                            // Pulse Status Indicator
                            Rectangle {
                                width: 84
                                height: 24
                                radius: 12
                                color: model.active === "active" ? Qt.rgba(0.1, 0.8, 0.1, 0.15) : model.active === "failed" ? Theme.redBg : Theme.bgTertiary
                                border.color: model.active === "active" ? Theme.green : model.active === "failed" ? Theme.red : Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    
                                    Rectangle {
                                        width: 8
                                        height: 8
                                        radius: 4
                                        color: model.active === "active" ? Theme.green : model.active === "failed" ? Theme.red : Theme.fgMuted
                                        
                                        SequentialAnimation on opacity {
                                            running: model.active === "active" || model.active === "failed"
                                            loops: Animation.Infinite
                                            NumberAnimation { from: 1.0; to: 0.3; duration: 1000; easing.type: Easing.InOutQuad }
                                            NumberAnimation { from: 0.3; to: 1.0; duration: 1000; easing.type: Easing.InOutQuad }
                                        }
                                    }
                                    
                                    Text {
                                        text: model.active.toUpperCase()
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: model.active === "active" ? Theme.green : model.active === "failed" ? Theme.red : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }
                                }
                            }

                            // Service Meta Data
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: model.displayName
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: model.name + ".service  •  " + (model.enabled ? "Boot Enabled" : "Boot Disabled")
                                    font.pixelSize: 10
                                    color: model.enabled ? Theme.green : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: model.description
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Interactive Actions Panel
                            Row {
                                spacing: 8
                                anchors.verticalCenter: parent.verticalCenter

                                // 1. Logs Button
                                Rectangle {
                                    width: 54
                                    height: 28
                                    radius: 6
                                    color: Theme.bgTertiary
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Logs"
                                        font.pixelSize: 11
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: root.openLogs(model.name, model.description, model.active, model.enabled)
                                    }
                                }

                                // 2. Restart Button
                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: 14
                                    color: Theme.bgTertiary
                                    border.color: Theme.border
                                    border.width: 1
                                    enabled: root.activeActionUnit === ""

                                    Text {
                                        anchors.centerIn: parent
                                        text: "↻"
                                        font.pixelSize: 14
                                        color: parent.enabled ? Theme.fg : Theme.fgDark
                                    }

                                    TapHandler {
                                        onTapped: root.runControlAction("restart", model.name)
                                    }
                                }

                                // 3. Start/Stop Toggle Button
                                Rectangle {
                                    width: 64
                                    height: 28
                                    radius: 6
                                    color: root.activeActionUnit === model.name ? Theme.bgTertiary : model.active === "active" ? Theme.bgSecondary : Theme.redBg
                                    border.color: root.activeActionUnit === model.name ? Theme.border : model.active === "active" ? Theme.border : Theme.red
                                    border.width: 1
                                    enabled: root.activeActionUnit === ""

                                    Text {
                                        anchors.centerIn: parent
                                        text: {
                                            if (root.activeActionUnit === model.name) {
                                                return root.activeActionType === "start" ? "Starting..." : "Stopping..."
                                            }
                                            return model.active === "active" ? "Stop" : "Start"
                                        }
                                        font.pixelSize: 11
                                        font.bold: model.active !== "active"
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: {
                                            let action = model.active === "active" ? "stop" : "start"
                                            root.runControlAction(action, model.name)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // SECTION 2: General Services Explorer
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: searchInput.text !== "" ? "Search Results" : "All Services"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                    Rectangle {
                        height: 1
                        Layout.fillWidth: true
                        color: Theme.border
                    }
                }

                // Dynamic, highly performant search list
                Repeater {
                    model: otherModel
                    delegate: Item {
                        id: otherCardContainer
                        width: ListView.view ? ListView.view.width : parent.width
                        Layout.fillWidth: true
                        
                        property bool matchesSearch: {
                            if (searchInput.text === "") return true
                            let s = searchInput.text.toLowerCase()
                            return model.name.toLowerCase().indexOf(s) !== -1 || model.description.toLowerCase().indexOf(s) !== -1
                        }

                        height: matchesSearch ? 58 : 0
                        visible: matchesSearch
                        clip: true

                        Behavior on height { NumberAnimation { duration: 150 } }

                        Rectangle {
                            anchors.fill: parent
                            anchors.bottomMargin: 6
                            radius: 10
                            color: hoverHandlerOther.hovered ? Theme.bgTertiary : Theme.bgSecondary
                            border.color: root.activeActionUnit === model.name ? Theme.red : hoverHandlerOther.hovered ? Theme.borderActive : Theme.border
                            border.width: 1

                            HoverHandler {
                                id: hoverHandlerOther
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 12

                                // Simple status indicator
                                Rectangle {
                                    width: 72
                                    height: 20
                                    radius: 10
                                    color: model.active === "active" ? Qt.rgba(0.1, 0.8, 0.1, 0.15) : model.active === "failed" ? Theme.redBg : Theme.bgTertiary
                                    border.color: model.active === "active" ? Theme.green : model.active === "failed" ? Theme.red : Theme.border
                                    border.width: 1

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: model.active === "active" ? Theme.green : model.active === "failed" ? Theme.red : Theme.fgMuted
                                        }
                                        Text {
                                            text: model.active.toUpperCase()
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: model.active === "active" ? Theme.green : model.active === "failed" ? Theme.red : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: model.name
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: model.description
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Row {
                                    spacing: 6
                                    anchors.verticalCenter: parent.verticalCenter

                                    // Logs Button
                                    Rectangle {
                                        width: 50
                                        height: 24
                                        radius: 4
                                        color: Theme.bgTertiary
                                        border.color: Theme.border
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Logs"
                                            font.pixelSize: 10
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                        TapHandler {
                                            onTapped: root.openLogs(model.name, model.description, model.active, false)
                                        }
                                    }

                                    // Start/Stop Toggle Button
                                    Rectangle {
                                        width: 54
                                        height: 24
                                        radius: 4
                                        color: root.activeActionUnit === model.name ? Theme.bgTertiary : model.active === "active" ? Theme.bgSecondary : Theme.redBg
                                        border.color: root.activeActionUnit === model.name ? Theme.border : model.active === "active" ? Theme.border : Theme.red
                                        border.width: 1
                                        enabled: root.activeActionUnit === ""

                                        Text {
                                            anchors.centerIn: parent
                                            text: {
                                                if (root.activeActionUnit === model.name) {
                                                    return "..."
                                                }
                                                return model.active === "active" ? "Stop" : "Start"
                                            }
                                            font.pixelSize: 10
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                        TapHandler {
                                            onTapped: {
                                                let action = model.active === "active" ? "stop" : "start"
                                                root.runControlAction(action, model.name)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Smooth Scrollbar integration
    Scrollbar {
        target: servicesFlickable
        topMargin: 80
    }

    // JOURNALCTL LOGS OVERLAY SHEET (Slide out / Dim background)
    Rectangle {
        id: logsOverlay
        anchors.fill: parent
        color: "#000000"
        opacity: showLogsSheet ? 0.6 : 0.0
        visible: opacity > 0.0
        z: 99
        
        Behavior on opacity {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        
        MouseArea {
            anchors.fill: parent
            onClicked: showLogsSheet = false
        }
    }

    // Sliding Bottom Sheet Panel
    Rectangle {
        id: logsSheet
        width: parent.width
        height: 380
        y: showLogsSheet ? parent.height - height : parent.height
        z: 100
        radius: 16
        color: Theme.bgSecondary
        border.color: Theme.border
        border.width: 1
        clip: true

        Behavior on y {
            SpringAnimation { spring: 3.0; damping: 0.8; mass: 1.0 }
        }

        // Drag Handle Accent
        Rectangle {
            width: 36
            height: 4
            radius: 2
            color: Theme.border
            anchors.top: parent.top
            anchors.topMargin: 8
            anchors.horizontalCenter: parent.horizontalCenter
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.topMargin: 20
            anchors.margins: 16
            spacing: 12

            // Header Meta info
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: root.selectedUnit + ".service"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.selectedUnitDescription
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Inline real-time active indicator status
                Rectangle {
                    width: 76
                    height: 22
                    radius: 11
                    color: root.selectedUnitActive === "active" ? Qt.rgba(0.1, 0.8, 0.1, 0.15) : root.selectedUnitActive === "failed" ? Theme.redBg : Theme.bgTertiary
                    border.color: root.selectedUnitActive === "active" ? Theme.green : root.selectedUnitActive === "failed" ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4
                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: root.selectedUnitActive === "active" ? Theme.green : root.selectedUnitActive === "failed" ? Theme.red : Theme.fgMuted
                        }
                        Text {
                            text: root.selectedUnitActive.toUpperCase()
                            font.pixelSize: 8
                            font.bold: true
                            color: root.selectedUnitActive === "active" ? Theme.green : root.selectedUnitActive === "failed" ? Theme.red : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                    }
                }

                // Close Overlay Button
                Rectangle {
                    width: 26
                    height: 26
                    radius: 13
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 9
                        color: Theme.fg
                    }

                    TapHandler {
                        onTapped: root.showLogsSheet = false
                    }
                }
            }

            // Quick Service Control Panel inside Bottom Sheet
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // Start/Stop
                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 6
                    color: root.activeActionUnit === root.selectedUnit ? Theme.bgTertiary : root.selectedUnitActive === "active" ? Theme.bgSecondary : Theme.redBg
                    border.color: root.activeActionUnit === root.selectedUnit ? Theme.border : root.selectedUnitActive === "active" ? Theme.border : Theme.red
                    border.width: 1
                    enabled: root.activeActionUnit === ""

                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (root.activeActionUnit === root.selectedUnit) {
                                return root.activeActionType === "start" ? "Starting..." : "Stopping..."
                            }
                            return root.selectedUnitActive === "active" ? "Stop Service" : "Start Service"
                        }
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    TapHandler {
                        onTapped: {
                            let action = root.selectedUnitActive === "active" ? "stop" : "start"
                            root.runControlAction(action, root.selectedUnit)
                        }
                    }
                }

                // Restart
                Rectangle {
                    width: 80
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    enabled: root.activeActionUnit === ""

                    Text {
                        anchors.centerIn: parent
                        text: "Restart"
                        font.pixelSize: 11
                        color: parent.enabled ? Theme.fg : Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                    TapHandler {
                        onTapped: root.runControlAction("restart", root.selectedUnit)
                    }
                }

                // Enable/Disable Boot Loader state
                Rectangle {
                    width: 110
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: root.selectedUnitEnabled ? Theme.green : Theme.border
                    border.width: 1
                    enabled: root.activeActionUnit === ""

                    Text {
                        anchors.centerIn: parent
                        text: {
                            if (root.activeActionUnit === root.selectedUnit && (root.activeActionType === "enable" || root.activeActionType === "disable")) {
                                return "Updating..."
                            }
                            return root.selectedUnitEnabled ? "Disable Boot" : "Enable Boot"
                        }
                        font.pixelSize: 11
                        color: root.selectedUnitEnabled ? Theme.green : Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    TapHandler {
                        onTapped: {
                            let action = root.selectedUnitEnabled ? "disable" : "enable"
                            root.runControlAction(action, root.selectedUnit)
                        }
                    }
                }

                // Trigger manual logs refresh
                Rectangle {
                    width: 32
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "↻"
                        font.pixelSize: 14
                        color: Theme.fg
                    }

                    TapHandler {
                        onTapped: root.fetchLogs()
                    }
                }
            }

            // Real-time Console Log Box
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: "#050505"
                border.color: Theme.border
                border.width: 1
                clip: true

                Flickable {
                    id: logsFlickable
                    anchors.fill: parent
                    anchors.margins: 12
                    contentWidth: width
                    contentHeight: consoleLogs.implicitHeight
                    clip: true

                    Text {
                        id: consoleLogs
                        width: parent.width
                        font.family: "monospace"
                        font.pixelSize: 9
                        color: Theme.fg
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }
                }

                // Interactive Loading Overlay
                Rectangle {
                    anchors.fill: parent
                    color: "#e6050505"
                    visible: root.logsLoading

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        
                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.red
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                NumberAnimation { from: 1.0; to: 0.2; duration: 600 }
                                NumberAnimation { from: 0.2; to: 1.0; duration: 600 }
                            }
                        }

                        Text {
                            text: "Reading systemd journal logs..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: Theme.fg
                        }
                    }
                }
            }
        }
    }
}
