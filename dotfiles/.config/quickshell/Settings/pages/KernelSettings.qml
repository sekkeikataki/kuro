import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string swappiness: "60"
    property string fileMax: "1000000"
    property string somaxconn: "4096"
    property string vfsCachePressure: "100"
    property string sysrq: "16"
    property string activeSwappiness: "60"
    property string activeFileMax: "1000000"
    property string activeSomaxconn: "4096"
    property string activeVfsCachePressure: "100"
    property string activeSysrq: "16"
    // Kernel Specifications
    property string kernelRelease: "Loading..."
    property string kernelVersion: "Loading..."
    property string bootArgs: "Loading..."
    property string governor: "Loading..."
    // Status Banner Properties
    property string statusMessage: ""
    property string statusType: "" // "success", "error", "info"

    function refreshSettings() {
        readSysctlProcess.running = false;
        readSysctlProcess.running = true;
    }

    function applyChanges() {
        let allSettings = {
            "vm.swappiness": root.swappiness,
            "fs.file-max": root.fileMax,
            "net.core.somaxconn": root.somaxconn,
            "vm.vfs_cache_pressure": root.vfsCachePressure,
            "kernel.sysrq": root.sysrq
        };
        let jsonStr = JSON.stringify(allSettings);
        root.statusType = "info";
        root.statusMessage = "Applying kernel configurations and writing sysctl overrides (authenticating)...";
        saveSysctlProcess.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_sysctl.py", "write", "--json", jsonStr];
        saveSysctlProcess.running = false;
        saveSysctlProcess.running = true;
    }

    Component.onCompleted: {
        refreshSettings();
    }

    // --- Process Executors ---
    // 1. Read Process
    Process {
        id: readSysctlProcess

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_sysctl.py", "read"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    if (parsed && parsed.error) {
                        console.log("Error reading sysctl settings: " + parsed.error);
                        return ;
                    }
                    // Live active values
                    root.activeSwappiness = parsed.active["vm.swappiness"] || "60";
                    root.activeFileMax = parsed.active["fs.file-max"] || "1000000";
                    root.activeSomaxconn = parsed.active["net.core.somaxconn"] || "4096";
                    root.activeVfsCachePressure = parsed.active["vm.vfs_cache_pressure"] || "100";
                    root.activeSysrq = parsed.active["kernel.sysrq"] || "16";
                    // Initialize sliders/inputs to live values
                    root.swappiness = root.activeSwappiness;
                    root.fileMax = root.activeFileMax;
                    root.somaxconn = root.activeSomaxconn;
                    root.vfsCachePressure = root.activeVfsCachePressure;
                    root.sysrq = root.activeSysrq;
                    // Kernel specs
                    root.kernelRelease = parsed.kernel.release || "Unknown";
                    root.kernelVersion = parsed.kernel.version || "Unknown";
                    root.bootArgs = parsed.kernel.boot_args || "Unknown";
                    root.governor = parsed.kernel.governor || "Unknown";
                } catch (e) {
                    console.log("Error parsing sysctl JSON: " + e);
                }
            }
        }

    }

    // 2. Write Process
    Process {
        id: saveSysctlProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    if (parsed && parsed.success) {
                        root.statusType = "success";
                        root.statusMessage = "Kernel settings applied and written to /etc/sysctl.d/99-quickshell-tuner.conf successfully.";
                        statusTimer.start();
                        root.refreshSettings();
                    } else {
                        root.statusType = "error";
                        root.statusMessage = parsed.error || "Failed to write overrides.";
                    }
                } catch (e) {
                    root.statusType = "error";
                    root.statusMessage = "Authentication rejected or process execution failed.";
                }
            }
        }

    }

    Timer {
        id: statusTimer

        interval: 5000
        onTriggered: {
            root.statusMessage = "";
            root.statusType = "";
        }
    }

    // --- Main Visual Layout ---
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
                        text: "Kernel & Sysctl Tuner"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Optimize virtual memory, directory caches, system file descriptors, network backlogs, and safety keys."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Action Buttons
                RowLayout {
                    spacing: 12

                    // Discard Button
                    Rectangle {
                        width: 80
                        height: 28
                        radius: 6
                        color: discardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1
                        visible: root.swappiness !== root.activeSwappiness || root.fileMax !== root.activeFileMax || root.somaxconn !== root.activeSomaxconn || root.vfsCachePressure !== root.activeVfsCachePressure || root.sysrq !== root.activeSysrq

                        Text {
                            anchors.centerIn: parent
                            text: "Discard"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: discardHover
                        }

                        TapHandler {
                            onTapped: {
                                root.swappiness = root.activeSwappiness;
                                root.fileMax = root.activeFileMax;
                                root.somaxconn = root.activeSomaxconn;
                                root.vfsCachePressure = root.activeVfsCachePressure;
                                root.sysrq = root.activeSysrq;
                            }
                        }

                    }

                    // Refresh Button
                    Rectangle {
                        width: 80
                        height: 28
                        radius: 6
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
                            onTapped: root.refreshSettings()
                        }

                    }

                    // Master Save Button
                    Rectangle {
                        id: applyBtn

                        property bool hasChanges: root.swappiness !== root.activeSwappiness || root.fileMax !== root.activeFileMax || root.somaxconn !== root.activeSomaxconn || root.vfsCachePressure !== root.activeVfsCachePressure || root.sysrq !== root.activeSysrq

                        width: 140
                        height: 28
                        radius: 6
                        color: applyBtn.hasChanges ? (saveAllHover.hovered ? Theme.red : Theme.redBg) : Theme.bgTertiary
                        border.color: applyBtn.hasChanges ? Theme.red : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Apply Tunings"
                            font.pixelSize: 11
                            font.bold: true
                            color: applyBtn.hasChanges ? (saveAllHover.hovered ? Theme.bg : Theme.fg) : Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: saveAllHover

                            enabled: applyBtn.hasChanges
                        }

                        TapHandler {
                            enabled: applyBtn.hasChanges
                            onTapped: root.applyChanges()
                        }

                    }

                }

            }

            // Status Banner Alert
            Rectangle {
                Layout.fillWidth: true
                height: root.statusMessage !== "" ? 38 : 0
                visible: root.statusMessage !== ""
                radius: 8
                color: root.statusType === "success" ? "#1a3b1a" : (root.statusType === "error" ? "#3b1a1a" : "#222222")
                border.color: root.statusType === "success" ? Theme.green : (root.statusType === "error" ? Theme.red : Theme.border)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    Text {
                        text: root.statusType === "success" ? "✓" : (root.statusType === "error" ? "✕" : "ℹ")
                        font.bold: true
                        font.pixelSize: 12
                        color: root.statusType === "success" ? Theme.green : (root.statusType === "error" ? Theme.red : Theme.fgMuted)
                    }

                    Text {
                        text: root.statusMessage
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "✕"
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily

                        TapHandler {
                            onTapped: root.statusMessage = ""
                        }

                    }

                }

                Behavior on height {
                    NumberAnimation {
                        duration: 150
                    }

                }

            }

            // SECTION 1: Active Kernel Specification Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: specGridCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: specGridCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Text {
                        text: "Active Kernel Specification"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    GridLayout {
                        id: specGrid

                        columns: 2
                        columnSpacing: 16
                        rowSpacing: 12
                        Layout.fillWidth: true

                        // Card 1: Kernel Release
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 56
                            radius: 8
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Text {
                                    text: "󰣇"
                                    font.pixelSize: 22
                                    color: Theme.red
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true

                                    Text {
                                        text: "Kernel Release"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: root.kernelRelease
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                        }

                        // Card 2: Scaling Governor
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 56
                            radius: 8
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Text {
                                    text: "󰓅"
                                    font.pixelSize: 22
                                    color: Theme.red
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true

                                    Text {
                                        text: "CPU Scaling Governor"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: root.governor.charAt(0).toUpperCase() + root.governor.slice(1)
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                        }

                        // Card 3: Compile Details
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 56
                            radius: 8
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Text {
                                    text: "󰚗"
                                    font.pixelSize: 22
                                    color: Theme.red
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true

                                    Text {
                                        text: "Build & Compile Details"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: root.kernelVersion
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                        }

                        // Card 4: Boot Arguments
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 56
                            radius: 8
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Text {
                                    text: "󰘳"
                                    font.pixelSize: 22
                                    color: Theme.red
                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true

                                    Text {
                                        text: "Active Boot Parameters"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: root.bootArgs
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                        }

                    }

                }

            }

            // SECTION 2: Interactive Sysctl Adjusters
            Text {
                text: "Interactive Sysctl Tuners"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // ADJUSTER 1: vm.swappiness
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: swappinessCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: root.swappiness !== root.activeSwappiness ? Theme.red : (swappinessCardHover.hovered ? Theme.redMuted : Theme.border)
                border.width: 1

                HoverHandler {
                    id: swappinessCardHover
                }

                ColumnLayout {
                    id: swappinessCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰾆"
                                font.pixelSize: 18
                                color: Theme.red
                            }

                            Text {
                                text: "Virtual Memory Swappiness (vm.swappiness)"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Badges
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: activeSwappinessText.implicitWidth + 12
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    id: activeSwappinessText

                                    anchors.centerIn: parent
                                    text: "Active: " + root.activeSwappiness
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: modSwappinessText.implicitWidth + 12
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.swappiness !== root.activeSwappiness

                                Text {
                                    id: modSwappinessText

                                    anchors.centerIn: parent
                                    text: "Modified (Pending: " + root.swappiness + ")"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                    Text {
                        text: "Controls how aggressively the kernel swaps memory pages to disk. Lower values reduce swap usage and disk writes, keeping application responses crisp. Default is typically 60."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        Slider {
                            id: swappinessSlider

                            Layout.fillWidth: true
                            from: 0
                            to: 200
                            value: parseInt(root.swappiness) || 0
                            onMoved: (val) => {
                                root.swappiness = Math.round(val).toString();
                            }
                        }

                        Rectangle {
                            width: 60
                            height: 28
                            radius: 6
                            color: Theme.bgSecondary
                            border.color: swappinessInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: swappinessInput

                                anchors.fill: parent
                                anchors.margins: 4
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                font.bold: true
                                color: Theme.fg
                                text: root.swappiness
                                onTextChanged: {
                                    let val = parseInt(text);
                                    if (!isNaN(val) && val >= 0 && val <= 200)
                                        root.swappiness = val.toString();

                                }

                                validator: IntValidator {
                                    bottom: 0
                                    top: 200
                                }

                            }

                        }

                    }

                }

            }

            // ADJUSTER 2: vm.vfs_cache_pressure
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: vfsCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: root.vfsCachePressure !== root.activeVfsCachePressure ? Theme.red : (vfsCardHover.hovered ? Theme.redMuted : Theme.border)
                border.width: 1

                HoverHandler {
                    id: vfsCardHover
                }

                ColumnLayout {
                    id: vfsCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰮯"
                                font.pixelSize: 18
                                color: Theme.red
                            }

                            Text {
                                text: "Directory/Inode Cache Pressure (vm.vfs_cache_pressure)"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Badges
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: activeVfsText.implicitWidth + 12
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    id: activeVfsText

                                    anchors.centerIn: parent
                                    text: "Active: " + root.activeVfsCachePressure
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: modVfsText.implicitWidth + 12
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.vfsCachePressure !== root.activeVfsCachePressure

                                Text {
                                    id: modVfsText

                                    anchors.centerIn: parent
                                    text: "Modified (Pending: " + root.vfsCachePressure + ")"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                    Text {
                        text: "Controls the tendency of the kernel to reclaim memory used for directory and inode object caching. Values below 100 preserve system file-traversal caches. Default is 100."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        Slider {
                            id: vfsSlider

                            Layout.fillWidth: true
                            from: 0
                            to: 1000
                            value: parseInt(root.vfsCachePressure) || 0
                            onMoved: (val) => {
                                root.vfsCachePressure = Math.round(val).toString();
                            }
                        }

                        Rectangle {
                            width: 60
                            height: 28
                            radius: 6
                            color: Theme.bgSecondary
                            border.color: vfsInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: vfsInput

                                anchors.fill: parent
                                anchors.margins: 4
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                font.bold: true
                                color: Theme.fg
                                text: root.vfsCachePressure
                                onTextChanged: {
                                    let val = parseInt(text);
                                    if (!isNaN(val) && val >= 0 && val <= 1000)
                                        root.vfsCachePressure = val.toString();

                                }

                                validator: IntValidator {
                                    bottom: 0
                                    top: 1000
                                }

                            }

                        }

                    }

                }

            }

            // ADJUSTER 3: fs.file-max
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: fileMaxCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: root.fileMax !== root.activeFileMax ? Theme.red : (fileMaxCardHover.hovered ? Theme.redMuted : Theme.border)
                border.width: 1

                HoverHandler {
                    id: fileMaxCardHover
                }

                ColumnLayout {
                    id: fileMaxCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰱼"
                                font.pixelSize: 18
                                color: Theme.red
                            }

                            Text {
                                text: "Max System File Handles (fs.file-max)"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Badges
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: activeFileMaxText.implicitWidth + 12
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    id: activeFileMaxText

                                    anchors.centerIn: parent
                                    text: "Active: " + root.activeFileMax
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: modFileMaxText.implicitWidth + 12
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.fileMax !== root.activeFileMax

                                Text {
                                    id: modFileMaxText

                                    anchors.centerIn: parent
                                    text: "Modified"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                    Text {
                        text: "Defines the system-wide maximum limit of open file handles allocated by all processes. Increase this limit if application logs trigger 'Too many open files' or socket socket exhaustion errors."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        Slider {
                            id: fileMaxSlider

                            Layout.fillWidth: true
                            from: 10000
                            to: Math.max(5e+07, parseInt(root.activeFileMax) || 5e+07)
                            value: Math.min(to, parseInt(root.fileMax) || 10000)
                            onMoved: (val) => {
                                root.fileMax = Math.round(val).toString();
                            }
                        }

                        Rectangle {
                            width: 110
                            height: 28
                            radius: 6
                            color: Theme.bgSecondary
                            border.color: fileMaxInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: fileMaxInput

                                anchors.fill: parent
                                anchors.margins: 4
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                font.bold: true
                                color: Theme.fg
                                text: root.fileMax
                                onEditingFinished: {
                                    let val = parseInt(text);
                                    if (!isNaN(val) && val >= 10000)
                                        root.fileMax = val.toString();
                                    else
                                        text = root.fileMax;

                                }

                                validator: IntValidator {
                                    bottom: 10000
                                    top: 2.14748e+09
                                }

                            }

                        }

                    }

                }

            }

            // ADJUSTER 4: net.core.somaxconn
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: somaxconnCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: root.somaxconn !== root.activeSomaxconn ? Theme.red : (somaxconnCardHover.hovered ? Theme.redMuted : Theme.border)
                border.width: 1

                HoverHandler {
                    id: somaxconnCardHover
                }

                ColumnLayout {
                    id: somaxconnCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰖩"
                                font.pixelSize: 18
                                color: Theme.red
                            }

                            Text {
                                text: "Max Socket Backlog Queue (net.core.somaxconn)"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Badges
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: activeSomaxconnText.implicitWidth + 12
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    id: activeSomaxconnText

                                    anchors.centerIn: parent
                                    text: "Active: " + root.activeSomaxconn
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: modSomaxconnText.implicitWidth + 12
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.somaxconn !== root.activeSomaxconn

                                Text {
                                    id: modSomaxconnText

                                    anchors.centerIn: parent
                                    text: "Modified (Pending: " + root.somaxconn + ")"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                    Text {
                        text: "Defines the absolute maximum connection backlog limit of system-wide listening TCP sockets. Essential for high-load networking tasks or web servers to avoid dropping pending connection handshakes."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        Slider {
                            id: somaxconnSlider

                            Layout.fillWidth: true
                            from: 128
                            to: 65535
                            value: parseInt(root.somaxconn) || 128
                            onMoved: (val) => {
                                root.somaxconn = Math.round(val).toString();
                            }
                        }

                        Rectangle {
                            width: 70
                            height: 28
                            radius: 6
                            color: Theme.bgSecondary
                            border.color: somaxconnInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: somaxconnInput

                                anchors.fill: parent
                                anchors.margins: 4
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                font.bold: true
                                color: Theme.fg
                                text: root.somaxconn
                                onTextChanged: {
                                    let val = parseInt(text);
                                    if (!isNaN(val) && val >= 128 && val <= 65535)
                                        root.somaxconn = val.toString();

                                }

                                validator: IntValidator {
                                    bottom: 128
                                    top: 65535
                                }

                            }

                        }

                    }

                }

            }

            // ADJUSTER 5: kernel.sysrq
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: sysrqCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: root.sysrq !== root.activeSysrq ? Theme.red : (sysrqCardHover.hovered ? Theme.redMuted : Theme.border)
                border.width: 1

                HoverHandler {
                    id: sysrqCardHover
                }

                ColumnLayout {
                    id: sysrqCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰘥"
                                font.pixelSize: 18
                                color: Theme.red
                            }

                            Text {
                                text: "Magic SysRq Emergency Keys (kernel.sysrq)"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Badges
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: activeSysrqText.implicitWidth + 12
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    id: activeSysrqText

                                    anchors.centerIn: parent
                                    text: "Active: " + root.activeSysrq
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                height: 18
                                radius: 4
                                implicitWidth: modSysrqText.implicitWidth + 12
                                color: Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                visible: root.sysrq !== root.activeSysrq

                                Text {
                                    id: modSysrqText

                                    anchors.centerIn: parent
                                    text: "Modified (Pending: " + root.sysrq + ")"
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                    Text {
                        text: "Controls what operations can be invoked using the Magic SysRq key combinations. 1 enables all operations, 0 disables all. Specific integer bitmasks limit functions (e.g. 16 syncs disks, 176 allows sync, remount, reboot)."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 20

                        // Switch / Toggle Switch
                        RowLayout {
                            spacing: 10

                            Text {
                                text: root.sysrq === "1" ? "Enabled (All)" : (root.sysrq !== "0" ? "Enabled (Bitmask)" : "Disabled")
                                font.pixelSize: 10
                                font.bold: true
                                color: root.sysrq !== "0" ? Theme.red : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                width: 40
                                height: 20
                                radius: 10
                                color: root.sysrq !== "0" ? Theme.redBg : Theme.bgSecondary
                                border.color: root.sysrq !== "0" ? Theme.red : Theme.border
                                border.width: 1

                                Rectangle {
                                    x: root.sysrq !== "0" ? 22 : 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 16
                                    height: 16
                                    radius: 8
                                    color: root.sysrq !== "0" ? Theme.red : Theme.fgDark

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: 150
                                        }

                                    }

                                }

                                TapHandler {
                                    onTapped: {
                                        if (root.sysrq !== "0")
                                            root.sysrq = "0";
                                        else
                                            root.sysrq = "1";
                                    }
                                }

                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Direct Bitmask Input
                        RowLayout {
                            spacing: 8

                            Text {
                                text: "Exact Bitmask:"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                width: 60
                                height: 28
                                radius: 6
                                color: Theme.bgSecondary
                                border.color: sysrqInput.activeFocus ? Theme.red : Theme.border
                                border.width: 1

                                TextInput {
                                    id: sysrqInput

                                    anchors.fill: parent
                                    anchors.margins: 4
                                    horizontalAlignment: TextInput.AlignHCenter
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.pixelSize: 11
                                    font.family: Theme.fontFamily
                                    font.bold: true
                                    color: Theme.fg
                                    text: root.sysrq
                                    onTextChanged: {
                                        let val = parseInt(text);
                                        if (!isNaN(val) && val >= 0 && val <= 256)
                                            root.sysrq = val.toString();

                                    }

                                    validator: IntValidator {
                                        bottom: 0
                                        top: 256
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

    // --- Smooth Unified Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
