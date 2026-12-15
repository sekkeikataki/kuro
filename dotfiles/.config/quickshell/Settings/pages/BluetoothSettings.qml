import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    property bool btAvailable: false
    property bool bluetoothPowered: false
    property bool scanning: false
    property bool demoMode: false
    // Paired devices list
    property var devices: []
    // Discovered devices list
    property var discoveredDevices: []
    // Currently connecting/pairing MAC address
    property string activeActionMac: ""

    function togglePower(enable) {
        if (root.demoMode) {
            root.bluetoothPowered = enable;
            if (!enable) {
                root.scanning = false;
                root.discoveredDevices = [];
            }
            return ;
        }
        powerAction.running = false;
        powerAction.command = ["bluetoothctl", "power", enable ? "on" : "off"];
        powerAction.running = true;
    }

    // Helper functions for discoverable devices
    function isPaired(mac) {
        for (let i = 0; i < root.devices.length; i++) {
            if (root.devices[i].mac === mac)
                return true;

        }
        return false;
    }

    function hasDiscovered(mac) {
        for (let i = 0; i < root.discoveredDevices.length; i++) {
            if (root.discoveredDevices[i].mac === mac)
                return true;

        }
        return false;
    }

    function updateDiscoveredRssi(mac, rssi) {
        let list = root.discoveredDevices.slice();
        let updated = false;
        for (let i = 0; i < list.length; i++) {
            if (list[i].mac === mac) {
                list[i].rssi = rssi;
                updated = true;
                break;
            }
        }
        if (updated)
            root.discoveredDevices = list;

    }

    function updateDiscoveredName(mac, name) {
        let list = root.discoveredDevices.slice();
        let updated = false;
        for (let i = 0; i < list.length; i++) {
            if (list[i].mac === mac) {
                list[i].name = name;
                list[i].category = guessCategoryByName(name);
                updated = true;
                break;
            }
        }
        if (updated)
            root.discoveredDevices = list;

    }

    function guessCategoryByName(name) {
        let n = name.toLowerCase();
        if (n.includes("head") || n.includes("phone") || n.includes("buds") || n.includes("speaker") || n.includes("audio") || n.includes("wh-"))
            return "headset";
        else if (n.includes("key") || n.includes("kb") || n.includes("board"))
            return "keyboard";
        else if (n.includes("mouse") || n.includes("track") || n.includes("touch"))
            return "mouse";
        else if (n.includes("phone") || n.includes("pixel") || n.includes("iphone") || n.includes("galaxy") || n.includes("android"))
            return "phone";
        else if (n.includes("controller") || n.includes("gamepad") || n.includes("xbox") || n.includes("playstation") || n.includes("dualsense"))
            return "controller";
        return "other";
    }

    function startScan() {
        console.log("[BT-DEBUG] startScan CALLED bluetoothPowered=" + root.bluetoothPowered + " scanning=" + root.scanning + " demoMode=" + root.demoMode);
        if (!root.bluetoothPowered)
            return ;

        if (root.scanning)
            return ;

        root.scanning = true;
        root.discoveredDevices = [];
        if (root.demoMode) {
            demoScanTimer.count = 0;
            demoScanTimer.start();
            return ;
        }
        scanAction.running = false;
        scanAction.running = true;
    }

    function stopScan() {
        root.scanning = false;
        if (root.demoMode) {
            demoScanTimer.stop();
            return ;
        }
        scanAction.running = false;
    }

    function connectDevice(mac) {
        if (root.activeActionMac !== "")
            return ;

        root.activeActionMac = mac;
        if (root.demoMode) {
            demoActionTimer.pendingMac = mac;
            demoActionTimer.actionType = "connect";
            demoActionTimer.start();
            return ;
        }
        deviceAction.running = false;
        deviceAction.command = ["bluetoothctl", "connect", mac];
        deviceAction.running = true;
    }

    function disconnectDevice(mac) {
        if (root.activeActionMac !== "")
            return ;

        root.activeActionMac = mac;
        if (root.demoMode) {
            let list = root.devices.slice();
            for (let i = 0; i < list.length; i++) {
                if (list[i].mac === mac) {
                    list[i].connected = false;
                    break;
                }
            }
            root.devices = list;
            root.activeActionMac = "";
            return ;
        }
        deviceAction.running = false;
        deviceAction.command = ["bluetoothctl", "disconnect", mac];
        deviceAction.running = true;
    }

    // Unpair (Remove) Device
    function unpairDevice(mac) {
        if (root.activeActionMac !== "")
            return ;

        root.activeActionMac = mac;
        if (root.demoMode) {
            let list = [];
            for (let i = 0; i < root.devices.length; i++) {
                if (root.devices[i].mac !== mac)
                    list.push(root.devices[i]);

            }
            root.devices = list;
            root.activeActionMac = "";
            return ;
        }
        deviceAction.running = false;
        deviceAction.command = ["bluetoothctl", "remove", mac];
        deviceAction.running = true;
    }

    // Pair and connect device instantly
    function pairDevice(mac) {
        console.log("[BT-DEBUG] pairDevice CALLED mac=" + mac + " demoMode=" + root.demoMode + " btAvailable=" + root.btAvailable + " bluetoothPowered=" + root.bluetoothPowered + " activeActionMac=" + root.activeActionMac);
        if (root.activeActionMac !== "")
            return ;

        root.activeActionMac = mac;
        if (root.demoMode) {
            demoActionTimer.pendingMac = mac;
            demoActionTimer.actionType = "pair";
            demoActionTimer.start();
            return ;
        }
        deviceAction.running = false;
        deviceAction.command = ["sh", "-c", "printf 'agent on\\ndefault-agent\\npair " + mac + "\\nyes\\nyes\\ntrust " + mac + "\\nconnect " + mac + "\\nquit\\n' | timeout 25 bluetoothctl"];
        console.log("[BT-DEBUG] pairDevice mac=" + mac + " cmd=" + JSON.stringify(deviceAction.command));
        deviceAction.running = true;
    }

    function initDemoMode() {
        root.devices = [{
            "mac": "00:1A:7D:DA:71:11",
            "name": "Sony WH-1000XM4",
            "connected": true,
            "paired": true,
            "trusted": true,
            "battery": 80,
            "category": "headset"
        }, {
            "mac": "00:1A:7D:DA:72:22",
            "name": "Keychron K2",
            "connected": false,
            "paired": true,
            "trusted": true,
            "battery": 45,
            "category": "keyboard"
        }, {
            "mac": "00:1A:7D:DA:73:33",
            "name": "Logitech MX Master 3S",
            "connected": false,
            "paired": true,
            "trusted": true,
            "battery": 90,
            "category": "mouse"
        }, {
            "mac": "00:1A:7D:DA:74:44",
            "name": "DualSense Controller",
            "connected": false,
            "paired": true,
            "trusted": true,
            "battery": null,
            "category": "controller"
        }, {
            "mac": "00:1A:7D:DA:75:55",
            "name": "iPhone 15 Pro",
            "connected": false,
            "paired": true,
            "trusted": true,
            "battery": null,
            "category": "phone"
        }];
    }

    onBluetoothPoweredChanged: {
        if (!root.demoMode) {
            if (root.bluetoothPowered && root.btAvailable) {
                listDevices.running = false;
                listDevices.running = true;
            } else {
                root.devices = [];
                root.discoveredDevices = [];
            }
        }
    }
    onDemoModeChanged: {
        if (root.demoMode) {
            initDemoMode();
        } else {
            root.devices = [];
            root.discoveredDevices = [];
            root.scanning = false;
            checkTimer.triggered();
        }
    }
    Component.onCompleted: {
        console.log("[BT-DEBUG] BluetoothSettings page INSTANCE CREATED");
        if (root.demoMode)
            initDemoMode();

    }

    // Check power and availability status without blocking
    Process {
        id: checkPower

        command: ["sh", "-c", "if [ -d /sys/class/bluetooth ]; then echo \"AVAILABLE: yes\"; timeout 1 bluetoothctl show | grep -q \"Powered: yes\" && echo \"POWERED: yes\" || echo \"POWERED: no\"; else echo \"AVAILABLE: no\"; echo \"POWERED: no\"; fi"]
        running: true

        stdout: SplitParser {
            onRead: (data) => {
                let lines = data.trim().split("\n");
                lines.forEach((line) => {
                    if (line.includes("AVAILABLE: yes")) {
                        root.btAvailable = true;
                    } else if (line.includes("AVAILABLE: no")) {
                        root.btAvailable = false;
                        // Automatically enable demo mode if no real hardware is found
                        root.demoMode = true;
                    } else if (line.includes("POWERED: yes"))
                        root.bluetoothPowered = true;
                    else if (line.includes("POWERED: no"))
                        root.bluetoothPowered = false;
                });
            }
        }

    }

    // Periodic check timer
    Timer {
        id: checkTimer

        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.demoMode) {
                checkPower.running = false;
                checkPower.running = true;
                if (root.btAvailable && root.bluetoothPowered && !root.scanning) {
                    listDevices.running = false;
                    listDevices.running = true;
                }
            }
        }
    }

    // List devices using aggregated python helper
    Process {
        id: listDevices

        command: ["/home/sekkei/.config/quickshell/scripts/bluetooth_helper.py"]

        stdout: StdioCollector {
            onStreamFinished: {
                if (root.demoMode)
                    return ;

                try {
                    let parsed = JSON.parse(text.trim());
                    if (Array.isArray(parsed))
                        root.devices = parsed;

                } catch (e) {
                    console.log("Error parsing bluetooth helper output:", e);
                }
            }
        }

    }

    // Bluetooth controllers commands
    Process {
        id: powerAction

        stdout: StdioCollector {
            onStreamFinished: {
                checkTimer.triggered();
            }
        }

    }

    // Scanning action
    Process {
        id: scanAction

        command: ["stdbuf", "-oL", "bluetoothctl", "scan", "on"]
        onRunningChanged: {
            console.log("[BT-DEBUG] scanAction running changed to=" + running);
            if (!running)
                root.scanning = false;

        }

        stdout: SplitParser {
            onRead: (data) => {
                if (root.demoMode)
                    return ;

                let lines = data.trim().split("\n");
                lines.forEach((line) => {
                    // Strip ANSI escape codes that interfere with regex matching
                    let cleanLine = line.replace(/\x1b\[[0-9;]*m/g, "");
                    
                    let newMatch = cleanLine.match(/^\[NEW\]\s+Device\s+([0-9A-Fa-f:]{17})\s+(.*)$/);
                    if (newMatch) {
                        let mac = newMatch[1];
                        let name = newMatch[2];
                        if (!isPaired(mac) && !hasDiscovered(mac)) {
                            let devType = guessCategoryByName(name);
                            let list = root.discoveredDevices.slice();
                            list.push({
                                "mac": mac,
                                "name": name,
                                "rssi": -80,
                                "category": devType
                            });
                            root.discoveredDevices = list;
                        }
                    }
                    let chgMatch = cleanLine.match(/^\[CHG\]\s+Device\s+([0-9A-Fa-f:]{17})\s+RSSI:\s+(-?\d+)$/);
                    if (chgMatch) {
                        let mac = chgMatch[1];
                        let rssi = parseInt(chgMatch[2]);
                        updateDiscoveredRssi(mac, rssi);
                    }
                    let nameMatch = cleanLine.match(/^\[CHG\]\s+Device\s+([0-9A-Fa-f:]{17})\s+Name:\s+(.*)$/);
                    if (nameMatch) {
                        let mac = nameMatch[1];
                        let name = nameMatch[2];
                        updateDiscoveredName(mac, name);
                    }
                });
            }
        }

    }

    // Connect/Disconnect Action execution
    Process {
        id: deviceAction

        stdout: StdioCollector {
            onStreamFinished: {
                console.log("[BT-DEBUG] deviceAction finished. activeActionMac was=" + root.activeActionMac + " output=" + text);
                root.activeActionMac = "";
                checkTimer.triggered();
            }
        }

    }

    // Interactive Demo Simulation Timers
    Timer {
        id: demoScanTimer

        property int count: 0

        interval: 1000
        repeat: true
        onTriggered: {
            count++;
            if (count === 1) {
                root.discoveredDevices = [{
                    "mac": "00:1A:7D:DA:81:11",
                    "name": "Bose QuietComfort 45",
                    "rssi": -55,
                    "category": "headset"
                }];
            } else if (count === 2) {
                root.discoveredDevices = [{
                    "mac": "00:1A:7D:DA:81:11",
                    "name": "Bose QuietComfort 45",
                    "rssi": -52,
                    "category": "headset"
                }, {
                    "mac": "00:1A:7D:DA:82:22",
                    "name": "Apple Magic Trackpad",
                    "rssi": -72,
                    "category": "mouse"
                }];
            } else if (count === 3) {
                root.discoveredDevices = [{
                    "mac": "00:1A:7D:DA:81:11",
                    "name": "Bose QuietComfort 45",
                    "rssi": -50,
                    "category": "headset"
                }, {
                    "mac": "00:1A:7D:DA:82:22",
                    "name": "Apple Magic Trackpad",
                    "rssi": -70,
                    "category": "mouse"
                }, {
                    "mac": "00:1A:7D:DA:83:33",
                    "name": "Pixel 8 Pro",
                    "rssi": -60,
                    "category": "phone"
                }];
            } else if (count === 4) {
                root.discoveredDevices = [{
                    "mac": "00:1A:7D:DA:81:11",
                    "name": "Bose QuietComfort 45",
                    "rssi": -48,
                    "category": "headset"
                }, {
                    "mac": "00:1A:7D:DA:82:22",
                    "name": "Apple Magic Trackpad",
                    "rssi": -70,
                    "category": "mouse"
                }, {
                    "mac": "00:1A:7D:DA:83:33",
                    "name": "Pixel 8 Pro",
                    "rssi": -58,
                    "category": "phone"
                }, {
                    "mac": "00:1A:7D:DA:84:44",
                    "name": "Xbox Wireless Controller",
                    "rssi": -85,
                    "category": "controller"
                }];
            } else if (count >= 5) {
                demoScanTimer.stop();
                root.scanning = false;
                count = 0;
            }
        }
    }

    Timer {
        id: demoActionTimer

        property string pendingMac: ""
        property string actionType: "" // "connect", "pair"

        interval: 1500
        repeat: false
        onTriggered: {
            if (actionType === "connect") {
                let list = root.devices.slice();
                for (let i = 0; i < list.length; i++) {
                    if (list[i].mac === pendingMac) {
                        list[i].connected = true;
                        if (list[i].battery === null)
                            list[i].battery = 100;

                        break;
                    }
                }
                root.devices = list;
            } else if (actionType === "pair") {
                let discovered = null;
                for (let i = 0; i < root.discoveredDevices.length; i++) {
                    if (root.discoveredDevices[i].mac === pendingMac) {
                        discovered = root.discoveredDevices[i];
                        break;
                    }
                }
                if (discovered) {
                    let list = root.devices.slice();
                    list.push({
                        "mac": discovered.mac,
                        "name": discovered.name,
                        "connected": true,
                        "paired": true,
                        "trusted": true,
                        "battery": 95,
                        "category": discovered.category
                    });
                    root.devices = list;
                    let discList = [];
                    for (let i = 0; i < root.discoveredDevices.length; i++) {
                        if (root.discoveredDevices[i].mac !== pendingMac)
                            discList.push(root.discoveredDevices[i]);

                    }
                    root.discoveredDevices = discList;
                }
            }
            root.activeActionMac = "";
        }
    }

    // Premium Scrollable Layout
    Flickable {
        id: btList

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

            // Demo Mode Warning Banner
            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 8
                color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.08)
                border.color: Theme.yellow
                border.width: 1
                visible: root.demoMode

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
                        text: root.btAvailable ? "Running in Demo Preview Mode for testing." : "No Bluetooth Adapter Found. Running in interactive Demo Mode."
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        width: 58
                        height: 20
                        radius: 4
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Exit Demo"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                root.demoMode = false;
                            }
                        }

                    }

                }

            }

            // Status Circle Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 20

                // Glowing circular ring
                Rectangle {
                    id: statusRing

                    width: 72
                    height: 72
                    radius: 36
                    color: Theme.bgSecondary
                    border.color: !root.bluetoothPowered ? Theme.border : (root.scanning || root.activeActionMac !== "" ? Theme.red : Theme.redBg)
                    border.width: 2

                    // Glow effect
                    Rectangle {
                        anchors.fill: parent
                        radius: 36
                        color: "transparent"
                        border.color: Theme.red
                        border.width: 4
                        opacity: (root.scanning || root.activeActionMac !== "") ? 0.3 : 0
                        scale: (root.scanning || root.activeActionMac !== "") ? 1.1 : 1

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 500
                            }

                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: 500
                                easing.type: Easing.OutBack
                            }

                        }

                    }

                    // Nerdfont status icon
                    Text {
                        id: statusIcon

                        anchors.centerIn: parent
                        font.pixelSize: 32
                        color: !root.bluetoothPowered ? Theme.fgDark : (root.activeActionMac !== "" ? Theme.red : (root.devices.some((d) => {
                            return d.connected;
                        }) ? Theme.green : Theme.fg))
                        text: {
                            if (!root.bluetoothPowered)
                                return "󰂲";

                            if (root.activeActionMac !== "")
                                return "󰂫";

                            if (root.scanning)
                                return "󰂰";

                            if (root.devices.some((d) => {
                                return d.connected;
                            }))
                                return "󰂱";

                            return "󰂯";
                        }

                        // Pulse animation for scanning / pairing
                        SequentialAnimation on opacity {
                            running: root.scanning || root.activeActionMac !== ""
                            loops: Animation.Infinite

                            NumberAnimation {
                                from: 1
                                to: 0.4
                                duration: 800
                                easing.type: Easing.InOutQuad
                            }

                            NumberAnimation {
                                from: 0.4
                                to: 1
                                duration: 800
                                easing.type: Easing.InOutQuad
                            }

                        }

                    }

                    Behavior on border.color {
                        ColorAnimation {
                            duration: 250
                        }

                    }

                }

                Column {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Bluetooth Settings"
                        font.pixelSize: 18
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: {
                            if (root.activeActionMac !== "")
                                return "Connecting/Pairing device...";

                            if (root.scanning)
                                return "Scanning for nearby discoverable devices...";

                            if (!root.bluetoothPowered)
                                return "Bluetooth is powered off.";

                            let activeCount = 0;
                            for (let i = 0; i < root.devices.length; i++) {
                                if (root.devices[i].connected)
                                    activeCount++;

                            }
                            if (activeCount > 0)
                                return "Connected to " + activeCount + " device" + (activeCount > 1 ? "s." : ".");

                            return "Bluetooth is active and discoverable.";
                        }
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

            }

            // Control Center Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: cardGrid.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: cardGrid

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    // Main Power Toggle
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        Text {
                            text: "󰂯"
                            font.pixelSize: 20
                            color: root.bluetoothPowered ? Theme.red : Theme.fgMuted
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "Bluetooth Power"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: !root.btAvailable && !root.demoMode ? "Hardware adapter offline" : (root.bluetoothPowered ? "Active and discoverable" : "Disabled")
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        // Power Toggle Switch
                        Rectangle {
                            width: 44
                            height: 24
                            radius: 12
                            color: root.bluetoothPowered ? Theme.redBg : Theme.bgSecondary
                            border.color: root.bluetoothPowered ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.bluetoothPowered ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                height: 20
                                radius: 10
                                color: root.bluetoothPowered ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutQuint
                                    }

                                }

                            }

                            TapHandler {
                                enabled: root.btAvailable || root.demoMode
                                onTapped: {
                                    root.togglePower(!root.bluetoothPowered);
                                }
                            }

                        }

                    }

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                        visible: root.bluetoothPowered
                    }

                    // Background Scan Toggle
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        visible: root.bluetoothPowered

                        Text {
                            text: "󰂰"
                            font.pixelSize: 20
                            color: root.scanning ? Theme.red : Theme.fgMuted

                            RotationAnimator on rotation {
                                running: root.scanning
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 2500
                            }

                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "Bluetooth Device Scanner"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.scanning ? "Searching for discoverable devices..." : "Search for new accessories"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        // Scanner Switch
                        Rectangle {
                            width: 44
                            height: 24
                            radius: 12
                            color: root.scanning ? Theme.redBg : Theme.bgSecondary
                            border.color: root.scanning ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.scanning ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                height: 20
                                radius: 10
                                color: root.scanning ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutQuint
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: {
                                    if (root.scanning)
                                        root.stopScan();
                                    else
                                        root.startScan();
                                }
                            }

                        }

                    }

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                        visible: !root.btAvailable
                    }

                    // Demo Mode Switch
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16
                        visible: !root.btAvailable

                        Text {
                            text: "󰗖"
                            font.pixelSize: 20
                            color: root.demoMode ? Theme.yellow : Theme.fgMuted
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Row {
                                spacing: 6

                                Text {
                                    text: "Interactive Demo Mode"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 34
                                    height: 14
                                    radius: 3
                                    color: Theme.redBg
                                    border.color: Theme.red
                                    border.width: 0.5
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        anchors.centerIn: parent
                                        text: "DEMO"
                                        font.pixelSize: 7
                                        font.bold: true
                                        color: Theme.red
                                    }

                                }

                            }

                            Text {
                                text: "Simulate Bluetooth scanner, pairing and connections."
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        // Demo Toggle Switch
                        Rectangle {
                            width: 44
                            height: 24
                            radius: 12
                            color: root.demoMode ? Theme.redBg : Theme.bgSecondary
                            border.color: root.demoMode ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.demoMode ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                height: 20
                                radius: 10
                                color: root.demoMode ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                        easing.type: Easing.OutQuint
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: {
                                    root.demoMode = !root.demoMode;
                                }
                            }

                        }

                    }

                }

            }

            // Paired Devices Section
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: root.bluetoothPowered && root.devices.length > 0

                Text {
                    text: "Paired & Trusted Devices"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: root.devices

                        delegate: Rectangle {
                            id: devCard

                            Layout.fillWidth: true
                            height: 60
                            radius: 10
                            color: modelData.connected ? Theme.redBg : (cardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                            border.color: modelData.connected ? Theme.red : (cardHover.hovered ? Theme.borderActive : Theme.border)
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 14

                                // Category Icon inside a small circle
                                Rectangle {
                                    width: 36
                                    height: 36
                                    radius: 18
                                    color: modelData.connected ? Theme.redBg : Theme.bgSecondary
                                    border.color: modelData.connected ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        font.pixelSize: 18
                                        color: modelData.connected ? Theme.red : Theme.fgMuted
                                        text: {
                                            let cat = modelData.category;
                                            if (cat === "headset")
                                                return "󰋋";

                                            if (cat === "keyboard")
                                                return "󰌌";

                                            if (cat === "mouse")
                                                return "󰍽";

                                            if (cat === "phone")
                                                return "󰏲";

                                            if (cat === "controller")
                                                return "󰊗";

                                            return "󰂯";
                                        }
                                    }

                                }

                                // Info Column
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Row {
                                        spacing: 8

                                        Text {
                                            text: modelData.name
                                            font.pixelSize: 13
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                            elide: Text.ElideRight
                                        }

                                        // Battery Badge if available
                                        Row {
                                            visible: modelData.battery !== null && modelData.battery !== undefined
                                            spacing: 3
                                            anchors.verticalCenter: parent.verticalCenter

                                            Text {
                                                font.pixelSize: 11
                                                color: {
                                                    let b = modelData.battery || 0;
                                                    if (b >= 50)
                                                        return Theme.green;

                                                    if (b >= 25)
                                                        return Theme.yellow;

                                                    return Theme.red;
                                                }
                                                text: {
                                                    let b = modelData.battery || 0;
                                                    if (b >= 90)
                                                        return "󰁹";

                                                    if (b >= 70)
                                                        return "󰂁";

                                                    if (b >= 50)
                                                        return "󰁾";

                                                    if (b >= 30)
                                                        return "󰁼";

                                                    return "󰁺";
                                                }
                                            }

                                            Text {
                                                text: (modelData.battery || 0) + "%"
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                    Text {
                                        text: {
                                            if (root.activeActionMac === modelData.mac)
                                                return modelData.connected ? "Disconnecting..." : "Connecting...";

                                            return modelData.connected ? "Connected" : "Disconnected • " + modelData.mac;
                                        }
                                        font.pixelSize: 10
                                        color: modelData.connected ? Theme.red : Theme.fgMuted
                                        font.family: Theme.fontFamily

                                        SequentialAnimation on opacity {
                                            running: root.activeActionMac === modelData.mac
                                            loops: Animation.Infinite

                                            NumberAnimation {
                                                from: 1
                                                to: 0.4
                                                duration: 600
                                            }

                                            NumberAnimation {
                                                from: 0.4
                                                to: 1
                                                duration: 600
                                            }

                                        }

                                    }

                                }

                                // Connect / Disconnect button
                                Rectangle {
                                    id: connBtn

                                    width: 80
                                    height: 26
                                    radius: 6
                                    color: root.activeActionMac === modelData.mac ? Theme.bgTertiary : (modelData.connected ? "transparent" : (btnHover.hovered ? Theme.red : Theme.redBg))
                                    border.color: Theme.red
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.activeActionMac === modelData.mac ? "Busy" : (modelData.connected ? "Disconnect" : "Connect")
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: modelData.connected ? Theme.fg : "white"
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: btnHover
                                    }

                                    TapHandler {
                                        enabled: root.activeActionMac === ""
                                        onTapped: {
                                            if (modelData.connected)
                                                root.disconnectDevice(modelData.mac);
                                            else
                                                root.connectDevice(modelData.mac);
                                        }
                                    }

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 120
                                        }

                                    }

                                }

                                // Unpair Button
                                Rectangle {
                                    id: trashBtn

                                    width: 28
                                    height: 26
                                    radius: 6
                                    color: trashHover.hovered ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.1) : "transparent"
                                    border.color: trashHover.hovered ? Theme.red : "transparent"
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.pixelSize: 13
                                        color: trashHover.hovered ? Theme.red : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: trashHover
                                    }

                                    TapHandler {
                                        enabled: root.activeActionMac === ""
                                        onTapped: {
                                            root.unpairDevice(modelData.mac);
                                        }
                                    }

                                }

                            }

                            HoverHandler {
                                id: cardHover
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                        }

                    }

                }

            }

            // Discoverable Devices Nearby List
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: root.bluetoothPowered && (root.scanning || root.discoveredDevices.length > 0)

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Discoverable Accessories Nearby"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.red
                        visible: root.scanning

                        SequentialAnimation on opacity {
                            running: root.scanning
                            loops: Animation.Infinite

                            NumberAnimation {
                                from: 1
                                to: 0.2
                                duration: 800
                            }

                            NumberAnimation {
                                from: 0.2
                                to: 1
                                duration: 800
                            }

                        }

                    }

                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.discoveredDevices.length > 0

                    Repeater {
                        model: root.discoveredDevices

                        delegate: Rectangle {
                            id: discCard

                            Layout.fillWidth: true
                            height: 54
                            radius: 10
                            color: cardHoverDisc.hovered ? Theme.bgSecondary : Theme.bgTertiary
                            border.color: cardHoverDisc.hovered ? Theme.borderActive : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 14

                                // Signal Strength
                                Text {
                                    font.pixelSize: 18
                                    color: Theme.fgMuted
                                    text: {
                                        let r = modelData.rssi || -80;
                                        if (r >= -60)
                                            return "󰤨";

                                        if (r >= -70)
                                            return "󰤥";

                                        if (r >= -80)
                                            return "󰤢";

                                        if (r >= -90)
                                            return "󰤟";

                                        return "󰤯";
                                    }
                                }

                                // Category Icon
                                Text {
                                    font.pixelSize: 14
                                    color: Theme.fgMuted
                                    text: {
                                        let cat = modelData.category;
                                        if (cat === "headset")
                                            return "󰋋";

                                        if (cat === "keyboard")
                                            return "󰌌";

                                        if (cat === "mouse")
                                            return "󰍽";

                                        if (cat === "phone")
                                            return "󰏲";

                                        if (cat === "controller")
                                            return "󰊗";

                                        return "󰂯";
                                    }
                                }

                                // Device Info
                                Column {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: modelData.name || "Unknown Device"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: modelData.mac + " • Signal: " + (modelData.rssi || -80) + " dBm"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Pair Button
                                Rectangle {
                                    width: 72
                                    height: 24
                                    radius: 6
                                    color: root.activeActionMac === modelData.mac ? Theme.bgTertiary : (btnHoverDisc.hovered ? Theme.red : Theme.redBg)
                                    border.color: Theme.red
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.activeActionMac === modelData.mac ? "Pairing..." : "Pair"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: "white"
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: btnHoverDisc
                                    }

                                    TapHandler {
                                        enabled: root.activeActionMac === ""
                                        onTapped: {
                                            console.log("[BT-DEBUG] Pair button TAPPED mac=" + modelData.mac);
                                            root.pairDevice(modelData.mac);
                                        }
                                    }

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 120
                                        }

                                    }

                                }

                            }

                            HoverHandler {
                                id: cardHoverDisc
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                        }

                    }

                }

                // Scanning placeholder
                Rectangle {
                    Layout.fillWidth: true
                    height: 60
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    visible: root.scanning && root.discoveredDevices.length === 0

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        Text {
                            text: "󰂰"
                            font.pixelSize: 24
                            color: Theme.red

                            RotationAnimator on rotation {
                                running: root.scanning
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 2000
                            }

                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "Searching for accessories..."
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Put your bluetooth device into pairing mode."
                                font.pixelSize: 10
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // Hardware Offline / Placeholder state
            ColumnLayout {
                Layout.fillWidth: true
                visible: !root.bluetoothPowered && !root.demoMode
                spacing: 16
                Layout.topMargin: 40

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: "󰂲"
                    font.pixelSize: 48
                    color: Theme.fgDark
                }

                Column {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.btAvailable ? "Bluetooth is Disabled" : "No Bluetooth Adapter Found"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.btAvailable ? "Enable Bluetooth Power to scan and connect to devices." : "Connect a Bluetooth USB adapter or activate demo mode to test controls."
                        font.pixelSize: 11
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                }

            }

            Item {
                height: 10
            }

        }

    }

    // Smooth scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: btList
        topMargin: 80
    }

}
