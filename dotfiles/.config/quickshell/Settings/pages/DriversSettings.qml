import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // --- Background Processes ---

    id: root

    // --- State Properties ---
    property string moduleSearchQuery: ""
    property string activeModule: ""
    property string driverActionStatus: ""

    // --- Core Refresh Logic ---
    function refreshDrivers() {
        moduleModel.clear();
        pciModel.clear();
        blacklistModel.clear();
        lsmodProcess.running = false;
        lsmodProcess.running = true;
        lspciProcess.running = false;
        lspciProcess.running = true;
        blacklistQuery.running = false;
        blacklistQuery.running = true;
    }

    function updateBlacklistStatus() {
        if (blacklistModel.count === 0 || moduleModel.count === 0)
            return ;

        // Build a quick set of blacklisted modules
        let blacklisted = {
        };
        for (let i = 0; i < blacklistModel.count; i++) {
            blacklisted[blacklistModel.get(i).name] = true;
        }
        for (let j = 0; j < moduleModel.count; j++) {
            let name = moduleModel.get(j).name;
            if (blacklisted[name])
                moduleModel.setProperty(j, "isBlacklisted", true);

        }
    }

    function runDriverAction(task, cmd) {
        root.driverActionStatus = task;
        driverAction.running = false;
        driverAction.command = cmd;
        driverAction.running = true;
        statusTimer.start();
    }

    function toggleBlacklist(moduleName, isBlacklisted) {
        let cmd = "";
        if (isBlacklisted) {
            // Remove from blacklist
            cmd = "pkexec sed -i '/blacklist " + moduleName + "/d' /etc/modprobe.d/blacklist.conf";
            runDriverAction("Removing " + moduleName + " from blacklist...", ["sh", "-c", cmd]);
        } else {
            // Add to blacklist
            cmd = "pkexec sh -c 'mkdir -p /etc/modprobe.d && touch /etc/modprobe.d/blacklist.conf && (grep -q \"blacklist " + moduleName + "\" /etc/modprobe.d/blacklist.conf || echo \"blacklist " + moduleName + "\" >> /etc/modprobe.d/blacklist.conf)'";
            runDriverAction("Blacklisting " + moduleName + " module...", ["sh", "-c", cmd]);
        }
    }

    // Helper filter function for modules searching
    function filterModules(name) {
        if (root.moduleSearchQuery.trim() === "")
            return true;

        return name.toLowerCase().includes(root.moduleSearchQuery.toLowerCase());
    }

    Component.onCompleted: {
        refreshDrivers();
    }

    // Models
    ListModel {
        id: moduleModel
    }

    ListModel {
        id: pciModel
    }

    ListModel {
        id: blacklistModel
    }

    // 1. Loaded Kernel Modules Parser
    Process {
        id: lsmodProcess

        command: ["lsmod"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                // Skip header line
                for (let i = 1; i < lines.length; i++) {
                    let line = lines[i].trim();
                    if (line !== "") {
                        let parts = line.split(/\s+/);
                        if (parts.length >= 3) {
                            let name = parts[0];
                            let size = parseInt(parts[1]);
                            let usedBy = parts.length > 3 ? parts[3] : "0";
                            // Format size to KB
                            let sizeStr = (size / 1024).toFixed(1) + " KB";
                            moduleModel.append({
                                "name": name,
                                "size": sizeStr,
                                "usedBy": usedBy === "-" || usedBy === "0" ? "None" : usedBy,
                                "isBlacklisted": false
                            });
                        }
                    }
                }
                updateBlacklistStatus();
            }
        }

    }

    // 2. PCI Drivers & Controllers Scanner
    Process {
        id: lspciProcess

        command: ["lspci", "-k"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let chunks = text.trim().split("\n\n");
                chunks.forEach((chunk) => {
                    let lines = chunk.split("\n");
                    if (lines.length > 0) {
                        let descLine = lines[0].trim();
                        // Format: 00:01.0 Host bridge: AMD...
                        let match = descLine.match(/^([0-9a-fA-F\:\.]+)\s+(.*)$/);
                        if (match) {
                            let slot = match[1];
                            let desc = match[2];
                            let driver = "N/A";
                            let modules = "N/A";
                            for (let j = 1; j < lines.length; j++) {
                                let l = lines[j].trim();
                                if (l.startsWith("Kernel driver in use:"))
                                    driver = l.replace("Kernel driver in use:", "").trim();
                                else if (l.startsWith("Kernel modules:"))
                                    modules = l.replace("Kernel modules:", "").trim();
                            }
                            pciModel.append({
                                "slot": slot,
                                "description": desc,
                                "driver": driver,
                                "modules": modules
                            });
                        }
                    }
                });
            }
        }

    }

    // 3. Blacklist file reader
    Process {
        id: blacklistQuery

        command: ["sh", "-c", "cat /etc/modprobe.d/blacklist.conf 2>/dev/null || echo ''"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let l = line.trim();
                    if (l !== "" && l.startsWith("blacklist ")) {
                        let mod = l.replace("blacklist ", "").trim();
                        if (mod !== "")
                            blacklistModel.append({
                            "name": mod
                        });

                    }
                });
                updateBlacklistStatus();
            }
        }

    }

    // --- Dynamic Kernel Driver Actions ---
    Process {
        id: driverAction

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshDrivers();
            }
        }

    }

    Timer {
        id: statusTimer

        interval: 5000
        onTriggered: root.driverActionStatus = ""
    }

    // --- Main Layout ---
    Flickable {
        id: pageFlickable

        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 60
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol

            width: parent.width - 24
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 24

            // Header Section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Hardware Drivers & Kernel Modules"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.driverActionStatus !== "" ? root.driverActionStatus : "Audit loaded kernel modules, inspect active PCI system drivers, and manage hardware overrides."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Refresh Button
                Rectangle {
                    width: 80
                    height: 28
                    radius: 4
                    color: refreshHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Refresh"
                        font.pixelSize: 11
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    HoverHandler {
                        id: refreshHover
                    }

                    TapHandler {
                        onTapped: root.refreshDrivers()
                    }

                }

            }

            // Section 1: Hardware PCI Controller Map
            Text {
                text: "Active Controllers & Kernel Drivers (lspci)"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: pciModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: pciCol.implicitHeight + 24
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: model.driver !== "N/A" ? Theme.red : Theme.border
                        border.width: 1

                        ColumnLayout {
                            id: pciCol

                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true

                                Rectangle {
                                    width: 16
                                    height: 16
                                    radius: 3
                                    color: model.driver !== "N/A" ? Theme.redBg : Theme.bgSecondary

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰘚"
                                        font.pixelSize: 9
                                        color: Theme.red
                                    }

                                }

                                Text {
                                    text: model.slot
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    width: 80
                                    height: 18
                                    radius: 4
                                    color: model.driver !== "N/A" ? "#153315" : "#2a2a2a"
                                    border.color: model.driver !== "N/A" ? Theme.green : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: model.driver !== "N/A" ? "Active" : "Generic"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: model.driver !== "N/A" ? Theme.green : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            Text {
                                text: model.description
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                Text {
                                    text: "Driver in use: " + model.driver
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "•"
                                    font.pixelSize: 9
                                    color: Theme.fgDark
                                }

                                Text {
                                    text: "Kernel Modules: " + model.modules
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                            }

                        }

                    }

                }

            }

            // Section 2: Loaded Kernel Modules (lsmod)
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Loaded Kernel Modules (lsmod)"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Item {
                    Layout.fillWidth: true
                }

                // Modules search input
                Rectangle {
                    width: 180
                    height: 26
                    radius: 5
                    color: Theme.bgTertiary
                    border.color: searchField.activeFocus ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 4

                        Text {
                            text: "🔍"
                            font.pixelSize: 9
                            color: Theme.fgMuted
                        }

                        TextInput {
                            id: searchField

                            Layout.fillWidth: true
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            onTextChanged: root.moduleSearchQuery = text

                            Text {
                                text: "Search modules..."
                                font.pixelSize: 10
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                        Text {
                            text: "✕"
                            font.pixelSize: 8
                            color: Theme.fgMuted
                            visible: searchField.text !== ""

                            TapHandler {
                                onTapped: searchField.text = ""
                            }

                        }

                    }

                }

            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    spacing: 12

                    Text {
                        text: "MODULE NAME"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 140
                    }

                    Text {
                        text: "MEMORY SIZE"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 100
                    }

                    Text {
                        text: "USED BY MODULES"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Item {
                        Layout.preferredWidth: 76
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: moduleModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                        radius: 4
                        visible: root.filterModules(model.name)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 12

                            Text {
                                text: model.name
                                font.pixelSize: 10
                                font.bold: true
                                color: model.isBlacklisted ? Theme.red : Theme.fg
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 140
                                elide: Text.ElideRight
                            }

                            Text {
                                text: model.size
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 100
                            }

                            Text {
                                text: model.usedBy
                                font.pixelSize: 10
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            // Blacklist Button Action
                            Rectangle {
                                width: 76
                                height: 22
                                radius: 4
                                color: model.isBlacklisted ? Theme.redBg : Theme.bgSecondary
                                border.color: model.isBlacklisted ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: model.isBlacklisted ? "Unblock" : "Blacklist"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: model.isBlacklisted ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                TapHandler {
                                    onTapped: {
                                        root.toggleBlacklist(model.name, model.isBlacklisted);
                                    }
                                }

                            }

                        }

                    }

                }

            }

            Item {
                height: 20
            }

        }

    }

    // --- Smooth Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
