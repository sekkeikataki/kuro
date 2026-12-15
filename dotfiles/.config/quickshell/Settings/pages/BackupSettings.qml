import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // --- Background Processes ---

    id: root

    // --- Disk Space Properties ---
    property double diskTotal: 0
    property double diskUsed: 0
    property double diskFree: 0
    property double diskBackup: 0
    property double diskOther: 0
    // --- Engine Probe Properties ---
    property bool hasTimeshift: false
    property bool hasRestic: false
    property bool hasBorg: false
    property bool hasRsync: false
    // --- Timeshift Schedule Properties ---
    property bool scheduleMonthly: false
    property bool scheduleWeekly: false
    property bool scheduleDaily: false
    property bool scheduleHourly: false
    property bool scheduleBoot: false
    property int countMonthly: 2
    property int countWeekly: 3
    property int countDaily: 5
    property int countHourly: 6
    property int countBoot: 5
    property string schedulerActionStatus: ""

    // --- Formatter Helper ---
    function formatBytes(bytes) {
        if (bytes === undefined || isNaN(bytes))
            return "...";

        if (bytes === 0)
            return "0 B";

        let k = 1024;
        let sizes = ["B", "KB", "MB", "GB", "TB"];
        let i = Math.floor(Math.log(bytes) / Math.log(k));
        return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + " " + sizes[i];
    }

    // --- Refresh Trigger ---
    function refreshData() {
        engineProbe.running = false;
        engineProbe.running = true;
        querySizes.running = false;
        querySizes.running = true;
        timeshiftListProcess.running = false;
        timeshiftListProcess.running = true;
        querySchedule.running = false;
        querySchedule.running = true;
    }

    function saveSchedule() {
        let overrides = {
            "schedule_monthly": root.scheduleMonthly ? "true" : "false",
            "schedule_weekly": root.scheduleWeekly ? "true" : "false",
            "schedule_daily": root.scheduleDaily ? "true" : "false",
            "schedule_hourly": root.scheduleHourly ? "true" : "false",
            "schedule_boot": root.scheduleBoot ? "true" : "false",
            "count_monthly": root.countMonthly.toString(),
            "count_weekly": root.countWeekly.toString(),
            "count_daily": root.countDaily.toString(),
            "count_hourly": root.countHourly.toString(),
            "count_boot": root.countBoot.toString()
        };
        saveScheduleProcess.overridesJson = JSON.stringify(overrides);
        saveScheduleProcess.running = false;
        saveScheduleProcess.running = true;
        root.schedulerActionStatus = "Saving automatic backup schedule...";
        statusTimer.start();
    }

    Component.onCompleted: {
        refreshData();
    }

    // 1. Engine Probe
    Process {
        id: engineProbe

        command: ["sh", "-c", "echo 'timeshift:'; command -v timeshift || echo 'no'; echo 'restic:'; command -v restic || echo 'no'; echo 'borg:'; command -v borg || echo 'no'; echo 'rsync:'; command -v rsync || echo 'no'"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.split("\n");
                    let timeshiftFound = false;
                    let resticFound = false;
                    let borgFound = false;
                    let rsyncFound = false;
                    for (let i = 0; i < lines.length; i++) {
                        let line = lines[i].trim();
                        if (line === "timeshift:")
                            timeshiftFound = lines[i + 1] && !lines[i + 1].includes("no");
                        else if (line === "restic:")
                            resticFound = lines[i + 1] && !lines[i + 1].includes("no");
                        else if (line === "borg:")
                            borgFound = lines[i + 1] && !lines[i + 1].includes("no");
                        else if (line === "rsync:")
                            rsyncFound = lines[i + 1] && !lines[i + 1].includes("no");
                    }
                    root.hasTimeshift = timeshiftFound;
                    root.hasRestic = resticFound;
                    root.hasBorg = borgFound;
                    root.hasRsync = rsyncFound;
                } catch (e) {
                    console.log("Error probing engines: " + e);
                }
            }
        }

    }

    // 2. Disk Space Allocator Query
    Process {
        id: querySizes

        command: ["sh", "-c", "df -B1 / | tail -n 1 && echo '---' && (sudo -n du -sb /timeshift 2>/dev/null || echo '0 /timeshift')"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parts = text.split("---");
                    if (parts.length >= 2) {
                        let dfLine = parts[0].trim();
                        let duLine = parts[1].trim();
                        let dfParts = dfLine.split(/\s+/);
                        if (dfParts.length >= 5) {
                            let total = parseInt(dfParts[1]);
                            let used = parseInt(dfParts[2]);
                            let free = parseInt(dfParts[3]);
                            let duParts = duLine.split(/\s+/);
                            let backupSize = parseInt(duParts[0]) || 0;
                            let otherSize = used - backupSize;
                            if (otherSize < 0)
                                otherSize = 0;

                            root.diskTotal = total;
                            root.diskUsed = used;
                            root.diskFree = free;
                            root.diskBackup = backupSize;
                            root.diskOther = otherSize;
                        }
                    }
                } catch (e) {
                    console.log("Error parsing disk size: " + e);
                }
            }
        }

    }

    // 3. Timeshift List Process
    ListModel {
        id: snapshotModel
    }

    Process {
        id: timeshiftListProcess

        command: ["sudo", "-n", "timeshift", "--list"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                snapshotModel.clear();
                let lines = text.split("\n");
                let parsingTable = false;
                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim();
                    if (line.startsWith("------------------------------------------------------------------------------")) {
                        parsingTable = true;
                        continue;
                    }
                    if (parsingTable && line.length > 0) {
                        if (line.includes("No snapshots found") || line.includes("Status :"))
                            continue;

                        let parts = line.split(/\s{2,}/);
                        if (parts.length >= 5) {
                            let numPart = parts[0].trim();
                            let name = parts[1].trim();
                            let type = parts[2].trim();
                            let tag = parts[3].trim();
                            let created = parts[4].trim();
                            let path = "/timeshift/snapshots/" + name;
                            snapshotModel.append({
                                "num": numPart.replace(">", "").trim(),
                                "isCurrent": numPart.includes(">"),
                                "name": name,
                                "type": type,
                                "tag": tag,
                                "created": created,
                                "path": path
                            });
                        }
                    }
                }
            }
        }

    }

    // 4. Create Restore Point Process
    Process {
        id: createSnapshotProcess

        command: ["pkexec", "timeshift", "--create", "--comments", "Settings Snapshot"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshData();
            }
        }

    }

    // 5. Delete Snapshot Process
    Process {
        id: deleteSnapshotProcess

        property string snapshotName: ""

        command: ["pkexec", "timeshift", "--delete", "--snapshot", snapshotName]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshData();
            }
        }

    }

    // 6. Restore Snapshot Process
    Process {
        id: restoreSnapshotProcess

        property string snapshotName: ""

        command: ["pkexec", "timeshift", "--restore", "--snapshot", snapshotName]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshData();
            }
        }

    }

    // 7. Query Timeshift Schedule Config
    Process {
        id: querySchedule

        command: ["cat", "/etc/timeshift/timeshift.json"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let textClean = text.trim();
                    if (textClean !== "") {
                        let data = JSON.parse(textClean);
                        root.scheduleMonthly = data.schedule_monthly === "true";
                        root.scheduleWeekly = data.schedule_weekly === "true";
                        root.scheduleDaily = data.schedule_daily === "true";
                        root.scheduleHourly = data.schedule_hourly === "true";
                        root.scheduleBoot = data.schedule_boot === "true";
                        root.countMonthly = parseInt(data.count_monthly) || 2;
                        root.countWeekly = parseInt(data.count_weekly) || 3;
                        root.countDaily = parseInt(data.count_daily) || 5;
                        root.countHourly = parseInt(data.count_hourly) || 6;
                        root.countBoot = parseInt(data.count_boot) || 5;
                    }
                } catch (e) {
                    console.log("Error reading schedule: " + e);
                }
            }
        }

    }

    // 8. Save Timeshift Schedule Config
    Process {
        id: saveScheduleProcess

        property string overridesJson: ""

        command: ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_timeshift.py", overridesJson]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshData();
                root.schedulerActionStatus = "SUCCESS: Backup schedule settings saved successfully.";
            }
        }

    }

    Timer {
        id: statusTimer

        interval: 5000
        onTriggered: root.schedulerActionStatus = ""
    }

    // --- Main Layout ---
    Flickable {
        id: backupFlickable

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

                    Text {
                        text: "Backup & System Restore"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Monitor system health, check backup engines, and manage restore snapshots."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                Item {
                    Layout.fillWidth: true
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
                        onTapped: root.refreshData()
                    }

                }

            }

            // Visual Disk Space Allocation
            Rectangle {
                Layout.fillWidth: true
                height: 140
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "Disk Space Allocation"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Total: " + root.formatBytes(root.diskTotal)
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                    // Stacked Progress Bar
                    Rectangle {
                        Layout.fillWidth: true
                        height: 12
                        radius: 6
                        color: Theme.bgSecondary
                        clip: true

                        // Backup segment
                        Rectangle {
                            id: backupBar

                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: root.diskTotal > 0 ? (parent.width * root.diskBackup) / root.diskTotal : 0
                            color: Theme.red
                            radius: width > 0 ? 6 : 0

                            Behavior on width {
                                NumberAnimation {
                                    duration: 500
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                        // Other data segment
                        Rectangle {
                            id: otherBar

                            anchors.left: backupBar.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: root.diskTotal > 0 ? (parent.width * root.diskOther) / root.diskTotal : 0
                            color: Theme.fgMuted
                            radius: width > 0 ? 6 : 0

                            Behavior on width {
                                NumberAnimation {
                                    duration: 500
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                    }

                    // Legend
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        // Backups legend
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.red
                            }

                            Text {
                                text: "System Backups: " + root.formatBytes(root.diskBackup)
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        // Other legend
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.fgMuted
                            }

                            Text {
                                text: "Other Data: " + root.formatBytes(root.diskOther)
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Free legend
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1
                            }

                            Text {
                                text: "Free Space: " + root.formatBytes(root.diskFree)
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // Probed Engines Panel
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Probed Backup Engines"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Timeshift Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 80
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: root.hasTimeshift ? Theme.red : Theme.border
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Timeshift"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: root.hasTimeshift ? "󰄬" : "󰅖"
                                    font.pixelSize: 14
                                    color: root.hasTimeshift ? Theme.green : Theme.red
                                }

                            }

                            Text {
                                text: "System Snapshots"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hasTimeshift ? "Active & Probed" : "Not Installed"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.hasTimeshift ? Theme.green : Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // Restic Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 80
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: root.hasRestic ? Theme.red : Theme.border
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Restic"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: root.hasRestic ? "󰄬" : "󰅖"
                                    font.pixelSize: 14
                                    color: root.hasRestic ? Theme.green : Theme.fgDark
                                }

                            }

                            Text {
                                text: "Deduplicated Backup"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hasRestic ? "Active & Probed" : "Not Installed"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.hasRestic ? Theme.green : Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // Borg Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 80
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: root.hasBorg ? Theme.red : Theme.border
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Borg"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: root.hasBorg ? "󰄬" : "󰅖"
                                    font.pixelSize: 14
                                    color: root.hasBorg ? Theme.green : Theme.fgDark
                                }

                            }

                            Text {
                                text: "Deduplicating Archiver"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hasBorg ? "Active & Probed" : "Not Installed"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.hasBorg ? Theme.green : Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // Rsync Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 80
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: root.hasRsync ? Theme.red : Theme.border
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "Rsync"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: root.hasRsync ? "󰄬" : "󰅖"
                                    font.pixelSize: 14
                                    color: root.hasRsync ? Theme.green : Theme.red
                                }

                            }

                            Text {
                                text: "File Sync Service"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.hasRsync ? "Active & Probed" : "Not Installed"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.hasRsync ? Theme.green : Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // Automatic Snapshot Scheduler (Timeshift) Card
            Text {
                text: "Automatic Snapshot Scheduler"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: schedulerCol.implicitHeight + 36
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: schedulerCol

                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 16

                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Automated Snapshots Scheduling"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.schedulerActionStatus !== "" ? root.schedulerActionStatus : "Select when to perform system snapshots and how many historical points to keep."
                                font.pixelSize: 9
                                color: root.schedulerActionStatus.includes("SUCCESS") ? Theme.green : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // 5 schedule rows
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        // Boot
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 4
                                color: root.scheduleBoot ? Theme.redBg : (bootCheckHover.hovered ? Theme.bgSecondary : "transparent")
                                border.color: root.scheduleBoot ? Theme.red : (bootCheckHover.hovered ? Theme.redMuted : Theme.border)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.red
                                    visible: root.scheduleBoot
                                }

                                HoverHandler {
                                    id: bootCheckHover
                                }

                                TapHandler {
                                    onTapped: root.scheduleBoot = !root.scheduleBoot
                                }

                            }

                            Text {
                                text: "On Boot Snapshots"
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Keep"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: bootMinusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: bootMinusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "-"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: bootMinusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: bootMinusHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.countBoot > 1)
                                                root.countBoot--;

                                        }
                                    }

                                }

                                Text {
                                    text: root.countBoot.toString()
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.preferredWidth: 20
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: bootPlusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: bootPlusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: bootPlusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: bootPlusHover
                                    }

                                    TapHandler {
                                        onTapped: root.countBoot++
                                    }

                                }

                                Text {
                                    text: "snapshots"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Hourly
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 4
                                color: root.scheduleHourly ? Theme.redBg : (hourlyCheckHover.hovered ? Theme.bgSecondary : "transparent")
                                border.color: root.scheduleHourly ? Theme.red : (hourlyCheckHover.hovered ? Theme.redMuted : Theme.border)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.red
                                    visible: root.scheduleHourly
                                }

                                HoverHandler {
                                    id: hourlyCheckHover
                                }

                                TapHandler {
                                    onTapped: root.scheduleHourly = !root.scheduleHourly
                                }

                            }

                            Text {
                                text: "Hourly Snapshots"
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Keep"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: hourlyMinusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: hourlyMinusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "-"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: hourlyMinusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: hourlyMinusHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.countHourly > 1)
                                                root.countHourly--;

                                        }
                                    }

                                }

                                Text {
                                    text: root.countHourly.toString()
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.preferredWidth: 20
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: hourlyPlusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: hourlyPlusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: hourlyPlusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: hourlyPlusHover
                                    }

                                    TapHandler {
                                        onTapped: root.countHourly++
                                    }

                                }

                                Text {
                                    text: "snapshots"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Daily
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 4
                                color: root.scheduleDaily ? Theme.redBg : (dailyCheckHover.hovered ? Theme.bgSecondary : "transparent")
                                border.color: root.scheduleDaily ? Theme.red : (dailyCheckHover.hovered ? Theme.redMuted : Theme.border)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.red
                                    visible: root.scheduleDaily
                                }

                                HoverHandler {
                                    id: dailyCheckHover
                                }

                                TapHandler {
                                    onTapped: root.scheduleDaily = !root.scheduleDaily
                                }

                            }

                            Text {
                                text: "Daily Snapshots"
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Keep"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: dailyMinusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: dailyMinusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "-"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: dailyMinusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: dailyMinusHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.countDaily > 1)
                                                root.countDaily--;

                                        }
                                    }

                                }

                                Text {
                                    text: root.countDaily.toString()
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.preferredWidth: 20
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: dailyPlusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: dailyPlusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: dailyPlusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: dailyPlusHover
                                    }

                                    TapHandler {
                                        onTapped: root.countDaily++
                                    }

                                }

                                Text {
                                    text: "snapshots"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Weekly
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 4
                                color: root.scheduleWeekly ? Theme.redBg : (weeklyCheckHover.hovered ? Theme.bgSecondary : "transparent")
                                border.color: root.scheduleWeekly ? Theme.red : (weeklyCheckHover.hovered ? Theme.redMuted : Theme.border)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.red
                                    visible: root.scheduleWeekly
                                }

                                HoverHandler {
                                    id: weeklyCheckHover
                                }

                                TapHandler {
                                    onTapped: root.scheduleWeekly = !root.scheduleWeekly
                                }

                            }

                            Text {
                                text: "Weekly Snapshots"
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Keep"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: weeklyMinusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: weeklyMinusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "-"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: weeklyMinusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: weeklyMinusHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.countWeekly > 1)
                                                root.countWeekly--;

                                        }
                                    }

                                }

                                Text {
                                    text: root.countWeekly.toString()
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.preferredWidth: 20
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: weeklyPlusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: weeklyPlusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: weeklyPlusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: weeklyPlusHover
                                    }

                                    TapHandler {
                                        onTapped: root.countWeekly++
                                    }

                                }

                                Text {
                                    text: "snapshots"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Monthly
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 18
                                height: 18
                                radius: 4
                                color: root.scheduleMonthly ? Theme.redBg : (monthlyCheckHover.hovered ? Theme.bgSecondary : "transparent")
                                border.color: root.scheduleMonthly ? Theme.red : (monthlyCheckHover.hovered ? Theme.redMuted : Theme.border)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.red
                                    visible: root.scheduleMonthly
                                }

                                HoverHandler {
                                    id: monthlyCheckHover
                                }

                                TapHandler {
                                    onTapped: root.scheduleMonthly = !root.scheduleMonthly
                                }

                            }

                            Text {
                                text: "Monthly Snapshots"
                                font.pixelSize: 11
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                            }

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Keep"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: monthlyMinusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: monthlyMinusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "-"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: monthlyMinusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: monthlyMinusHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.countMonthly > 1)
                                                root.countMonthly--;

                                        }
                                    }

                                }

                                Text {
                                    text: root.countMonthly.toString()
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.preferredWidth: 20
                                }

                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 4
                                    color: monthlyPlusHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                    border.color: monthlyPlusHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "+"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: monthlyPlusHover.hovered ? Theme.fg : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: monthlyPlusHover
                                    }

                                    TapHandler {
                                        onTapped: root.countMonthly++
                                    }

                                }

                                Text {
                                    text: "snapshots"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                    // Save Schedule button
                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: saveHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Save Automatic Backup Schedule"
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: saveHover
                        }

                        TapHandler {
                            onTapped: root.saveSchedule()
                        }

                    }

                }

            }

            // Restore Points Section Header
            RowLayout {
                Layout.fillWidth: true
                anchors.topMargin: 8

                ColumnLayout {
                    spacing: 2

                    Text {
                        text: "System Restore Points"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Available snapshots created by Timeshift on this system."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                Item {
                    Layout.fillWidth: true
                }

                // Create Restore Point Button
                Rectangle {
                    width: 180
                    height: 34
                    radius: 6
                    color: createHover.hovered ? Theme.red : Theme.redBg
                    border.color: Theme.red
                    border.width: 1
                    enabled: root.hasTimeshift
                    opacity: root.hasTimeshift ? 1 : 0.4

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: "󰐖"
                            font.pixelSize: 14
                            color: createHover.hovered ? Theme.fg : Theme.red
                        }

                        Text {
                            text: "Create Restore Point"
                            font.pixelSize: 11
                            font.bold: true
                            color: createHover.hovered ? Theme.fg : Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: createHover
                    }

                    TapHandler {
                        onTapped: {
                            createSnapshotProcess.running = false;
                            createSnapshotProcess.running = true;
                        }
                    }

                }

            }

            // Snapshots Empty State
            Rectangle {
                Layout.fillWidth: true
                height: 180
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: snapshotModel.count === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 12

                    Text {
                        text: "󰅾"
                        font.pixelSize: 36
                        color: Theme.red
                        horizontalAlignment: Text.AlignHCenter
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: "No Restore Points Found"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        horizontalAlignment: Text.AlignHCenter
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: "Your system has no restore points configured. Create a snapshot now\nto protect your current setup from unexpected issues."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        horizontalAlignment: Text.AlignHCenter
                        Layout.alignment: Qt.AlignHCenter
                        wrapMode: Text.Wrap
                    }

                }

            }

            // Snapshots Roster list (Repeater format for smooth unified scroll)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                visible: snapshotModel.count > 0

                Repeater {
                    model: snapshotModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 72
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: model.isCurrent ? Theme.red : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 16

                            // Tag badge icon
                            Rectangle {
                                width: 32
                                height: 32
                                radius: 16
                                color: model.isCurrent ? Theme.redBg : Theme.bgSecondary
                                border.color: model.isCurrent ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: model.tag || "O"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: model.isCurrent ? Theme.red : Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                            // Details Column
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.name
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    // Current Indicator
                                    Rectangle {
                                        width: 56
                                        height: 18
                                        radius: 4
                                        color: Theme.redBg
                                        border.color: Theme.red
                                        border.width: 1
                                        visible: model.isCurrent

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Current"
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                RowLayout {
                                    spacing: 12

                                    Text {
                                        text: "Created: " + model.created
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "•"
                                        font.pixelSize: 10
                                        color: Theme.fgDark
                                    }

                                    Text {
                                        text: "Type: " + model.type
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "•"
                                        font.pixelSize: 10
                                        color: Theme.fgDark
                                    }

                                    Text {
                                        text: "Path: " + model.path
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideMiddle
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                            // Action buttons
                            RowLayout {
                                spacing: 8

                                // Restore button
                                Rectangle {
                                    width: 72
                                    height: 28
                                    radius: 6
                                    color: restoreHover.hovered ? Theme.red : Theme.bgSecondary
                                    border.color: restoreHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Restore"
                                        font.pixelSize: 11
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: restoreHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            restoreSnapshotProcess.snapshotName = model.name;
                                            restoreSnapshotProcess.running = false;
                                            restoreSnapshotProcess.running = true;
                                        }
                                    }

                                }

                                // Delete button
                                Rectangle {
                                    width: 28
                                    height: 28
                                    radius: 6
                                    color: deleteHover.hovered ? Theme.redBg : "transparent"
                                    border.color: deleteHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.pixelSize: 12
                                        color: Theme.red
                                    }

                                    HoverHandler {
                                        id: deleteHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            deleteSnapshotProcess.snapshotName = model.name;
                                            deleteSnapshotProcess.running = false;
                                            deleteSnapshotProcess.running = true;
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

    // --- Glassmorphic Progress Dialog Overlay for Builder ---
    Rectangle {
        id: overlay

        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: createSnapshotProcess.running
        z: 100

        Rectangle {
            anchors.centerIn: parent
            width: 320
            height: 180
            radius: 16
            color: Qt.rgba(Theme.bgTertiary.r, Theme.bgTertiary.g, Theme.bgTertiary.b, 0.85)
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 16

                Item {
                    Layout.fillHeight: true
                }

                // Spinner
                Text {
                    text: "󰚔"
                    font.pixelSize: 36
                    color: Theme.red
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 1200
                        loops: Animation.Infinite
                        running: overlay.visible
                    }

                }

                Text {
                    text: "Creating Restore Point..."
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: "Timeshift is snapshotting the system subvolumes in the background. Please enter root password if prompted."
                    font.pixelSize: 10
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                Item {
                    Layout.fillHeight: true
                }

            }

        }

        // Tap blocker
        TapHandler {
            // Block clicks to components below

        }

    }

    // --- Unified Smooth Scrollbar ---
    Scrollbar {
        target: backupFlickable
        topMargin: 80
    }

}
