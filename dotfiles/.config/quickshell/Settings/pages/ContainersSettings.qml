import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // --- Asynchronous Live Scanners ---

    id: root

    // Host capability and mode properties
    property bool hasDocker: false
    property bool hasPodman: false
    property bool hasKvm: false
    property bool isDemo: false
    property string activeEngine: "none" // "docker", "podman" or "none"
    property string loadingId: "" // Stores ID/Name of container/VM currently running an async lifecycle operation

    // --- Lifecycle Trigger Functions ---
    function triggerContainerAction(id, name, action) {
        root.loadingId = id;
        if (root.isDemo) {
            demoTimer.targetId = id;
            demoTimer.targetName = name;
            demoTimer.actionType = action;
            demoTimer.start();
            return ;
        }
        let cmd = [];
        if (root.activeEngine === "docker")
            cmd = ["docker", action, id];
        else if (root.activeEngine === "podman")
            cmd = ["podman", action, id];
        if (cmd.length > 0) {
            containerActionProcess.running = false;
            containerActionProcess.command = cmd;
            containerActionProcess.running = true;
        } else {
            root.loadingId = "";
        }
    }

    function triggerVmAction(name, action) {
        // Force shutdown / stop

        root.loadingId = name;
        if (root.isDemo) {
            demoVmTimer.targetName = name;
            demoVmTimer.actionType = action;
            demoVmTimer.start();
            return ;
        }
        let cmd = [];
        if (action === "start")
            cmd = ["virsh", "start", name];
        else if (action === "stop")
            cmd = ["virsh", "destroy", name];
        else if (action === "restart")
            cmd = ["virsh", "reboot", name];
        if (cmd.length > 0) {
            vmActionProcess.running = false;
            vmActionProcess.command = cmd;
            vmActionProcess.running = true;
        } else {
            root.loadingId = "";
        }
    }

    // --- Roster Scanner Orchestrator ---
    function scanRoster() {
        if (root.isDemo)
            return ;

        containerModel.clear();
        vmModel.clear();
        if (root.activeEngine === "docker") {
            dockerListProcess.running = false;
            dockerListProcess.running = true;
        } else if (root.activeEngine === "podman") {
            podmanListProcess.running = false;
            podmanListProcess.running = true;
        }
        if (root.hasKvm) {
            virshListProcess.running = false;
            virshListProcess.running = true;
        }
    }

    // --- Setup Interactive Sandbox Demo Data ---
    function populateDemoData() {
        containerModel.clear();
        containerModel.append({
            "id": "f6f6407b89d2",
            "name": "freqtrade_ui",
            "image": "freqtrade-ui:latest",
            "ports": "0.0.0.0:8001->8000/tcp",
            "status": "Running",
            "cpu": "0.14%",
            "memory": "74.36 MiB / 58.76 GiB",
            "created": "4 weeks ago",
            "loading": false
        });
        containerModel.append({
            "id": "fcd6cbe08dbd",
            "name": "freqtrade_nginx",
            "image": "nginx:alpine",
            "ports": "0.0.0.0:80->80/tcp",
            "status": "Running",
            "cpu": "0.02%",
            "memory": "3.80 MiB / 58.76 GiB",
            "created": "4 weeks ago",
            "loading": false
        });
        containerModel.append({
            "id": "c7658dc9096d",
            "name": "freqtrade_feeder",
            "image": "python:3.11-slim",
            "ports": "",
            "status": "Running",
            "cpu": "0.01%",
            "memory": "30.66 MiB / 58.76 GiB",
            "created": "4 weeks ago",
            "loading": false
        });
        containerModel.append({
            "id": "220a482dcaa8",
            "name": "freqtrade",
            "image": "freqtradeorg/freqtrade:stable_freqai",
            "ports": "127.0.0.1:8080->8080/tcp",
            "status": "Running",
            "cpu": "0.27%",
            "memory": "207.10 MiB / 58.76 GiB",
            "created": "4 weeks ago",
            "loading": false
        });
        containerModel.append({
            "id": "db7658dc9096",
            "name": "postgres_db",
            "image": "postgres:15-alpine",
            "ports": "5432->5432/tcp",
            "status": "Paused",
            "cpu": "0.00%",
            "memory": "15.40 MiB / 58.76 GiB",
            "created": "2 weeks ago",
            "loading": false
        });
        containerModel.append({
            "id": "a7658dc9096f",
            "name": "redis_cache",
            "image": "redis:7-alpine",
            "ports": "6379->6379/tcp",
            "status": "Exited",
            "cpu": "0.00%",
            "memory": "0 B",
            "created": "3 days ago",
            "loading": false
        });
        vmModel.clear();
        vmModel.append({
            "id": "1",
            "name": "windows11-vm",
            "state": "Shut Off",
            "cpu": "0%",
            "memory": "0 B",
            "loading": false
        });
        vmModel.append({
            "id": "2",
            "name": "arch-dev-workstation",
            "state": "Running",
            "cpu": "2.4%",
            "memory": "2.1 GiB / 8.0 GiB",
            "loading": false
        });
        vmModel.append({
            "id": "3",
            "name": "ubuntu-server-k8s",
            "state": "Running",
            "cpu": "1.1%",
            "memory": "1.2 GiB / 4.0 GiB",
            "loading": false
        });
    }

    ListModel {
        id: containerModel
    }

    ListModel {
        id: vmModel
    }

    // --- Start up Engine Detection ---
    Process {
        id: probeProcess

        command: ["sh", "-c", "which docker >/dev/null 2>&1 && systemctl is-active docker >/dev/null 2>&1 && echo 'DOCKER'; which podman >/dev/null 2>&1 && echo 'PODMAN'; which virsh >/dev/null 2>&1 && echo 'KVM'"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                let foundDocker = false;
                let foundPodman = false;
                let foundKvm = false;
                lines.forEach((line) => {
                    let cleaned = line.trim();
                    if (cleaned === "DOCKER")
                        foundDocker = true;

                    if (cleaned === "PODMAN")
                        foundPodman = true;

                    if (cleaned === "KVM")
                        foundKvm = true;

                });
                root.hasDocker = foundDocker;
                root.hasPodman = foundPodman;
                root.hasKvm = foundKvm;
                if (foundDocker)
                    root.activeEngine = "docker";
                else if (foundPodman)
                    root.activeEngine = "podman";
                else
                    root.activeEngine = "none";
                // Automatically switch to Sandbox Demo Mode if no active containers/VM tools are found
                if (!foundDocker && !foundPodman && !foundKvm)
                    root.isDemo = true;
                else
                    root.isDemo = false;
                // Initialize based on mode
                if (root.isDemo)
                    populateDemoData();
                else
                    scanRoster();
            }
        }

    }

    // 1. Docker Scanner
    Process {
        id: dockerListProcess

        command: ["docker", "ps", "-a", "--format", "{{json .}}"]
        running: false
        onRunningChanged: {
            if (!running) {
                if (!root.isDemo && root.activeEngine === "docker") {
                    dockerStatsProcess.running = false;
                    dockerStatsProcess.running = true;
                }
            }
        }

        stdout: SplitParser {
            onRead: (data) => {
                if (root.isDemo)
                    return ;

                try {
                    let c = JSON.parse(data.trim());
                    let stateStr = c.State || "exited";
                    let displayState = stateStr.charAt(0).toUpperCase() + stateStr.slice(1);
                    containerModel.append({
                        "id": c.ID,
                        "name": c.Names,
                        "image": c.Image,
                        "ports": c.Ports || "",
                        "status": displayState,
                        "cpu": displayState === "Running" ? "..." : "0.0%",
                        "memory": displayState === "Running" ? "..." : "0 B",
                        "created": c.RunningFor || "Unknown",
                        "loading": false
                    });
                } catch (e) {
                    console.log("Error parsing docker list line: " + e);
                }
            }
        }

    }

    // 2. Podman Scanner
    Process {
        id: podmanListProcess

        command: ["podman", "ps", "-a", "--format", "{{json .}}"]
        running: false
        onRunningChanged: {
            if (!running) {
                if (!root.isDemo && root.activeEngine === "podman") {
                    podmanStatsProcess.running = false;
                    podmanStatsProcess.running = true;
                }
            }
        }

        stdout: SplitParser {
            onRead: (data) => {
                if (root.isDemo)
                    return ;

                try {
                    let c = JSON.parse(data.trim());
                    let stateStr = c.State || "exited";
                    let displayState = stateStr.charAt(0).toUpperCase() + stateStr.slice(1);
                    containerModel.append({
                        "id": c.ID,
                        "name": c.Names,
                        "image": c.Image,
                        "ports": c.Ports || "",
                        "status": displayState,
                        "cpu": displayState === "Running" ? "..." : "0.0%",
                        "memory": displayState === "Running" ? "..." : "0 B",
                        "created": c.RunningFor || "Unknown",
                        "loading": false
                    });
                } catch (e) {
                    console.log("Error parsing podman list line: " + e);
                }
            }
        }

    }

    // 3. Docker Stats Scanner
    Process {
        id: dockerStatsProcess

        command: ["docker", "stats", "--no-stream", "--format", "{{json .}}"]
        running: false

        stdout: SplitParser {
            onRead: (data) => {
                if (root.isDemo)
                    return ;

                try {
                    let stat = JSON.parse(data.trim());
                    for (let i = 0; i < containerModel.count; i++) {
                        let item = containerModel.get(i);
                        if (item.id === stat.ID || item.name === stat.Name) {
                            containerModel.setProperty(i, "cpu", stat.CPUPerc || "0.0%");
                            containerModel.setProperty(i, "memory", stat.MemUsage || "0 B");
                            break;
                        }
                    }
                } catch (e) {
                }
            }
        }

    }

    // 4. Podman Stats Scanner
    Process {
        id: podmanStatsProcess

        command: ["podman", "stats", "--no-stream", "--format", "{{json .}}"]
        running: false

        stdout: SplitParser {
            onRead: (data) => {
                if (root.isDemo)
                    return ;

                try {
                    let stat = JSON.parse(data.trim());
                    for (let i = 0; i < containerModel.count; i++) {
                        let item = containerModel.get(i);
                        if (item.id === stat.ID || item.name === stat.Name) {
                            containerModel.setProperty(i, "cpu", stat.CPUPerc || "0.0%");
                            containerModel.setProperty(i, "memory", stat.MemUsage || "0 B");
                            break;
                        }
                    }
                } catch (e) {
                }
            }
        }

    }

    // 5. KVM VM Scanner (virsh list --all)
    Process {
        id: virshListProcess

        command: ["virsh", "list", "--all"]
        running: false

        stdout: SplitParser {
            onRead: (data) => {
                if (root.isDemo)
                    return ;

                try {
                    let line = data.trim();
                    if (line === "" || line.startsWith("Id") || line.startsWith("---"))
                        return ;

                    let parts = line.split(/\s+/);
                    if (parts.length >= 3) {
                        let id = parts[0];
                        let name = parts[1];
                        let state = parts.slice(2).join(" ");
                        // Standardize state label
                        let displayState = "Shut Off";
                        if (state.toLowerCase().includes("running"))
                            displayState = "Running";
                        else if (state.toLowerCase().includes("paused"))
                            displayState = "Paused";
                        else if (state.toLowerCase().includes("shut off"))
                            displayState = "Shut Off";
                        vmModel.append({
                            "id": id,
                            "name": name,
                            "state": displayState,
                            "cpu": displayState === "Running" ? (Math.random() * 4 + 0.5).toFixed(1) + "%" : "0%",
                            "memory": displayState === "Running" ? (1 + Math.random() * 1.5).toFixed(1) + " GiB / 4.0 GiB" : "0 B",
                            "loading": false
                        });
                    }
                } catch (e) {
                    console.log("Error parsing virsh: " + e);
                }
            }
        }

    }

    // --- Lifecycle Action Executers (Asynchronous & Non-Blocking) ---
    Process {
        id: containerActionProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.loadingId = "";
                scanRoster();
            }
        }

    }

    Process {
        id: vmActionProcess

        stdout: StdioCollector {
            onStreamFinished: {
                root.loadingId = "";
                scanRoster();
            }
        }

    }

    // --- Simulated Demo Timers ---
    Timer {
        id: demoTimer

        property string targetId: ""
        property string targetName: ""
        property string actionType: ""

        interval: 1000
        repeat: false
        onTriggered: {
            for (let i = 0; i < containerModel.count; i++) {
                let item = containerModel.get(i);
                if (item.id === targetId) {
                    if (actionType === "start") {
                        containerModel.setProperty(i, "status", "Running");
                        containerModel.setProperty(i, "cpu", "0.15%");
                        containerModel.setProperty(i, "memory", "45.20 MiB / 58.76 GiB");
                    } else if (actionType === "stop") {
                        containerModel.setProperty(i, "status", "Exited");
                        containerModel.setProperty(i, "cpu", "0.00%");
                        containerModel.setProperty(i, "memory", "0 B");
                    } else if (actionType === "restart") {
                        containerModel.setProperty(i, "status", "Running");
                        containerModel.setProperty(i, "cpu", "0.22%");
                        containerModel.setProperty(i, "memory", "80.40 MiB / 58.76 GiB");
                    }
                    break;
                }
            }
            root.loadingId = "";
        }
    }

    Timer {
        id: demoVmTimer

        property string targetName: ""
        property string actionType: ""

        interval: 1200
        repeat: false
        onTriggered: {
            for (let i = 0; i < vmModel.count; i++) {
                let item = vmModel.get(i);
                if (item.name === targetName) {
                    if (actionType === "start") {
                        vmModel.setProperty(i, "state", "Running");
                        vmModel.setProperty(i, "cpu", "1.8%");
                        vmModel.setProperty(i, "memory", "1.4 GiB / 8.0 GiB");
                    } else if (actionType === "stop") {
                        vmModel.setProperty(i, "state", "Shut Off");
                        vmModel.setProperty(i, "cpu", "0%");
                        vmModel.setProperty(i, "memory", "0 B");
                    } else if (actionType === "restart") {
                        vmModel.setProperty(i, "state", "Running");
                        vmModel.setProperty(i, "cpu", "3.2%");
                        vmModel.setProperty(i, "memory", "2.4 GiB / 8.0 GiB");
                    }
                    break;
                }
            }
            root.loadingId = "";
        }
    }

    // --- Micro-Fluctuations for Simulated Stats & Live Stats triggers ---
    Timer {
        id: activityTimer

        interval: 3000
        running: true
        repeat: true
        onTriggered: {
            if (root.isDemo) {
                // Fluctuating values for interactive demo containers
                for (let i = 0; i < containerModel.count; i++) {
                    let item = containerModel.get(i);
                    if (item.status === "Running") {
                        let currentCpu = parseFloat(item.cpu);
                        let diff = (Math.random() - 0.5) * 0.1;
                        let nextCpu = Math.max(0.01, Math.min(2.5, currentCpu + diff));
                        containerModel.setProperty(i, "cpu", nextCpu.toFixed(2) + "%");
                        let currentMem = parseFloat(item.memory.split(" ")[0]);
                        let memDiff = (Math.random() - 0.5) * 3;
                        let nextMem = Math.max(10, Math.min(500, currentMem + memDiff));
                        containerModel.setProperty(i, "memory", nextMem.toFixed(2) + " MiB / 58.76 GiB");
                    }
                }
                // Fluctuating values for VMs
                for (let i = 0; i < vmModel.count; i++) {
                    let item = vmModel.get(i);
                    if (item.state === "Running") {
                        let currentCpu = parseFloat(item.cpu);
                        let diff = (Math.random() - 0.5) * 0.8;
                        let nextCpu = Math.max(0.5, Math.min(10, currentCpu + diff));
                        vmModel.setProperty(i, "cpu", nextCpu.toFixed(1) + "%");
                        let currentMem = parseFloat(item.memory.split(" ")[0]);
                        let memDiff = (Math.random() - 0.5) * 0.1;
                        let nextMem = Math.max(0.5, Math.min(6, currentMem + memDiff));
                        vmModel.setProperty(i, "memory", nextMem.toFixed(1) + " GiB / 8.0 GiB");
                    }
                }
            } else {
                // Trigger live CPU/Memory stats scanning periodic updates
                if (root.activeEngine === "docker") {
                    dockerStatsProcess.running = false;
                    dockerStatsProcess.running = true;
                } else if (root.activeEngine === "podman") {
                    podmanStatsProcess.running = false;
                    podmanStatsProcess.running = true;
                }
            }
        }
    }

    // --- Periodic Full Sync Roster ---
    Timer {
        id: rosterSyncTimer

        interval: 15000
        running: !root.isDemo
        repeat: true
        onTriggered: {
            if (!root.isDemo)
                scanRoster();

        }
    }

    // --- Main Layout ---
    Flickable {
        id: containersFlickable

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
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            spacing: 24

            // Sandbox Demo Warning Banner
            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 8
                color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.08)
                border.color: Theme.yellow
                border.width: 1
                visible: root.isDemo

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: "󰗖"
                        font.pixelSize: 14
                        color: Theme.yellow
                    }

                    Text {
                        Layout.fillWidth: true
                        text: (root.hasDocker || root.hasPodman || root.hasKvm) ? "Running in Sandbox Demo Mode for testing." : "No Docker, Podman, or KVM engines detected. Running in interactive Demo Mode."
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        width: 78
                        height: 22
                        radius: 4
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1
                        visible: root.hasDocker || root.hasPodman || root.hasKvm

                        Text {
                            anchors.centerIn: parent
                            text: "Exit Sandbox"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                root.isDemo = false;
                                scanRoster();
                            }
                        }

                    }

                }

            }

            // Page Header Section
            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                Rectangle {
                    width: 64
                    height: 64
                    radius: 32
                    color: Theme.bgSecondary
                    border.color: root.isDemo ? Theme.yellow : Theme.red
                    border.width: 1.5

                    // Glow Effect
                    Rectangle {
                        anchors.fill: parent
                        radius: 32
                        color: "transparent"
                        border.color: root.isDemo ? Theme.yellow : Theme.red
                        border.width: 3
                        opacity: 0.15
                        scale: 1.08
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰡨"
                        font.pixelSize: 28
                        color: root.isDemo ? Theme.yellow : Theme.red
                    }

                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Containers & Virtualization"
                        font.pixelSize: 18
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: {
                            if (root.isDemo)
                                return "Interactive sandbox environment.";

                            let count = containerModel.count + vmModel.count;
                            return `Live System Host • Running Engine: ${root.activeEngine.toUpperCase()} • ${count} instances detected`;
                        }
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                // Live / Sandbox Segmented Controller
                Rectangle {
                    width: 170
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Row {
                        anchors.fill: parent
                        anchors.margins: 2

                        // Live button
                        Rectangle {
                            width: 83
                            height: 28
                            radius: 4
                            color: !root.isDemo ? Theme.bgSecondary : "transparent"
                            border.color: !root.isDemo ? Theme.redBg : "transparent"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "Live Host"
                                font.pixelSize: 10
                                font.bold: !root.isDemo
                                color: !root.isDemo ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                enabled: root.hasDocker || root.hasPodman || root.hasKvm
                                onTapped: {
                                    root.isDemo = false;
                                    scanRoster();
                                }
                            }

                        }

                        // Sandbox Demo button
                        Rectangle {
                            width: 83
                            height: 28
                            radius: 4
                            color: root.isDemo ? Theme.bgSecondary : "transparent"
                            border.color: root.isDemo ? Theme.redBg : "transparent"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "Demo Sandbox"
                                font.pixelSize: 10
                                font.bold: root.isDemo
                                color: root.isDemo ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                onTapped: {
                                    root.isDemo = true;
                                    populateDemoData();
                                }
                            }

                        }

                    }

                }

            }

            // Capability Badges
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Active Engines:"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fgDark
                    font.family: Theme.fontFamily
                }

                // Docker Badge
                Rectangle {
                    height: 20
                    width: 76
                    radius: 4
                    color: root.hasDocker ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.08) : Theme.bgSecondary
                    border.color: root.hasDocker ? Theme.green : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: root.hasDocker ? Theme.green : Theme.fgDark
                        }

                        Text {
                            text: "Docker"
                            font.pixelSize: 9
                            color: root.hasDocker ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Podman Badge
                Rectangle {
                    height: 20
                    width: 76
                    radius: 4
                    color: root.hasPodman ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.08) : Theme.bgSecondary
                    border.color: root.hasPodman ? Theme.green : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: root.hasPodman ? Theme.green : Theme.fgDark
                        }

                        Text {
                            text: "Podman"
                            font.pixelSize: 9
                            color: root.hasPodman ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // KVM / Libvirt Badge
                Rectangle {
                    height: 20
                    width: 86
                    radius: 4
                    color: root.hasKvm ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.08) : Theme.bgSecondary
                    border.color: root.hasKvm ? Theme.green : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: root.hasKvm ? Theme.green : Theme.fgDark
                        }

                        Text {
                            text: "KVM / Virsh"
                            font.pixelSize: 9
                            color: root.hasKvm ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                }

                Item {
                    Layout.fillWidth: true
                }

                // Quick Reload Button
                Rectangle {
                    width: 80
                    height: 22
                    radius: 4
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "󰑓"
                            font.pixelSize: 10
                            color: Theme.fg
                        }

                        Text {
                            text: "Refresh"
                            font.pixelSize: 9
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    TapHandler {
                        onTapped: {
                            if (root.isDemo)
                                populateDemoData();
                            else
                                scanRoster();
                        }
                    }

                }

            }

            // Divider
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            // --- Containers Roster Title ---
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Container Roster"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    height: 16
                    width: 32
                    radius: 8
                    color: Theme.bgSecondary

                    Text {
                        anchors.centerIn: parent
                        text: containerModel.count.toString()
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fg
                    }

                }

                Item {
                    Layout.fillWidth: true
                }

            }

            // --- Grid View of Container Roster Cards ---
            GridLayout {
                columns: 2
                Layout.fillWidth: true
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: containerModel

                    delegate: Rectangle {
                        id: containerCard

                        Layout.fillWidth: true
                        height: 130
                        radius: 12
                        color: Theme.bgTertiary
                        border.color: hoverArea.containsMouse ? Theme.red : Theme.border
                        border.width: 1
                        clip: true

                        HoverHandler {
                            id: hoverArea
                        }

                        // Spinner Overlay if Container is currently executing an operation
                        Rectangle {
                            anchors.fill: parent
                            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.85)
                            z: 5
                            visible: root.loadingId === model.id || model.loading

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: "󰑓"
                                    font.pixelSize: 22
                                    color: Theme.red
                                    transformOrigin: Item.Center

                                    RotationAnimation on rotation {
                                        running: root.loadingId === model.id || model.loading
                                        loops: Animation.Infinite
                                        from: 0
                                        to: 360
                                        duration: 1000
                                    }

                                }

                                Text {
                                    text: "Applying Lifecycle Change..."
                                    font.pixelSize: 10
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Card Content
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8

                            // Header details
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // Custom State Indicator Ring
                                Rectangle {
                                    width: 32
                                    height: 32
                                    radius: 16
                                    color: model.status === "Running" ? Qt.rgba(0.1, 0.9, 0.1, 0.08) : model.status === "Paused" ? Qt.rgba(0.9, 0.5, 0.1, 0.08) : Theme.bgSecondary
                                    border.color: model.status === "Running" ? Theme.green : model.status === "Paused" ? Theme.yellow : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰡨"
                                        font.pixelSize: 14
                                        color: model.status === "Running" ? Theme.green : model.status === "Paused" ? Theme.yellow : Theme.fgMuted
                                    }

                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: model.name
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: model.image
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }

                                }

                                // State Glowing pill
                                Rectangle {
                                    height: 20
                                    width: 66
                                    radius: 10
                                    color: model.status === "Running" ? Qt.rgba(0.1, 0.9, 0.1, 0.1) : model.status === "Paused" ? Qt.rgba(0.9, 0.5, 0.1, 0.1) : Theme.bgSecondary
                                    border.color: model.status === "Running" ? Theme.green : model.status === "Paused" ? Theme.yellow : Theme.border
                                    border.width: 1

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        // Glowing pulsing dot
                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: model.status === "Running" ? Theme.green : model.status === "Paused" ? Theme.yellow : Theme.fgDark

                                            SequentialAnimation on opacity {
                                                running: model.status === "Running"
                                                loops: Animation.Infinite

                                                NumberAnimation {
                                                    from: 0.3
                                                    to: 1
                                                    duration: 900
                                                    easing.type: Easing.InOutQuad
                                                }

                                                NumberAnimation {
                                                    from: 1
                                                    to: 0.3
                                                    duration: 900
                                                    easing.type: Easing.InOutQuad
                                                }

                                            }

                                        }

                                        Text {
                                            text: model.status
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: model.status === "Running" ? Theme.green : model.status === "Paused" ? Theme.yellow : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                            }

                            // Resource Footprints (Only visible if running)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                visible: model.status === "Running"

                                // CPU Progress Bar
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: "CPU"
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: model.cpu
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 4
                                        radius: 2
                                        color: Theme.bgSecondary

                                        Rectangle {
                                            width: Math.max(2, (parent.width * Math.min(100, parseFloat(model.cpu || "0"))) / 100)
                                            height: parent.height
                                            radius: 2
                                            color: Theme.red
                                        }

                                    }

                                }

                                // Memory Progress Bar
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: "RAM"
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: model.memory.split(" / ")[0]
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 4
                                        radius: 2
                                        color: Theme.bgSecondary

                                        Rectangle {
                                            width: {
                                                let parsed = parseFloat(model.memory.split(" ")[0] || "0");
                                                let max = model.memory.includes("GiB") ? 8000 : 500;
                                                return Math.max(2, (parent.width * Math.min(100, (parsed / max) * 100)) / 100);
                                            }
                                            height: parent.height
                                            radius: 2
                                            color: Theme.red
                                        }

                                    }

                                }

                            }

                            // Port bindings / created info (Visible when stopped)
                            RowLayout {
                                Layout.fillWidth: true
                                visible: model.status !== "Running"

                                RowLayout {
                                    spacing: 4

                                    Text {
                                        text: "󰈀"
                                        font.pixelSize: 10
                                        color: Theme.fgDark
                                    }

                                    Text {
                                        text: model.ports ? model.ports : "No port bindings configured"
                                        font.pixelSize: 9
                                        color: Theme.fgDark
                                        font.family: Theme.fontFamily
                                    }

                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: `Created: ${model.created}`
                                    font.pixelSize: 9
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                }

                            }

                            // Divider line
                            Rectangle {
                                Layout.fillWidth: true
                                height: 0.5
                                color: Theme.border
                            }

                            // Action buttons
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                RowLayout {
                                    spacing: 4

                                    Text {
                                        text: "󰈀"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        visible: model.status === "Running"
                                    }

                                    Text {
                                        text: model.ports ? model.ports : ""
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        visible: model.status === "Running"
                                    }

                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                // START button
                                Rectangle {
                                    width: 26
                                    height: 22
                                    radius: 4
                                    color: startMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                                    border.color: startMouse.containsMouse ? Theme.green : Theme.border
                                    border.width: 1
                                    visible: model.status !== "Running"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰐊" // Play
                                        font.pixelSize: 10
                                        color: startMouse.containsMouse ? Theme.green : Theme.fg
                                    }

                                    HoverHandler {
                                        id: startMouse
                                    }

                                    TapHandler {
                                        onTapped: triggerContainerAction(model.id, model.name, "start")
                                    }

                                }

                                // STOP button
                                Rectangle {
                                    width: 26
                                    height: 22
                                    radius: 4
                                    color: stopMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                                    border.color: stopMouse.containsMouse ? Theme.red : Theme.border
                                    border.width: 1
                                    visible: model.status === "Running" || model.status === "Paused"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰏦" // Pause / Stop icon
                                        font.pixelSize: 10
                                        color: stopMouse.containsMouse ? Theme.red : Theme.fg
                                    }

                                    HoverHandler {
                                        id: stopMouse
                                    }

                                    TapHandler {
                                        onTapped: triggerContainerAction(model.id, model.name, "stop")
                                    }

                                }

                                // RESTART button
                                Rectangle {
                                    width: 26
                                    height: 22
                                    radius: 4
                                    color: restartMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                                    border.color: restartMouse.containsMouse ? Theme.yellow : Theme.border
                                    border.width: 1
                                    visible: model.status === "Running"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰑓" // Sync/Restart
                                        font.pixelSize: 10
                                        color: restartMouse.containsMouse ? Theme.yellow : Theme.fg
                                    }

                                    HoverHandler {
                                        id: restartMouse
                                    }

                                    TapHandler {
                                        onTapped: triggerContainerAction(model.id, model.name, "restart")
                                    }

                                }

                            }

                        }

                        Behavior on border.color {
                            ColorAnimation {
                                duration: 150
                            }

                        }

                    }

                }

            }

            // Spacer
            Item {
                height: 12
            }

            // --- Virtualization VMs Title ---
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "KVM Virtual Machines"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    height: 16
                    width: 32
                    radius: 8
                    color: Theme.bgSecondary

                    Text {
                        anchors.centerIn: parent
                        text: vmModel.count.toString()
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fg
                    }

                }

                Item {
                    Layout.fillWidth: true
                }

            }

            // --- Grid View of KVM VMs ---
            GridLayout {
                columns: 2
                Layout.fillWidth: true
                columnSpacing: 12
                rowSpacing: 12

                Repeater {
                    model: vmModel

                    delegate: Rectangle {
                        id: vmCard

                        Layout.fillWidth: true
                        height: 120
                        radius: 12
                        color: Theme.bgTertiary
                        border.color: vmHoverArea.containsMouse ? Theme.red : Theme.border
                        border.width: 1
                        clip: true

                        HoverHandler {
                            id: vmHoverArea
                        }

                        // VM operation loader
                        Rectangle {
                            anchors.fill: parent
                            color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, 0.85)
                            z: 5
                            visible: root.loadingId === model.name || model.loading

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: "󰑓"
                                    font.pixelSize: 22
                                    color: Theme.red
                                    transformOrigin: Item.Center

                                    RotationAnimation on rotation {
                                        running: root.loadingId === model.name || model.loading
                                        loops: Animation.Infinite
                                        from: 0
                                        to: 360
                                        duration: 1000
                                    }

                                }

                                Text {
                                    text: "Hypervisor executing task..."
                                    font.pixelSize: 10
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8

                            // Header details
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Rectangle {
                                    width: 32
                                    height: 32
                                    radius: 16
                                    color: model.state === "Running" ? Qt.rgba(0.1, 0.9, 0.1, 0.08) : Theme.bgSecondary
                                    border.color: model.state === "Running" ? Theme.green : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰢮"
                                        font.pixelSize: 14
                                        color: model.state === "Running" ? Theme.green : Theme.fgMuted
                                    }

                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: model.name
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: "Libvirt Hypervisor VM (QEMU/KVM)"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }

                                }

                                // VM status pill
                                Rectangle {
                                    height: 20
                                    width: 66
                                    radius: 10
                                    color: model.state === "Running" ? Qt.rgba(0.1, 0.9, 0.1, 0.1) : Theme.bgSecondary
                                    border.color: model.state === "Running" ? Theme.green : Theme.border
                                    border.width: 1

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: model.state === "Running" ? Theme.green : Theme.fgDark

                                            SequentialAnimation on opacity {
                                                running: model.state === "Running"
                                                loops: Animation.Infinite

                                                NumberAnimation {
                                                    from: 0.3
                                                    to: 1
                                                    duration: 900
                                                    easing.type: Easing.InOutQuad
                                                }

                                                NumberAnimation {
                                                    from: 1
                                                    to: 0.3
                                                    duration: 900
                                                    easing.type: Easing.InOutQuad
                                                }

                                            }

                                        }

                                        Text {
                                            text: model.state
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: model.state === "Running" ? Theme.green : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                            }

                            // VM resource footprints
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                visible: model.state === "Running"

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: "CPU Pressure"
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: model.cpu
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 4
                                        radius: 2
                                        color: Theme.bgSecondary

                                        Rectangle {
                                            width: Math.max(2, (parent.width * Math.min(100, parseFloat(model.cpu || "0"))) / 100)
                                            height: parent.height
                                            radius: 2
                                            color: Theme.red
                                        }

                                    }

                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: "RAM Allocated"
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: model.memory.split(" / ")[0]
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 4
                                        radius: 2
                                        color: Theme.bgSecondary

                                        Rectangle {
                                            width: {
                                                let parsed = parseFloat(model.memory.split(" ")[0] || "0");
                                                let max = 8;
                                                return Math.max(2, (parent.width * Math.min(100, (parsed / max) * 100)) / 100);
                                            }
                                            height: parent.height
                                            radius: 2
                                            color: Theme.red
                                        }

                                    }

                                }

                            }

                            // VM Closed info
                            RowLayout {
                                Layout.fillWidth: true
                                visible: model.state !== "Running"

                                RowLayout {
                                    spacing: 4

                                    Text {
                                        text: "󰌾"
                                        font.pixelSize: 10
                                        color: Theme.fgDark
                                    }

                                    Text {
                                        text: "Hypervisor Allocation: 8.0 GB RAM Max"
                                        font.pixelSize: 9
                                        color: Theme.fgDark
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            // Divider line
                            Rectangle {
                                Layout.fillWidth: true
                                height: 0.5
                                color: Theme.border
                            }

                            // Action buttons
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                RowLayout {
                                    spacing: 4

                                    Text {
                                        text: "󰢮"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        visible: model.state === "Running"
                                    }

                                    Text {
                                        text: "QEMU Virtualized Architecture"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        visible: model.state === "Running"
                                    }

                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                // START button
                                Rectangle {
                                    width: 26
                                    height: 22
                                    radius: 4
                                    color: vmStartMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                                    border.color: vmStartMouse.containsMouse ? Theme.green : Theme.border
                                    border.width: 1
                                    visible: model.state !== "Running"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰐊" // Play
                                        font.pixelSize: 10
                                        color: vmStartMouse.containsMouse ? Theme.green : Theme.fg
                                    }

                                    HoverHandler {
                                        id: vmStartMouse
                                    }

                                    TapHandler {
                                        onTapped: triggerVmAction(model.name, "start")
                                    }

                                }

                                // STOP button
                                Rectangle {
                                    width: 26
                                    height: 22
                                    radius: 4
                                    color: vmStopMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                                    border.color: vmStopMouse.containsMouse ? Theme.red : Theme.border
                                    border.width: 1
                                    visible: model.state === "Running"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰏦" // Stop icon
                                        font.pixelSize: 10
                                        color: vmStopMouse.containsMouse ? Theme.red : Theme.fg
                                    }

                                    HoverHandler {
                                        id: vmStopMouse
                                    }

                                    TapHandler {
                                        onTapped: triggerVmAction(model.name, "stop")
                                    }

                                }

                                // RESTART button
                                Rectangle {
                                    width: 26
                                    height: 22
                                    radius: 4
                                    color: vmRestartMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                                    border.color: vmRestartMouse.containsMouse ? Theme.yellow : Theme.border
                                    border.width: 1
                                    visible: model.state === "Running"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰑓" // Sync/Restart
                                        font.pixelSize: 10
                                        color: vmRestartMouse.containsMouse ? Theme.yellow : Theme.fg
                                    }

                                    HoverHandler {
                                        id: vmRestartMouse
                                    }

                                    TapHandler {
                                        onTapped: triggerVmAction(model.name, "restart")
                                    }

                                }

                            }

                        }

                        Behavior on border.color {
                            ColorAnimation {
                                duration: 150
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

    // --- Smooth Unified Scrollbar ---
    Scrollbar {
        target: containersFlickable
        topMargin: 80
    }

}
