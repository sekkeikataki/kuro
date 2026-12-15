import "../../Modules"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // Default grey

    id: root

    // Hold our drive roster
    property var driveRoster: []
    // Selection state
    property string selectedParentDriveName: ""
    property string selectedPartName: ""
    property string selectedPartSize: ""
    property string selectedPartFs: ""
    property string selectedPartUUID: ""
    property string selectedPartMount: ""
    property bool selectedPartIsMounted: false
    property string selectedDriveTemp: ""
    property string selectedDriveHours: ""
    property string selectedDriveHealth: ""
    property string selectedDriveWarn: ""
    property bool scanning: false
    property bool actionRunning: false
    property string actionStatusText: ""

    // Size conversion logic
    function parseSizeToBytes(sizeStr) {
        if (!sizeStr)
            return 0;

        sizeStr = sizeStr.trim().toUpperCase();
        let num = parseFloat(sizeStr);
        if (isNaN(num))
            return 0;

        let unit = sizeStr.replace(/[0-9.]/g, "").trim();
        if (unit.indexOf("T") !== -1)
            return num * 1024 * 1024 * 1024 * 1024;
        else if (unit.indexOf("G") !== -1)
            return num * 1024 * 1024 * 1024;
        else if (unit.indexOf("M") !== -1)
            return num * 1024 * 1024;
        else if (unit.indexOf("K") !== -1)
            return num * 1024;
        return num;
    }

    function getFsColor(fstype) {
        if (!fstype)
            return "#495057";

        // Unformatted/raw (grey)
        let fs = fstype.toLowerCase();
        if (fs === "btrfs")
            return Theme.red;

        // Crimson/Red
        if (fs === "ext4" || fs === "ext3" || fs === "ext2")
            return "#2575fc";

        // Cobalt/Blue
        if (fs === "vfat" || fs === "fat32" || fs === "fat" || fs === "ntfs")
            return "#f59e0b";

        // Yellow/Amber
        if (fs === "swap")
            return "#868e96";

        // Grey for system swaps
        return "#6b7280";
    }

    function isCriticalMount(mount) {
        if (!mount)
            return false;

        let m = mount.trim();
        return m === "/" || m.startsWith("/boot") || m.startsWith("/home") || m.startsWith("/efi") || m === "[SWAP]";
    }

    function selectPartition(drive, part) {
        root.selectedParentDriveName = drive.name;
        root.selectedPartName = part.name;
        root.selectedPartSize = part.size;
        root.selectedPartFs = part.fstype || "unformatted";
        root.selectedPartUUID = part.uuid || "N/A";
        let mount = "";
        if (part.mountpoints && part.mountpoints.length > 0)
            mount = part.mountpoints[0];

        root.selectedPartMount = mount;
        root.selectedPartIsMounted = mount !== "";
        if (drive.smart) {
            root.selectedDriveTemp = drive.smart.temp || "N/A";
            root.selectedDriveHours = drive.smart.hours || "N/A";
            root.selectedDriveHealth = drive.smart.health || "Healthy";
            root.selectedDriveWarn = drive.smart.warn || "None";
        } else {
            root.selectedDriveTemp = "N/A";
            root.selectedDriveHours = "N/A";
            root.selectedDriveHealth = "Healthy";
            root.selectedDriveWarn = "None";
        }
    }

    function runPartitionAction(actionName, cmd) {
        root.actionStatusText = actionName + "...";
        root.actionRunning = true;
        partitionAction.command = cmd;
        partitionAction.running = false;
        partitionAction.running = true;
    }

    Component.onCompleted: {
        root.scanning = true;
    }

    // Process to scan block devices and SMART data
    Process {
        id: diskScanner

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/disk_scanner.py"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                root.scanning = false;
                try {
                    let data = JSON.parse(text);
                    let roster = [];
                    if (data.blockdevices) {
                        data.blockdevices.forEach((dev) => {
                            let totalBytes = 0;
                            let partitions = [];
                            if (dev.children && dev.children.length > 0) {
                                dev.children.forEach((part) => {
                                    let bytes = root.parseSizeToBytes(part.size);
                                    totalBytes += bytes;
                                    partitions.push({
                                        "name": part.name,
                                        "size": part.size,
                                        "bytes": bytes,
                                        "fstype": part.fstype,
                                        "mountpoints": part.mountpoints || [],
                                        "uuid": part.uuid || ""
                                    });
                                });
                            } else {
                                let bytes = root.parseSizeToBytes(dev.size);
                                totalBytes = bytes;
                                partitions.push({
                                    "name": dev.name,
                                    "size": dev.size,
                                    "bytes": bytes,
                                    "fstype": dev.fstype,
                                    "mountpoints": dev.mountpoints || [],
                                    "uuid": dev.uuid || ""
                                });
                            }
                            roster.push({
                                "name": dev.name,
                                "size": dev.size,
                                "smart": dev.smart,
                                "totalBytes": totalBytes,
                                "partitions": partitions
                            });
                        });
                    }
                    root.driveRoster = roster;
                    // Auto-select partition if selection became invalid or empty
                    if (roster.length > 0) {
                        let firstDrive = roster[0];
                        if (firstDrive.partitions && firstDrive.partitions.length > 0) {
                            let found = false;
                            for (let i = 0; i < roster.length; i++) {
                                let d = roster[i];
                                for (let j = 0; j < d.partitions.length; j++) {
                                    if (d.partitions[j].name === root.selectedPartName) {
                                        root.selectPartition(d, d.partitions[j]);
                                        found = true;
                                        break;
                                    }
                                }
                                if (found)
                                    break;

                            }
                            if (!found)
                                root.selectPartition(firstDrive, firstDrive.partitions[0]);

                        }
                    }
                } catch (e) {
                    console.log("Error loading drive roster JSON: " + e);
                }
            }
        }

    }

    // Process to run mount/unmount actions
    Process {
        id: partitionAction

        stdout: StdioCollector {
            onStreamFinished: {
                root.actionRunning = false;
                root.actionStatusText = "";
                // Refresh
                root.scanning = true;
                diskScanner.running = false;
                diskScanner.running = true;
            }
        }

    }

    Flickable {
        id: partitionsFlickable

        anchors.fill: parent
        contentWidth: width
        contentHeight: contentCol.implicitHeight + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: contentCol

            width: parent.width
            spacing: 24

            // Header section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4

                    Text {
                        text: "Partitions & Mount Points"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Monitor and manage connected drive volumes, partition tables, and SMART diagnostics."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                Item {
                    Layout.fillWidth: true
                }

                // Scan / Refresh Button
                Rectangle {
                    width: 100
                    height: 28
                    radius: 6
                    color: root.scanning ? Theme.bgSecondary : Theme.redBg
                    border.color: root.scanning ? Theme.border : Theme.red
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: root.scanning ? "󰚔" : "󰚰"
                            font.pixelSize: 11
                            color: root.scanning ? Theme.fgDark : Theme.red
                        }

                        Text {
                            text: root.scanning ? "Scanning" : "Refresh"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.scanning ? Theme.fgDark : Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    TapHandler {
                        enabled: !root.scanning
                        onTapped: {
                            root.scanning = true;
                            diskScanner.running = false;
                            diskScanner.running = true;
                        }
                    }

                }

            }

            // Connected Drives Section
            Text {
                text: "CONNECTED DRIVES"
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1.2
                color: Theme.red
                font.family: Theme.fontFamily
            }

            // Loading state
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 8
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.scanning && root.driveRoster.length === 0

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "󰚔"
                        font.pixelSize: 18
                        color: Theme.red
                    }

                    Text {
                        text: "Scanning storage roster and SMART diagnostics..."
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

            }

            // Empty state
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 8
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: !root.scanning && root.driveRoster.length === 0

                Text {
                    anchors.centerIn: parent
                    text: "No storage drives detected."
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

            }

            // Drive list
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 16
                visible: root.driveRoster.length > 0

                Repeater {
                    model: root.driveRoster

                    delegate: Rectangle {
                        id: driveCard

                        readonly property var driveData: modelData

                        Layout.fillWidth: true
                        implicitHeight: driveCardCol.implicitHeight + 24
                        radius: 12
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        ColumnLayout {
                            id: driveCardCol

                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            // Drive Info Row
                            RowLayout {
                                Layout.fillWidth: true

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: "󰋊"
                                        font.pixelSize: 16
                                        color: Theme.red
                                    }

                                    Text {
                                        text: driveData.name
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "(" + driveData.size + ")"
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                // SMART Badges
                                RowLayout {
                                    spacing: 6
                                    visible: driveData.smart !== undefined

                                    // Temperature Badge
                                    Rectangle {
                                        height: 18
                                        implicitWidth: tempText.implicitWidth + 12
                                        radius: 4
                                        color: Theme.bgSecondary
                                        border.color: Theme.border
                                        border.width: 1
                                        visible: driveData.smart.temp !== "N/A"

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Text {
                                                text: "󰔏"
                                                font.pixelSize: 9
                                                color: Theme.fgMuted
                                            }

                                            Text {
                                                id: tempText

                                                text: driveData.smart.temp
                                                font.pixelSize: 9
                                                color: Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                    // Health Badge
                                    Rectangle {
                                        height: 18
                                        implicitWidth: healthText.implicitWidth + 16
                                        radius: 4
                                        color: driveData.smart.health.indexOf("Warning") !== -1 ? "#e03131" : Theme.bgSecondary
                                        border.color: driveData.smart.health.indexOf("Warning") !== -1 ? "#ff8787" : Theme.border
                                        border.width: 1

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 4

                                            Rectangle {
                                                width: 5
                                                height: 5
                                                radius: 2.5
                                                color: driveData.smart.health.indexOf("Warning") !== -1 ? "#ff0000" : (driveData.smart.health.indexOf("RAM") !== -1 ? "#2575fc" : (driveData.smart.health.indexOf("Healthy") !== -1 ? Theme.green : Theme.fgDark))
                                            }

                                            Text {
                                                id: healthText

                                                text: driveData.smart.health
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: driveData.smart.health.indexOf("Warning") !== -1 ? "#ffffff" : Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                }

                            }

                            // Proportional Partition Map
                            Rectangle {
                                Layout.fillWidth: true
                                height: 38
                                radius: 8
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1
                                clip: true

                                Row {
                                    anchors.fill: parent
                                    spacing: 1

                                    Repeater {
                                        model: driveData.partitions

                                        delegate: Rectangle {
                                            id: partBlock

                                            readonly property bool isSelected: root.selectedPartName === modelData.name

                                            width: {
                                                let availableWidth = parent.width - (driveData.partitions.length - 1);
                                                let w = availableWidth * (modelData.bytes / Math.max(1, driveData.totalBytes));
                                                return Math.max(8, w);
                                            }
                                            height: parent.height
                                            color: root.getFsColor(modelData.fstype)
                                            radius: 4
                                            border.color: isSelected ? Theme.fg : Qt.rgba(1, 1, 1, 0.08)
                                            border.width: isSelected ? 2 : 1
                                            scale: isSelected ? 1 : (partMouseArea.containsMouse ? 0.98 : 1)
                                            opacity: isSelected ? 1 : (partMouseArea.containsMouse ? 0.9 : 0.7)

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 1
                                                visible: partBlock.width > 50

                                                Text {
                                                    text: modelData.name.replace(driveData.name, "")
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: "#ffffff"
                                                    font.family: Theme.fontFamily
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    Layout.maximumWidth: partBlock.width - 8
                                                }

                                                Text {
                                                    text: modelData.size
                                                    font.pixelSize: 8
                                                    color: Qt.rgba(255, 255, 255, 0.75)
                                                    font.family: Theme.fontFamily
                                                    horizontalAlignment: Text.AlignHCenter
                                                    elide: Text.ElideRight
                                                    Layout.maximumWidth: partBlock.width - 8
                                                }

                                            }

                                            MouseArea {
                                                id: partMouseArea

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                onClicked: root.selectPartition(driveData, modelData)
                                            }

                                            Behavior on scale {
                                                NumberAnimation {
                                                    duration: 100
                                                }

                                            }

                                            Behavior on opacity {
                                                NumberAnimation {
                                                    duration: 100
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

            // Legend indicators
            RowLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                spacing: 16

                Text {
                    text: "Legend:"
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                RowLayout {
                    spacing: 4

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 2
                        color: "#2575fc"
                    }

                    Text {
                        text: "ext4 (Linux)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                RowLayout {
                    spacing: 4

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 2
                        color: Theme.red
                    }

                    Text {
                        text: "btrfs (Linux CoW)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                RowLayout {
                    spacing: 4

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 2
                        color: "#f59e0b"
                    }

                    Text {
                        text: "vfat/ntfs (EFI/Win)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                RowLayout {
                    spacing: 4

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 2
                        color: "#495057"
                    }

                    Text {
                        text: "unformatted/swap"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

            }

            // Metadata Inspector
            Text {
                text: "METADATA INSPECTOR"
                font.pixelSize: 10
                font.bold: true
                font.letterSpacing: 1.2
                color: Theme.red
                font.family: Theme.fontFamily
            }

            Rectangle {
                id: inspectorCard

                Layout.fillWidth: true
                implicitHeight: inspectorCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: inspectorCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Card Title Details
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰋊"
                            font.pixelSize: 20
                            color: Theme.red
                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: root.selectedPartName ? "/dev/" + root.selectedPartName : "No Partition Selected"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Parent Drive: " + root.selectedParentDriveName
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                visible: root.selectedParentDriveName !== ""
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Filesystem badge
                        Rectangle {
                            height: 20
                            implicitWidth: fsText.implicitWidth + 16
                            radius: 6
                            color: root.getFsColor(root.selectedPartFs)
                            border.color: Qt.rgba(255, 255, 255, 0.15)
                            border.width: 1
                            visible: root.selectedPartFs !== ""

                            Text {
                                id: fsText

                                anchors.centerIn: parent
                                text: root.selectedPartFs.toUpperCase()
                                font.pixelSize: 9
                                font.bold: true
                                color: "#ffffff"
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Metadata Grid
                    GridLayout {
                        columns: 2
                        columnSpacing: 24
                        rowSpacing: 12
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Mount Path"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            RowLayout {
                                spacing: 6

                                Text {
                                    text: root.selectedPartMount ? "󰏗" : "󰏘"
                                    font.pixelSize: 12
                                    color: root.selectedPartMount ? Theme.red : Theme.fgDark
                                }

                                Text {
                                    text: root.selectedPartMount ? root.selectedPartMount : "Not Mounted"
                                    font.pixelSize: 11
                                    font.bold: root.selectedPartMount !== ""
                                    color: root.selectedPartMount ? Theme.fg : Theme.fgDark
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "SMART Health Status"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            RowLayout {
                                spacing: 6

                                Rectangle {
                                    width: 6
                                    height: 6
                                    radius: 3
                                    color: root.selectedDriveHealth.indexOf("Warning") !== -1 ? "#e03131" : (root.selectedDriveHealth.indexOf("Healthy") !== -1 ? Theme.green : Theme.fgDark)
                                }

                                Text {
                                    text: root.selectedDriveHealth
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.selectedDriveHealth.indexOf("Warning") !== -1 ? "#ff3333" : Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Partition UUID"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.selectedPartUUID
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                                Layout.maximumWidth: 240
                            }

                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Drive Temperature"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.selectedDriveTemp
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Total Capacity"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.selectedPartSize
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Power-On Lifetime"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.selectedDriveHours !== "N/A" && root.selectedDriveHours !== "0" ? root.selectedDriveHours + " Hours" : "N/A"
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Mount / Unmount controllers
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // System Lock indicator
                        RowLayout {
                            Layout.fillWidth: true
                            visible: root.isCriticalMount(root.selectedPartMount)
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                height: 32
                                radius: 6
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: "󰌾"
                                        font.pixelSize: 12
                                        color: Theme.fgMuted
                                    }

                                    Text {
                                        text: "System Locked: Safety lock enabled for critical boot, OS root, or home partitions."
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                        // Mount / Unmount Buttons
                        Rectangle {
                            Layout.fillWidth: true
                            height: 36
                            radius: 6
                            color: root.actionRunning ? Theme.bgSecondary : (root.selectedPartIsMounted ? Theme.bgSecondary : Theme.redBg)
                            border.color: root.actionRunning ? Theme.border : Theme.red
                            border.width: 1
                            visible: !root.isCriticalMount(root.selectedPartMount) && root.selectedPartName !== ""

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: root.actionRunning ? "󰚔" : (root.selectedPartIsMounted ? "󰏘" : "󰏗")
                                    font.pixelSize: 12
                                    color: root.actionRunning ? Theme.fgDark : Theme.red
                                }

                                Text {
                                    text: root.actionRunning ? root.actionStatusText : (root.selectedPartIsMounted ? "Unmount Partition" : "Mount Partition")
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.actionRunning ? Theme.fgDark : Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                            TapHandler {
                                enabled: !root.actionRunning
                                onTapped: {
                                    if (root.selectedPartIsMounted)
                                        root.runPartitionAction("Unmounting", ["udisksctl", "unmount", "-b", "/dev/" + root.selectedPartName]);
                                    else
                                        root.runPartitionAction("Mounting", ["udisksctl", "mount", "-b", "/dev/" + root.selectedPartName]);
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

    Scrollbar {
        target: partitionsFlickable
        topMargin: 80
    }

}
