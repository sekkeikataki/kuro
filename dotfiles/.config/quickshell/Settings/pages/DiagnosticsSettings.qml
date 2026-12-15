import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string activeLogLevel: "3"
    // "3" = Errors, "4" = Warnings, "6" = Info
    property string logSearchQuery: ""
    property string reportStatus: ""
    property bool exportRunning: false
    // Boot Performance variables
    property string kernelTime: "..."
    property string initrdTime: "..."
    property string userspaceTime: "..."
    property string totalBootTime: "..."
    property real kernelPct: 0
    property real initrdPct: 0
    property real userspacePct: 0

    // --- Core Refresh Logic ---
    function refreshDiagnostics() {
        logModel.clear();
        logStreamer.running = false;
        logStreamer.command = ["journalctl", "-p", root.activeLogLevel, "-xb", "--output=json", "-n", "30", "--reverse"];
        logStreamer.running = true;
        bootAnalyzer.running = false;
        bootAnalyzer.running = true;
        blameAnalyzer.running = false;
        blameAnalyzer.running = true;
        crashAnalyzer.running = false;
        crashAnalyzer.running = true;
    }

    // Helper filter function for inline logs search
    function filterLogs(unit, message) {
        if (root.logSearchQuery.trim() === "")
            return true;

        let q = root.logSearchQuery.toLowerCase();
        return unit.toLowerCase().includes(q) || message.toLowerCase().includes(q);
    }

    Component.onCompleted: {
        refreshDiagnostics();
    }

    // List Models
    ListModel {
        id: logModel
    }

    ListModel {
        id: blameModel
    }

    ListModel {
        id: crashModel
    }

    // 1. Live Journal log parser
    Process {
        // Ignore malformed JSON or empty streams

        id: logStreamer

        running: false

        stdout: SplitParser {
            onRead: (data) => {
                try {
                    let log = JSON.parse(data.trim());
                    let ts = parseInt(log.__REALTIME_TIMESTAMP) / 1000;
                    let date = new Date(ts);
                    let timeStr = date.getHours().toString().padStart(2, '0') + ":" + date.getMinutes().toString().padStart(2, '0') + ":" + date.getSeconds().toString().padStart(2, '0');
                    let unit = log.SYSLOG_IDENTIFIER || log._SYSTEMD_UNIT || "Kernel";
                    let msg = log.MESSAGE || "Unknown message";
                    // Filter out benign proprietary csc_vpnagent certificate store initialization errors
                    if (unit.toLowerCase().includes("vpnagent") || unit.toLowerCase().includes("secureclient")) {
                        if (msg.includes("CERTSTORE_ERROR_BAD_PARAMETER") || msg.includes("CNSSCert") || msg.includes("getCertDBPath") || msg.includes("InitNSS") || msg.includes("addNSSStore") || msg.includes("OpenStores"))
                            return ;

                    }
                    logModel.append({
                        "time": timeStr,
                        "unit": unit,
                        "message": msg
                    });
                } catch (e) {
                }
            }
        }

    }

    // 2. Boot performance timings analyzer
    Process {
        id: bootAnalyzer

        command: ["systemd-analyze"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let line = text.trim();
                    if (line.includes("Startup finished in")) {
                        root.totalBootTime = line.split("=").pop().trim();
                        // Parse individual segments
                        let matchKernel = line.match(/([\d\.]+)s\s*\(kernel\)/);
                        let matchInitrd = line.match(/([\d\.]+)s\s*\(initrd\)/);
                        let matchUserspace = line.match(/([\d\.]+)s\s*\(userspace\)/);
                        let kSec = matchKernel ? parseFloat(matchKernel[1]) : 0;
                        let iSec = matchInitrd ? parseFloat(matchInitrd[1]) : 0;
                        let uSec = matchUserspace ? parseFloat(matchUserspace[1]) : 0;
                        root.kernelTime = kSec > 0 ? kSec + "s" : "N/A";
                        root.initrdTime = iSec > 0 ? iSec + "s" : "N/A";
                        root.userspaceTime = uSec > 0 ? uSec + "s" : "N/A";
                        let sum = kSec + iSec + uSec;
                        if (sum > 0) {
                            root.kernelPct = kSec / sum;
                            root.initrdPct = iSec / sum;
                            root.userspacePct = uSec / sum;
                        }
                    }
                } catch (e) {
                    console.log("Error analyzing boot timings: " + e);
                }
            }
        }

    }

    // 3. Slowest booting services (systemd blame)
    Process {
        id: blameAnalyzer

        command: ["sh", "-c", "systemd-analyze blame | head -n 5"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                blameModel.clear();
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let l = line.trim();
                    if (l !== "") {
                        let parts = l.split(/\s+/);
                        if (parts.length >= 2) {
                            let duration = parts[0].trim();
                            let service = parts[1].trim();
                            blameModel.append({
                                "duration": duration,
                                "service": service
                            });
                        }
                    }
                });
            }
        }

    }

    // 4. Core dumps crash scanner
    Process {
        id: crashAnalyzer

        command: ["sh", "-c", "coredumpctl list -r -n 5 || echo 'no coredumpctl'"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                crashModel.clear();
                if (text.includes("no coredumpctl") || text.includes("No coredumps found"))
                    return ;

                let lines = text.trim().split("\n");
                // Skip header line
                for (let i = 1; i < lines.length; i++) {
                    // Short date Sat May 30

                    let line = lines[i].trim();
                    if (line !== "") {
                        let parts = line.split(/\s{2,}/);
                        if (parts.length >= 5) {
                            let timePart = parts[0].trim();
                            let sigPart = parts[3].trim();
                            let exePart = parts[4].trim();
                            let sizePart = parts.length > 5 ? parts[5].trim() : "N/A";
                            // Shorten executable path
                            let appName = exePart.split('/').pop();
                            let signalStr = sigPart.startsWith("SIG") ? sigPart : "SIG" + sigPart;
                            crashModel.append({
                                "time": timePart.substring(4, 16),
                                "signal": signalStr,
                                "app": appName,
                                "size": sizePart
                            });
                        }
                    }
                }
            }
        }

    }

    // 5. Diagnostics report exporter background execution
    Process {
        id: reportExporter

        property string targetFile: "/home/sekkei/System_Diagnostic_Report.txt"

        command: ["sh", "-c", "printf \"========================================\\nSYSTEM DIAGNOSTICS & LOGS REPORT\\n========================================\\nGenerated on: $(date)\\nHostname: $(cat /etc/hostname)\\nKernel: $(uname -r)\\n\\nSYSTEM BOOT TIMINGS:\\n--------------------\\n$(systemd-analyze)\\n\\nSLOWEST BACKGROUND SERVICES (BLAME):\\n-------------------------------------\\n$(systemd-analyze blame | head -n 15)\\n\\nRECENT SYSTEMD CORE CRASHES:\\n----------------------------\\n$(coredumpctl list -r -n 15 2>/dev/null || echo 'No core dumps logged.')\\n\\nRECENT KERNEL ERROR LOGS:\\n-------------------------\\n$(journalctl -p 3 -xb -n 30 --no-pager)\\n\\n\" > " + targetFile]
        running: false
        onExited: (exitCode) => {
            root.exportRunning = false;
            if (exitCode === 0)
                root.reportStatus = "SUCCESS: Diagnostic report saved to ~/System_Diagnostic_Report.txt";
            else
                root.reportStatus = "ERROR: Failed to export report.";
            statusTimer.start();
        }
    }

    Timer {
        id: statusTimer

        interval: 6000
        onTriggered: root.reportStatus = ""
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

            // Header Row
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "System Diagnostics & Logs Console"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.reportStatus !== "" ? root.reportStatus : "Examine boot initialization speeds, analyze service blame timing, and audit core logs."
                        font.pixelSize: 10
                        color: root.reportStatus.includes("SUCCESS") ? Theme.green : (root.reportStatus.includes("ERROR") ? Theme.red : Theme.fgMuted)
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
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
                        onTapped: root.refreshDiagnostics()
                    }

                }

                // Export Report Button
                Rectangle {
                    width: 140
                    height: 32
                    radius: 6
                    color: exportHover.hovered ? Theme.red : Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰚔"
                            font.pixelSize: 13
                            color: Theme.red
                        }

                        Text {
                            text: "Export Report"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: exportHover
                    }

                    TapHandler {
                        onTapped: {
                            root.exportRunning = true;
                            root.reportStatus = "Generating diagnostic report...";
                            reportExporter.running = false;
                            reportExporter.running = true;
                        }
                    }

                }

            }

            // Section 1: System Boot Analyzer timing bar
            Text {
                text: "Boot Optimization & Speed Benchmarks"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 150
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: "Systemd Analyze Timeline"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Total Speed: " + root.totalBootTime
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.red
                            font.family: Theme.fontFamily
                        }

                    }

                    // Timeline Stacked bar
                    Rectangle {
                        Layout.fillWidth: true
                        height: 12
                        radius: 6
                        color: Theme.bgSecondary
                        clip: true

                        // Kernel segment
                        Rectangle {
                            id: kernelBar

                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * root.kernelPct
                            color: Theme.red
                            radius: width > 0 ? 6 : 0

                            Behavior on width {
                                NumberAnimation {
                                    duration: 500
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                        // Initrd segment
                        Rectangle {
                            id: initrdBar

                            anchors.left: kernelBar.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * root.initrdPct
                            color: Theme.yellow
                            radius: width > 0 ? 6 : 0

                            Behavior on width {
                                NumberAnimation {
                                    duration: 500
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                        // Userspace segment
                        Rectangle {
                            id: userBar

                            anchors.left: initrdBar.right
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * root.userspacePct
                            color: "#38bdf8"
                            radius: width > 0 ? 6 : 0

                            Behavior on width {
                                NumberAnimation {
                                    duration: 500
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                    }

                    // Legend and discrete metrics
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        // Kernel
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.red
                            }

                            ColumnLayout {
                                spacing: 1

                                Text {
                                    text: "Kernel Init"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.kernelTime
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Initrd
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: Theme.yellow
                            }

                            ColumnLayout {
                                spacing: 1

                                Text {
                                    text: "Initrd Load"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.initrdTime
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Userspace
                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: "#38bdf8"
                            }

                            ColumnLayout {
                                spacing: 1

                                Text {
                                    text: "Userspace Load"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.userspaceTime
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

            // Section 2: Services Blame & Crash log columns
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                // Slowest Services (Blame) Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 220
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Text {
                            text: "Slowest Services (Systemd Blame)"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: blameModel.count > 0

                            Repeater {
                                model: blameModel

                                delegate: RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: "󱖢"
                                        font.pixelSize: 12
                                        color: Theme.red
                                    }

                                    Text {
                                        text: model.service
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: model.duration
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.red
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                        Text {
                            visible: blameModel.count === 0
                            text: "No startup service metrics available."
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                        }

                    }

                }

                // Recent Crashes (Core Dumps) Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 220
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Text {
                            text: "Recent Application Crashes"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            visible: crashModel.count > 0

                            Repeater {
                                model: crashModel

                                delegate: RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: "󰂭"
                                        font.pixelSize: 12
                                        color: Theme.yellow
                                    }

                                    ColumnLayout {
                                        spacing: 1
                                        Layout.fillWidth: true

                                        Text {
                                            text: model.app
                                            font.pixelSize: 10
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: model.time + " • " + model.size
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        width: 50
                                        height: 16
                                        radius: 4
                                        color: "#3b1a1a"
                                        border.color: Theme.red
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: model.signal
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignCenter
                            visible: crashModel.count === 0
                            spacing: 4

                            Text {
                                text: "󰄬"
                                font.pixelSize: 22
                                color: Theme.green
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "No system core crashes registered."
                                font.pixelSize: 10
                                font.family: Theme.fontFamily
                                color: Theme.fgMuted
                                Layout.alignment: Qt.AlignHCenter
                            }

                        }

                    }

                }

            }

            // Section 3: High-Performance Live logs viewer
            RowLayout {
                Layout.fillWidth: true

                Text {
                    text: "Systemd Journal Log Analyzer"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Item {
                    Layout.fillWidth: true
                }

                // Segments log levels picker
                RowLayout {
                    spacing: 6

                    Rectangle {
                        width: 60
                        height: 24
                        radius: 12
                        color: root.activeLogLevel === "3" ? Theme.redBg : Theme.bgTertiary
                        border.color: root.activeLogLevel === "3" ? Theme.red : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Errors"
                            font.pixelSize: 9
                            font.bold: true
                            color: root.activeLogLevel === "3" ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                root.activeLogLevel = "3";
                                root.refreshDiagnostics();
                            }
                        }

                    }

                    Rectangle {
                        width: 60
                        height: 24
                        radius: 12
                        color: root.activeLogLevel === "4" ? Theme.redBg : Theme.bgTertiary
                        border.color: root.activeLogLevel === "4" ? Theme.red : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Warns"
                            font.pixelSize: 9
                            font.bold: true
                            color: root.activeLogLevel === "4" ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                root.activeLogLevel = "4";
                                root.refreshDiagnostics();
                            }
                        }

                    }

                    Rectangle {
                        width: 60
                        height: 24
                        radius: 12
                        color: root.activeLogLevel === "6" ? Theme.redBg : Theme.bgTertiary
                        border.color: root.activeLogLevel === "6" ? Theme.red : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Info"
                            font.pixelSize: 9
                            font.bold: true
                            color: root.activeLogLevel === "6" ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                root.activeLogLevel = "6";
                                root.refreshDiagnostics();
                            }
                        }

                    }

                }

            }

            // Inline Search logs box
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
                        onTextChanged: root.logSearchQuery = text

                        Text {
                            text: "Type to filter log lines dynamically..."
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

            // Log Lines Table Roster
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
                        text: "TIME"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 60
                    }

                    Text {
                        text: "UNIT / PROCESS"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 120
                    }

                    Text {
                        text: "JOURNAL MESSAGE FEED"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: logModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: Math.max(32, msgText.paintedHeight + 14)
                        color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                        radius: 4
                        visible: root.filterLogs(model.unit, model.message)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 12

                            Text {
                                text: model.time
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 60
                                Layout.alignment: Qt.AlignTop
                            }

                            Text {
                                text: model.unit
                                font.pixelSize: 10
                                font.bold: true
                                color: root.activeLogLevel === "3" ? Theme.red : (root.activeLogLevel === "4" ? Theme.yellow : "#38bdf8")
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 120
                                elide: Text.ElideRight
                                Layout.alignment: Qt.AlignTop
                            }

                            Text {
                                id: msgText

                                text: model.message
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                wrapMode: Text.Wrap
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                            }

                        }

                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 60
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    visible: logModel.count === 0

                    Text {
                        anchors.centerIn: parent
                        text: "No matching boot logs in this scope."
                        font.pixelSize: 10
                        font.family: Theme.fontFamily
                        color: Theme.fgMuted
                    }

                }

            }

            Item {
                height: 20
            }

        }

    }

    // --- Glassmorphic Report Loading Screen Overlay ---
    Rectangle {
        id: reportOverlay

        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: root.exportRunning
        z: 100

        Rectangle {
            anchors.centerIn: parent
            width: 260
            height: 130
            radius: 12
            color: Qt.rgba(Theme.bgTertiary.r, Theme.bgTertiary.g, Theme.bgTertiary.b, 0.85)
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 12

                Text {
                    text: "󰚔"
                    font.pixelSize: 28
                    color: Theme.red
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 1000
                        loops: Animation.Infinite
                        running: reportOverlay.visible
                    }

                }

                Text {
                    text: "Compiling System Health..."
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: "Exporting logs and boot analytics asynchronously."
                    font.pixelSize: 9
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

            }

        }

        // Block inputs below
        TapHandler {
        }

    }

    // --- Smooth Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
