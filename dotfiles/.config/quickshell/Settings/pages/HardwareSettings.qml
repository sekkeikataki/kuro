import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property var hardwareData: null
    property bool isLoading: true
    property string activeRamLocator: ""
    property real fanAngle: 0
    property real currentRpm: 0

    // --- Core Refresh Logic ---
    function refreshHardware() {
        hardwareScanner.running = false;
        hardwareScanner.running = true;
    }

    Component.onCompleted: {
        refreshHardware();
    }

    // Process executor for update_hardware.py
    Process {
        id: hardwareScanner

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_hardware.py"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    root.hardwareData = parsed;
                    // Set active RAM locator to first slot if none selected yet
                    if (root.activeRamLocator === "" && parsed.memory && parsed.memory.devices.length > 0) {
                        // Find first active slot, else first slot
                        let activeFound = false;
                        for (let i = 0; i < parsed.memory.devices.length; i++) {
                            if (parsed.memory.devices[i].active) {
                                root.activeRamLocator = parsed.memory.devices[i].locator;
                                activeFound = true;
                                break;
                            }
                        }
                        if (!activeFound)
                            root.activeRamLocator = parsed.memory.devices[0].locator;

                    }
                    root.currentRpm = parsed.sensors.fans.length > 0 ? parsed.sensors.fans[0].value : 0;
                } catch (e) {
                    root.currentRpm = 0;
                    console.log("Error parsing hardware JSON: " + e);
                }
                root.isLoading = false;
            }
        }

    }

    // Live diagnostics real-time sensors updater
    Timer {
        id: sensorTimer

        interval: 2000
        running: !root.isLoading && root.visible
        repeat: true
        onTriggered: {
            hardwareScanner.running = false;
            hardwareScanner.running = true;
        }
    }

    // Spin fan icon rotation timer
    Timer {
        interval: 16 // ~60 FPS smooth animation
        running: root.currentRpm > 0 && root.visible
        repeat: true
        onTriggered: {
            // Degrees per second = (RPM / 60) * 360 = RPM * 6
            // Degrees per 16ms = (RPM * 6) * 0.016
            let deg = (root.currentRpm * 6) * 0.016;
            root.fanAngle = (root.fanAngle + deg) % 360;
        }
    }

    // --- Loading Overlay ---
    Rectangle {
        id: loadingOverlay

        anchors.fill: parent
        color: Theme.bgSecondary
        z: 99
        visible: root.isLoading

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12

            Text {
                text: "󰚔"
                font.pixelSize: 32
                color: Theme.red
                Layout.alignment: Qt.AlignHCenter

                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 1000
                    loops: Animation.Infinite
                    running: root.isLoading
                }

            }

            Text {
                text: "Probing hardware diagnostics..."
                font.pixelSize: 11
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                Layout.alignment: Qt.AlignHCenter
            }

        }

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
            anchors.topMargin: 20
            spacing: 20

            // Header Section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Hardware Specifications & Diagnostics"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    RowLayout {
                        spacing: 6

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: Theme.green
                        }

                        Text {
                            text: "Live monitoring enabled (sensors update every 2s)"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Refresh Button
                Rectangle {
                    width: 80
                    height: 32
                    radius: 6
                    color: refreshHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰚔"
                            font.pixelSize: 12
                            color: Theme.fgMuted
                        }

                        Text {
                            text: "Refresh"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: refreshHover
                    }

                    TapHandler {
                        onTapped: {
                            root.isLoading = true;
                            root.refreshHardware();
                        }
                    }

                }

            }

            // Section 1: Motherboard & CPU Overview Side-by-Side
            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                // Motherboard Details
                Rectangle {
                    Layout.fillWidth: true
                    height: 130
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        Text {
                            text: "Motherboard Specs"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.red
                            font.family: Theme.fontFamily
                        }

                        GridLayout {
                            columns: 2
                            rowSpacing: 4
                            columnSpacing: 10
                            Layout.fillWidth: true

                            Text {
                                text: "Manufacturer:"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hardwareData ? root.hardwareData.motherboard.board_vendor : "..."
                                font.pixelSize: 9
                                color: Theme.fg
                                font.bold: true
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: "Model / Board:"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hardwareData ? root.hardwareData.motherboard.board_name : "..."
                                font.pixelSize: 9
                                color: Theme.fg
                                font.bold: true
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: "BIOS Version:"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hardwareData ? root.hardwareData.motherboard.bios_version + " (" + root.hardwareData.motherboard.bios_date + ")" : "..."
                                font.pixelSize: 9
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                        }

                    }

                }

                // CPU Details
                Rectangle {
                    Layout.fillWidth: true
                    height: 130
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6

                        Text {
                            text: "CPU Specs"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.red
                            font.family: Theme.fontFamily
                        }

                        GridLayout {
                            columns: 2
                            rowSpacing: 4
                            columnSpacing: 10
                            Layout.fillWidth: true

                            Text {
                                text: "Model:"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hardwareData ? root.hardwareData.cpu.model : "..."
                                font.pixelSize: 9
                                color: Theme.fg
                                font.bold: true
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: "Cores / Threads:"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hardwareData ? root.hardwareData.cpu.cores + " Cores / " + root.hardwareData.cpu.threads + " Threads (" + root.hardwareData.cpu.total_cpus + " vCPUs)" : "..."
                                font.pixelSize: 9
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Frequency Range:"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: {
                                    if (!root.hardwareData)
                                        return "...";

                                    let min_f = parseFloat(root.hardwareData.cpu.min_freq);
                                    let max_f = parseFloat(root.hardwareData.cpu.max_freq);
                                    if (isNaN(min_f) || isNaN(max_f))
                                        return "N/A";

                                    return (min_f).toFixed(0) + " - " + (max_f).toFixed(0) + " MHz";
                                }
                                font.pixelSize: 9
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // Section 2: Motherboard DIMM Slots Layout (Visual memory visualizer)
            Rectangle {
                Layout.fillWidth: true
                height: 200
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                clip: true

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 20

                    // Left Side: Memory Slots Visualizer
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "Motherboard DIMM Slots Layout"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Max Capacity: " + (root.hardwareData ? root.hardwareData.memory.max_capacity : "...") + " • Installed Slots: " + (root.hardwareData ? root.hardwareData.memory.num_slots : "...")
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Item {
                            height: 8
                        }

                        // Visual Slots row
                        RowLayout {
                            spacing: 12
                            Layout.alignment: Qt.AlignVCenter

                            Repeater {
                                model: root.hardwareData ? root.hardwareData.memory.devices : []

                                delegate: Rectangle {
                                    id: slotRect

                                    width: 44
                                    height: 100
                                    radius: 6
                                    color: modelData.active ? (root.activeRamLocator === modelData.locator ? Theme.redBg : Theme.bgSecondary) : Theme.bgSecondary
                                    border.color: modelData.active ? (root.activeRamLocator === modelData.locator ? Theme.red : Theme.fgDark) : Theme.border
                                    border.width: root.activeRamLocator === modelData.locator ? 2 : 1

                                    // Vertical accent representation of a RAM stick
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 8
                                        width: 5
                                        height: 84
                                        radius: 2.5
                                        color: modelData.active ? Theme.red : Theme.bgTertiary
                                        opacity: modelData.active ? 1 : 0.2

                                        // RGB / Accent tag on active RAM sticks
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 20
                                            radius: 2.5
                                            color: Theme.yellow
                                            visible: modelData.active
                                        }

                                    }

                                    // Label inside slot
                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 4
                                        anchors.bottomMargin: 6
                                        spacing: 1

                                        Item {
                                            Layout.fillHeight: true
                                        }

                                        Text {
                                            text: modelData.locator
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                            Layout.alignment: Qt.AlignHCenter
                                        }

                                        Text {
                                            text: modelData.active ? modelData.size : "Empty"
                                            font.pixelSize: 7
                                            color: modelData.active ? Theme.fg : Theme.fgDark
                                            font.bold: modelData.active
                                            font.family: Theme.fontFamily
                                            Layout.alignment: Qt.AlignHCenter
                                        }

                                    }

                                    TapHandler {
                                        onTapped: root.activeRamLocator = modelData.locator
                                    }

                                }

                            }

                        }

                    }

                    // Right Side: Selected RAM Slot details panel
                    Rectangle {
                        Layout.preferredWidth: 260
                        Layout.fillHeight: true
                        radius: 8
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        ColumnLayout {
                            property var activeDevice: {
                                if (!root.hardwareData)
                                    return null;

                                let devices = root.hardwareData.memory.devices;
                                for (let i = 0; i < devices.length; i++) {
                                    if (devices[i].locator === root.activeRamLocator)
                                        return devices[i];

                                }
                                return null;
                            }

                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            Text {
                                text: parent.activeDevice ? "Slot " + parent.activeDevice.locator + " Details" : "Select a Memory Slot"
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.red
                                font.family: Theme.fontFamily
                            }

                            // Detailed text info
                            ColumnLayout {
                                spacing: 3
                                Layout.fillWidth: true
                                visible: parent.activeDevice !== null && parent.activeDevice.active

                                RowLayout {
                                    Text {
                                        text: "Status:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "Installed / Active"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.green
                                        font.family: Theme.fontFamily
                                    }

                                }

                                RowLayout {
                                    Text {
                                        text: "Capacity:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: parent.activeDevice ? parent.activeDevice.size : ""
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                RowLayout {
                                    Text {
                                        text: "Type:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: parent.activeDevice ? parent.activeDevice.type : ""
                                        font.pixelSize: 8
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                RowLayout {
                                    Text {
                                        text: "Speed:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: parent.activeDevice ? parent.activeDevice.configured_speed : ""
                                        font.pixelSize: 8
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                RowLayout {
                                    Text {
                                        text: "Manufacturer:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: parent.activeDevice ? parent.activeDevice.manufacturer : ""
                                        font.pixelSize: 8
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                                RowLayout {
                                    Text {
                                        text: "Part Number:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.preferredWidth: 60
                                    }

                                    Text {
                                        text: parent.activeDevice ? parent.activeDevice.part_number : ""
                                        font.pixelSize: 8
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                                RowLayout {
                                    Text {
                                        text: "Voltage:"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: parent.activeDevice ? parent.activeDevice.voltage : ""
                                        font.pixelSize: 8
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            ColumnLayout {
                                spacing: 4
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignCenter
                                visible: parent.activeDevice !== null && !parent.activeDevice.active

                                Text {
                                    text: "Slot is empty"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Text {
                                    text: "No module detected in this bank."
                                    font.pixelSize: 8
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    Layout.alignment: Qt.AlignHCenter
                                }

                            }

                            Text {
                                visible: parent.activeDevice === null
                                text: "Click on any memory slot representation to see details."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                            }

                        }

                    }

                }

            }

            // Section 3: GPU Specs & Live Activity
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "Graphics Processing Units (GPUs)"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Repeater {
                        model: root.hardwareData ? root.hardwareData.gpus : []

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 124
                            radius: 12
                            color: Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: "󰢮"
                                        font.pixelSize: 18
                                        color: Theme.red
                                    }

                                    ColumnLayout {
                                        spacing: 1
                                        Layout.fillWidth: true

                                        Text {
                                            text: modelData.model
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: "Driver: " + modelData.driver + " • PCI Slot: " + modelData.slot
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                // VRAM Usage
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    visible: modelData.vram_total > 0

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: "Dedicated VRAM"
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: (modelData.vram_used / 1024 / 1024 / 1024).toFixed(2) + " / " + (modelData.vram_total / 1024 / 1024 / 1024).toFixed(0) + " GB"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 5
                                        radius: 2.5
                                        color: Theme.bgSecondary

                                        Rectangle {
                                            width: parent.width * Math.min(1, Math.max(0, modelData.vram_used / modelData.vram_total))
                                            height: parent.height
                                            radius: 2.5
                                            color: Theme.red
                                        }

                                    }

                                }

                                // GPU Load
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2
                                    visible: modelData.busy_pct >= 0

                                    RowLayout {
                                        Layout.fillWidth: true

                                        Text {
                                            text: "GPU Busy Activity"
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: modelData.busy_pct + "%"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 5
                                        radius: 2.5
                                        color: Theme.bgSecondary

                                        Rectangle {
                                            width: parent.width * (modelData.busy_pct / 100)
                                            height: parent.height
                                            radius: 2.5
                                            color: Theme.red
                                        }

                                    }

                                }

                                Text {
                                    visible: modelData.vram_total <= 0 && modelData.busy_pct < 0
                                    text: "VRAM & utilization features not dynamically supported by controller."
                                    font.pixelSize: 8
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                }

                            }

                        }

                    }

                }

            }

            // Section 4: Real-time Sensors Dashboard
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Real-Time Hardware Diagnostics & Sensors"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                // Temperatures Flow Grid
                Text {
                    text: "Temperatures"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: root.hardwareData ? root.hardwareData.sensors.temperatures : []

                        delegate: Rectangle {
                            width: 140
                            height: 48
                            radius: 8
                            color: Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    text: "󰏈"
                                    font.pixelSize: 14
                                    color: modelData.value > 75 ? Theme.red : (modelData.value > 55 ? Theme.yellow : Theme.fgMuted)
                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: modelData.label
                                        font.pixelSize: 7
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: modelData.value.toFixed(1) + modelData.unit
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: modelData.value > 75 ? Theme.red : (modelData.value > 55 ? Theme.yellow : Theme.fg)
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                    }

                }

                // Fan Speeds Flow Grid
                Text {
                    text: "Active Fan RPM"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    Layout.topMargin: 6
                    visible: root.hardwareData && root.hardwareData.sensors.fans.length > 0
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.hardwareData && root.hardwareData.sensors.fans.length > 0

                    Repeater {
                        model: root.hardwareData ? root.hardwareData.sensors.fans : []

                        delegate: Rectangle {
                            width: 140
                            height: 48
                            radius: 8
                            color: Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                // Spinning Fan Icon Animation
                                Item {
                                    width: 16
                                    height: 16
                                    Layout.alignment: Qt.AlignVCenter

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰈐"
                                        font.pixelSize: 16
                                        color: Theme.red
                                        transformOrigin: Item.Center
                                        rotation: root.fanAngle
                                    }

                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: modelData.label
                                        font.pixelSize: 7
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: modelData.value + " " + modelData.unit
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                    }

                }

                // Voltages & Power Flow Grid
                Text {
                    text: "Power Consumption & Voltages"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    Layout.topMargin: 6
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: {
                            if (!root.hardwareData)
                                return [];

                            let arr = [];
                            let powers = root.hardwareData.sensors.power;
                            for (let i = 0; i < powers.length; i++) {
                                arr.push({
                                    "label": powers[i].label,
                                    "value": powers[i].value,
                                    "unit": powers[i].unit,
                                    "isPower": true
                                });
                            }
                            let volts = root.hardwareData.sensors.voltages;
                            for (let i = 0; i < volts.length; i++) {
                                arr.push({
                                    "label": volts[i].label,
                                    "value": volts[i].value,
                                    "unit": volts[i].unit,
                                    "isPower": false
                                });
                            }
                            return arr;
                        }

                        delegate: Rectangle {
                            width: 140
                            height: 48
                            radius: 8
                            color: Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 8
                                spacing: 8

                                Text {
                                    text: modelData.isPower ? "󰓅" : "󱐋"
                                    font.pixelSize: 14
                                    color: Theme.yellow
                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: modelData.label
                                        font.pixelSize: 7
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: modelData.value.toFixed(2) + " " + modelData.unit
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                    }

                }

            }

            Item {
                height: 10
            }

        }

    }

    // Smooth Scrollbar
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
