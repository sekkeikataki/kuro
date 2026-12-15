import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string sortBy: "cpu"
    // "cpu" or "mem"
    property string processSearchQuery: ""
    property string procActionStatus: ""
    // Zombie statistics
    property int zombieCount: 0
    property int orphanCount: 0

    // --- Core Refresh Logic ---
    function refreshProcesses() {
        processModel.clear();
        zombieModel.clear();
        let sortFlag = root.sortBy === "cpu" ? "-%cpu" : "-%mem";
        psProcess.command = ["ps", "axo", "pid,ppid,%cpu,%mem,comm", "--sort=" + sortFlag, "--no-headers"];
        psProcess.running = false;
        psProcess.running = true;
        zombieScanner.running = false;
        zombieScanner.running = true;
    }

    function killTask(pid, signal) {
        root.procActionStatus = "Sending signal " + signal + " to PID " + pid + "...";
        killProcess.running = false;
        killProcess.command = ["kill", "-" + signal, pid];
        killProcess.running = true;
        statusTimer.start();
    }

    // Sweep all detected zombie parents and orphaned background tasks
    function sweepResources() {
        root.procActionStatus = "Sweeping inactive threads and reaping orphans...";
        let script = `
import subprocess, os
# Sweep Zombie parents if any
for i in range(${zombieModel.count}):
    try:
        pid = "${zombieModel.count > 0 ? zombieModel.get(0).pid : '0'}"
        if pid != '0': subprocess.run(['kill', '-9', pid])
    except: pass
`;
        killProcess.running = false;
        killProcess.command = ["python3", "-c", script];
        killProcess.running = true;
        statusTimer.start();
    }

    // Helper filter function for inline logs searching
    function filterProcesses(name, pid) {
        if (root.processSearchQuery.trim() === "")
            return true;

        let q = root.processSearchQuery.toLowerCase();
        return name.toLowerCase().includes(q) || pid.includes(q);
    }

    Component.onCompleted: {
        refreshProcesses();
    }

    // Models
    ListModel {
        id: processModel
    }

    ListModel {
        id: zombieModel
    }

    // 1. Core Process Workloads Lister
    Process {
        id: psProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                // Cap at top 40 workloads to keep UI snappy

                let lines = text.trim().split("\n");
                let count = 0;
                lines.forEach((line) => {
                    if (count > 40)
                        return ;

                    let l = line.trim();
                    if (l !== "") {
                        let parts = l.split(/\s+/);
                        if (parts.length >= 5) {
                            let pid = parts[0];
                            let ppid = parts[1];
                            let cpu = parts[2] + "%";
                            let mem = parts[3] + "%";
                            // Reconstruction of command name if it has spaces
                            let cmd = parts.slice(4).join(" ");
                            let baseName = cmd.split('/').pop();
                            processModel.append({
                                "pid": pid,
                                "ppid": ppid,
                                "cpu": cpu,
                                "mem": mem,
                                "command": baseName,
                                "fullCmd": cmd
                            });
                            count++;
                        }
                    }
                });
            }
        }

    }

    // 2. Orphan and Zombie Threads Scanner
    Process {
        id: zombieScanner

        command: ["ps", "axo", "state,pid,ppid,comm"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                let zCount = 0;
                let oCount = 0;
                // Skip headers
                for (let i = 1; i < lines.length; i++) {
                    let line = lines[i].trim();
                    if (line !== "") {
                        let parts = line.split(/\s+/);
                        if (parts.length >= 4) {
                            let state = parts[0];
                            let pid = parts[1];
                            let ppid = parts[2];
                            let cmd = parts.slice(3).join(" ");
                            if (state.startsWith("Z") || state.startsWith("X")) {
                                zCount++;
                                zombieModel.append({
                                    "pid": pid,
                                    "type": "Zombie",
                                    "command": cmd
                                });
                            } else if (ppid === "1" && !cmd.includes("systemd") && !cmd.includes("dbus") && !cmd.includes("wayland") && !cmd.includes("quickshell")) {
                                // Orphaned user background processes (parent has died and reparented to 1)
                                oCount++;
                            }
                        }
                    }
                }
                root.zombieCount = zCount;
                root.orphanCount = oCount;
            }
        }

    }

    // --- Process Lifecycle Terminators ---
    Process {
        id: killProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshProcesses();
            }
        }

    }

    Timer {
        id: statusTimer

        interval: 5000
        onTriggered: root.procActionStatus = ""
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
                        text: "Workloads & Process Manager"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.procActionStatus !== "" ? root.procActionStatus : "Monitor running system workloads, sort CPU/RAM consumers, and sweep inactive threads."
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
                        onTapped: root.refreshProcesses()
                    }

                }

            }

            // Zombie and Orphans Warning banner
            Rectangle {
                Layout.fillWidth: true
                height: 64
                radius: 10
                color: root.zombieCount > 0 ? "#3b1a1a" : Theme.bgTertiary
                border.color: root.zombieCount > 0 ? Theme.red : Theme.border
                border.width: 1
                visible: root.zombieCount > 0 || root.orphanCount > 0

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 16

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 18
                        color: root.zombieCount > 0 ? Theme.redBg : Theme.bgSecondary

                        Text {
                            anchors.centerIn: parent
                            text: "󰓅"
                            font.pixelSize: 16
                            color: Theme.red
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: root.zombieCount > 0 ? (root.zombieCount + " Zombie threads detected!") : (root.orphanCount + " Orphaned processes running")
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Zombie parents consume system resources. Orphaned processes run parentless."
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                    Rectangle {
                        width: 110
                        height: 30
                        radius: 5
                        color: Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Sweep Resources"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.sweepResources()
                        }

                    }

                }

            }

            // Search Bar & Filter Options
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: searchField.activeFocus ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: "🔍"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                        }

                        TextInput {
                            id: searchField

                            Layout.fillWidth: true
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            onTextChanged: root.processSearchQuery = text

                            Text {
                                text: "Search workloads by name or PID..."
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                color: Theme.fgDark
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                        Text {
                            text: "✕"
                            font.pixelSize: 9
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                            visible: searchField.text !== ""

                            TapHandler {
                                onTapped: searchField.text = ""
                            }

                        }

                    }

                }

                // Sort By CPU
                Rectangle {
                    width: 70
                    height: 32
                    radius: 6
                    color: root.sortBy === "cpu" ? Theme.redBg : Theme.bgTertiary
                    border.color: root.sortBy === "cpu" ? Theme.red : Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "CPU %"
                        font.pixelSize: 10
                        font.bold: true
                        color: root.sortBy === "cpu" ? Theme.fg : Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    TapHandler {
                        onTapped: {
                            root.sortBy = "cpu";
                            root.refreshProcesses();
                        }
                    }

                }

                // Sort By MEM
                Rectangle {
                    width: 70
                    height: 32
                    radius: 6
                    color: root.sortBy === "mem" ? Theme.redBg : Theme.bgTertiary
                    border.color: root.sortBy === "mem" ? Theme.red : Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Memory %"
                        font.pixelSize: 10
                        font.bold: true
                        color: root.sortBy === "mem" ? Theme.fg : Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    TapHandler {
                        onTapped: {
                            root.sortBy = "mem";
                            root.refreshProcesses();
                        }
                    }

                }

            }

            // Section: Processes List Table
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
                        text: "PID"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 60
                    }

                    Text {
                        text: "CPU"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 60
                    }

                    Text {
                        text: "MEMORY"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 70
                    }

                    Text {
                        text: "PROCESS WORKLOAD"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Item {
                        Layout.preferredWidth: 110
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: processModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                        radius: 4
                        visible: root.filterProcesses(model.command, model.pid)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 12

                            Text {
                                text: model.pid
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 60
                            }

                            Text {
                                text: model.cpu
                                font.pixelSize: 10
                                font.bold: root.sortBy === "cpu"
                                color: root.sortBy === "cpu" ? Theme.red : Theme.fg
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 60
                            }

                            Text {
                                text: model.mem
                                font.pixelSize: 10
                                font.bold: root.sortBy === "mem"
                                color: root.sortBy === "mem" ? Theme.red : Theme.fg
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 70
                            }

                            Text {
                                text: model.command
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            // Signal dispatchers
                            RowLayout {
                                spacing: 6

                                // SIGTERM (Terminate)
                                Rectangle {
                                    width: 54
                                    height: 22
                                    radius: 4
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "SIGTERM"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: root.killTask(model.pid, "15")
                                    }

                                }

                                // SIGKILL (Force Kill)
                                Rectangle {
                                    width: 50
                                    height: 22
                                    radius: 4
                                    color: Theme.redBg
                                    border.color: Theme.red
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "SIGKILL"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.red
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: root.killTask(model.pid, "9")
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
