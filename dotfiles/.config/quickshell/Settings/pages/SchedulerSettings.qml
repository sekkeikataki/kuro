import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string searchQuery: ""
    property string actionStatusText: ""
    // Modal Control Properties
    property bool showCronModal: false
    property string activeCronInterval: "daily" // "hourly", "daily", "weekly", "custom"
    property string customCronPattern: "* * * * *"
    property string cronCommand: ""
    // Sandbox Execution State Properties
    property string sandboxOutput: ""
    property bool sandboxRunning: false
    property int sandboxExitCode: 0

    // --- Core Refresh Logic ---
    function refreshAll() {
        queryCron.running = false;
        queryCron.running = true;
        querySystemd.running = false;
        querySystemd.running = true;
    }

    // Action execution helpers
    function runCronSandbox(cmd, index) {
        root.sandboxOutput = "";
        root.sandboxRunning = true;
        root.actionStatusText = "Executing cron task in background...";
        cronModel.setProperty(index, "execState", "running");
        sandboxRunner.running = false;
        sandboxRunner.activeTaskType = "cron";
        sandboxRunner.activeCommand = cmd;
        sandboxRunner.activeIndex = index;
        sandboxRunner.command = ["sh", "-c", cmd];
        sandboxRunner.running = true;
    }

    function runSystemdSandbox(serviceName, scope, index) {
        root.sandboxOutput = "";
        root.sandboxRunning = true;
        root.actionStatusText = "Starting systemd unit: " + serviceName;
        systemdModel.setProperty(index, "execState", "running");
        sandboxRunner.running = false;
        sandboxRunner.activeTaskType = "systemd";
        sandboxRunner.activeCommand = serviceName;
        sandboxRunner.activeIndex = index;
        if (scope === "User")
            sandboxRunner.command = ["systemctl", "--user", "start", serviceName];
        else
            sandboxRunner.command = ["systemctl", "start", serviceName];
        sandboxRunner.running = true;
    }

    function saveCronJob() {
        let interval = "";
        if (root.activeCronInterval === "hourly")
            interval = "0 * * * *";
        else if (root.activeCronInterval === "daily")
            interval = "0 0 * * *";
        else if (root.activeCronInterval === "weekly")
            interval = "0 0 * * 0";
        else
            interval = root.customCronPattern.trim();
        let commandLine = root.cronCommand.trim();
        if (interval === "" || commandLine === "")
            return ;

        let script = `
import subprocess, sys
interval = """${interval}"""
cmd = """${commandLine}"""
entry = f"{interval} {cmd}"

res = subprocess.run(['crontab', '-l'], capture_output=True, text=True)
current = res.stdout.strip()
if current:
    new_cron = current + "\\n" + entry + "\\n"
else:
    new_cron = entry + "\\n"

subprocess.run(['crontab', '-'], input=new_cron, text=True)
`;
        root.actionStatusText = "Registering new scheduled task...";
        cronWriter.running = false;
        cronWriter.command = ["python3", "-c", script];
        cronWriter.running = true;
        root.showCronModal = false;
        root.cronCommand = "";
        statusTimer.start();
    }

    function deleteCronJob(rawLine) {
        let script = `
import subprocess, sys
raw_line = """${rawLine}"""
res = subprocess.run(['crontab', '-l'], capture_output=True, text=True)
lines = res.stdout.splitlines()
new_lines = [l for l in lines if l.strip() != raw_line.strip()]

if new_lines:
    new_cron = "\\n".join(new_lines) + "\\n"
    subprocess.run(['crontab', '-'], input=new_cron, text=True)
else:
    subprocess.run(['crontab', '-r'])
`;
        root.actionStatusText = "Removing scheduled task...";
        cronWriter.running = false;
        cronWriter.command = ["python3", "-c", script];
        cronWriter.running = true;
        statusTimer.start();
    }

    // Filtering helpers
    function filterCron(cmd) {
        if (root.searchQuery.trim() === "")
            return true;

        let q = root.searchQuery.toLowerCase();
        return cmd.toLowerCase().includes(q);
    }

    function filterSystemd(unit, activates) {
        if (root.searchQuery.trim() === "")
            return true;

        let q = root.searchQuery.toLowerCase();
        return unit.toLowerCase().includes(q) || activates.toLowerCase().includes(q);
    }

    Component.onCompleted: {
        refreshAll();
    }

    // Models
    ListModel {
        id: cronModel
    }

    ListModel {
        id: systemdModel
    }

    // 1. User Crontab Lister
    Process {
        id: queryCron

        command: ["python3", "-c", `
import subprocess, json
try:
    res = subprocess.run(['crontab', '-l'], capture_output=True, text=True)
    lines = res.stdout.splitlines()
except Exception as e:
    lines = []

cron_jobs = []
for line in lines:
    line = line.strip()
    if not line or line.startswith('#'):
        continue
    if line.startswith('@'):
        parts = line.split(None, 1)
        if len(parts) >= 2:
            interval = parts[0]
            cmd = parts[1]
        else:
            interval = 'unknown'
            cmd = line
    else:
        parts = line.split(None, 5)
        if len(parts) >= 6:
            interval = ' '.join(parts[:5])
            cmd = parts[5]
        else:
            interval = 'unknown'
            cmd = line

    readable = interval
    if interval == '0 * * * *': readable = 'Hourly'
    elif interval == '0 0 * * *': readable = 'Daily'
    elif interval == '0 0 * * 0': readable = 'Weekly'
    elif interval == '0 0 1 * *': readable = 'Monthly'
    elif interval == '@hourly': readable = 'Hourly'
    elif interval == '@daily': readable = 'Daily'
    elif interval == '@weekly': readable = 'Weekly'
    elif interval == '@monthly': readable = 'Monthly'

    cron_jobs.append({
        'raw': line,
        'interval': interval,
        'readable': readable,
        'command': cmd,
        'execState': 'idle',
        'lastExitCode': 0
    })
print(json.dumps(cron_jobs))
`]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                cronModel.clear();
                try {
                    let textClean = text.trim();
                    if (textClean !== "") {
                        let list = JSON.parse(textClean);
                        list.forEach((item) => {
                            cronModel.append(item);
                        });
                    }
                } catch (e) {
                    console.log("Error parsing crontab: " + e);
                }
            }
        }

    }

    // 2. Systemd Timers Monitor (System & User Scopes)
    Process {
        id: querySystemd

        command: ["python3", "-c", `
import subprocess, json
def parse_timers(user=False):
    cmd = ["systemctl", "list-timers", "--all", "--no-pager", "--full"]
    if user:
        cmd.insert(1, "--user")
    try:
        res = subprocess.run(cmd, capture_output=True, text=True)
        lines = res.stdout.strip().splitlines()
    except Exception as e:
        return []
    if not lines:
        return []
    days = {"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"}
    timers = []
    for line in lines[1:]:
        line = line.strip()
        if not line or "timers listed" in line:
            continue
        parts = line.split()
        if len(parts) < 3:
            continue
        activates = parts[-1]
        unit = parts[-2]
        rem = parts[:-2]
        if rem[0] == "-":
            next_val = "-"
            rem = rem[1:]
        elif len(rem) >= 4 and rem[0] in days:
            next_val = " ".join(rem[:4])
            rem = rem[4:]
        else:
            next_val = rem[0]
            rem = rem[1:]
        last_idx = -1
        for i, val in enumerate(rem):
            if val == "-" or val in days:
                if val == "-":
                    last_idx = i
                    break
                elif i + 3 < len(rem):
                    if "-" in rem[i+1] and ":" in rem[i+2]:
                        last_idx = i
                        break
        if last_idx != -1:
            left_val = " ".join(rem[:last_idx])
            rem = rem[last_idx:]
            if rem[0] == "-":
                last_val = "-"
                passed_val = " ".join(rem[1:])
            else:
                last_val = " ".join(rem[:4])
                passed_val = " ".join(rem[4:])
        else:
            left_val = " ".join(rem)
            last_val = "-"
            passed_val = "-"
        if left_val == "": left_val = "-"
        if passed_val == "- -": passed_val = "-"
        timers.append({
            "unit": unit,
            "activates": activates,
            "next": next_val,
            "left": left_val,
            "last": last_val,
            "passed": passed_val,
            "scope": "User" if user else "System",
            "execState": "idle",
            "lastExitCode": 0
        })
    return timers

all_timers = parse_timers(False) + parse_timers(True)
print(json.dumps(all_timers))
`]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                systemdModel.clear();
                try {
                    let textClean = text.trim();
                    if (textClean !== "") {
                        let list = JSON.parse(textClean);
                        list.forEach((item) => {
                            systemdModel.append(item);
                        });
                    }
                } catch (e) {
                    console.log("Error parsing systemd timers: " + e);
                }
            }
        }

    }

    // --- Automation Actions & Writers ---
    Process {
        id: cronWriter

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshAll();
            }
        }

    }

    Timer {
        id: statusTimer

        interval: 6000
        onTriggered: root.actionStatusText = ""
    }

    // Interactive Sandbox Execution Runner
    Process {
        id: sandboxRunner

        property string activeTaskType: ""
        property string activeCommand: ""
        property int activeIndex: -1

        running: false
        onExited: (exitCode) => {
            root.sandboxRunning = false;
            root.sandboxExitCode = exitCode;
            if (exitCode === 0) {
                root.actionStatusText = "SUCCESS: Execution finished successfully.";
                if (activeTaskType === "cron" && activeIndex >= 0 && activeIndex < cronModel.count) {
                    cronModel.setProperty(activeIndex, "execState", "success");
                    cronModel.setProperty(activeIndex, "lastExitCode", 0);
                } else if (activeTaskType === "systemd" && activeIndex >= 0 && activeIndex < systemdModel.count) {
                    systemdModel.setProperty(activeIndex, "execState", "success");
                    systemdModel.setProperty(activeIndex, "lastExitCode", 0);
                }
            } else {
                root.actionStatusText = "ERROR: Failed with exit code " + exitCode;
                if (activeTaskType === "cron" && activeIndex >= 0 && activeIndex < cronModel.count) {
                    cronModel.setProperty(activeIndex, "execState", "failed");
                    cronModel.setProperty(activeIndex, "lastExitCode", exitCode);
                } else if (activeTaskType === "systemd" && activeIndex >= 0 && activeIndex < systemdModel.count) {
                    systemdModel.setProperty(activeIndex, "execState", "failed");
                    systemdModel.setProperty(activeIndex, "lastExitCode", exitCode);
                }
            }
            statusTimer.start();
        }

        stdout: StdioCollector {
            onStreamFinished: {
                root.sandboxOutput = text;
            }
        }

    }

    // --- Main Layout ---
    Flickable {
        id: pageFlickable

        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 80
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
                        text: "Task Scheduler & Automations"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.actionStatusText !== "" ? root.actionStatusText : "Configure background timers, schedule automated scripts, and test executions interactively."
                        font.pixelSize: 10
                        color: root.actionStatusText.includes("SUCCESS") ? Theme.green : (root.actionStatusText.includes("ERROR") ? Theme.red : Theme.fgMuted)
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Add Task Button
                Rectangle {
                    width: 110
                    height: 32
                    radius: 6
                    color: addHover.hovered ? Theme.red : Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰐖"
                            font.pixelSize: 13
                            color: Theme.fg
                        }

                        Text {
                            text: "Add Task"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: addHover
                    }

                    TapHandler {
                        onTapped: {
                            root.activeCronInterval = "daily";
                            root.cronCommand = "";
                            root.showCronModal = true;
                        }
                    }

                }

                // Refresh Button
                Rectangle {
                    width: 32
                    height: 32
                    radius: 6
                    color: refreshHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰚔"
                        font.pixelSize: 13
                        color: Theme.fgMuted
                    }

                    HoverHandler {
                        id: refreshHover
                    }

                    TapHandler {
                        onTapped: root.refreshAll()
                    }

                }

            }

            // Summary dashboard cards
            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                Rectangle {
                    Layout.fillWidth: true
                    height: 64
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 16

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 18
                            color: Theme.redBg

                            Text {
                                anchors.centerIn: parent
                                text: "󰔛"
                                font.pixelSize: 16
                                color: Theme.red
                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: cronModel.count + " Cron Automations"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "User-scope background scheduled scripts"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 64
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 16

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 18
                            color: Theme.redBg

                            Text {
                                anchors.centerIn: parent
                                text: "󰥔"
                                font.pixelSize: 16
                                color: Theme.red
                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: systemdModel.count + " Background Timers"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Systemd unit automation monitors"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // Search Bar Filter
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
                        onTextChanged: root.searchQuery = text

                        Text {
                            text: "Filter automated tasks by command, script, or systemd unit..."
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

            // --- Section 1: Cron Jobs Lister ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Cron Automations & Scripts"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Table Header
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        spacing: 12

                        Text {
                            text: "SCHEDULE"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 100
                        }

                        Text {
                            text: "AUTOMATION SCRIPT / COMMAND"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "LAST STATUS"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 90
                        }

                        Item {
                            Layout.preferredWidth: 100 // Spacer for Run Now and Delete buttons
                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Empty placeholder
                    Rectangle {
                        Layout.fillWidth: true
                        height: 80
                        color: Theme.bgTertiary
                        radius: 8
                        visible: cronModel.count === 0

                        Text {
                            anchors.centerIn: parent
                            text: "No active cron automation tasks registered."
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                        }

                    }

                    Repeater {
                        model: cronModel

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                            radius: 4
                            visible: root.filterCron(model.command)

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 12

                                Text {
                                    text: model.readable
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 100
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: model.command
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: model.execState === "running" ? "Running..." : model.execState === "success" ? "Success" : model.execState === "failed" ? "Failed" : "Idle"
                                    font.pixelSize: 10
                                    font.bold: model.execState !== "idle"
                                    color: model.execState === "running" ? Theme.yellow : model.execState === "success" ? Theme.green : model.execState === "failed" ? Theme.red : Theme.fgDark
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 90
                                }

                                RowLayout {
                                    spacing: 6
                                    Layout.preferredWidth: 100

                                    // Run Now
                                    Rectangle {
                                        width: 70
                                        height: 22
                                        radius: 4
                                        color: Theme.bgSecondary
                                        border.color: Theme.border
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Run Now"
                                            font.pixelSize: 8
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                        TapHandler {
                                            onTapped: root.runCronSandbox(model.command, index)
                                        }

                                    }

                                    // Delete
                                    Rectangle {
                                        width: 24
                                        height: 22
                                        radius: 4
                                        color: Theme.redBg
                                        border.color: Theme.red
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "✕"
                                            font.pixelSize: 9
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                        TapHandler {
                                            onTapped: root.deleteCronJob(model.raw)
                                        }

                                    }

                                }

                            }

                        }

                    }

                }

            }

            // --- Section 2: Systemd Timers Lister ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Systemd Background Service Timers"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    // Table Header
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        Layout.rightMargin: 8
                        spacing: 12

                        Text {
                            text: "TIMER UNIT"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 200
                        }

                        Text {
                            text: "NEXT EXECUTION STATE"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "LAST EXECUTION"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 200
                        }

                        Text {
                            text: "SCOPE"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 70
                        }

                        Item {
                            Layout.preferredWidth: 70 // Spacer for Run Now action button
                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Empty placeholder
                    Rectangle {
                        Layout.fillWidth: true
                        height: 80
                        color: Theme.bgTertiary
                        radius: 8
                        visible: systemdModel.count === 0

                        Text {
                            anchors.centerIn: parent
                            text: "No background timers found on this system."
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                        }

                    }

                    Repeater {
                        model: systemdModel

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 44
                            color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                            radius: 4
                            visible: root.filterSystemd(model.unit, model.activates)

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 12

                                // Timer Unit Details
                                ColumnLayout {
                                    spacing: 1
                                    Layout.preferredWidth: 200

                                    Text {
                                        text: model.unit
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: "Activates: " + model.activates
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                                // Next Run & Time Left
                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: model.next
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: model.left !== "-" ? ("(" + model.left + " left)") : ""
                                        font.pixelSize: 8
                                        color: Theme.red
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        visible: model.left !== "-"
                                    }

                                }

                                // Last Run Details
                                ColumnLayout {
                                    spacing: 1
                                    Layout.preferredWidth: 200

                                    Text {
                                        text: model.last
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: model.passed !== "-" ? ("(" + model.passed + ")") : ""
                                        font.pixelSize: 8
                                        color: Theme.fgDark
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        visible: model.passed !== "-"
                                    }

                                }

                                // Scope
                                Text {
                                    text: model.scope
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: model.scope === "User" ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 70
                                }

                                // Action: Run Now (Available for User timers, System timers require sudo)
                                Rectangle {
                                    width: 70
                                    height: 22
                                    radius: 4
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1
                                    visible: model.scope === "User"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Run Now"
                                        font.pixelSize: 8
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: root.runSystemdSandbox(model.activates, model.scope, index)
                                    }

                                }

                                Item {
                                    width: 70
                                    height: 22
                                    visible: model.scope !== "User"
                                }

                            }

                        }

                    }

                }

            }

            // Sandbox execution logs banner
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: root.sandboxOutput !== "" || root.sandboxRunning

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Interactive Sandbox Output Logs"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.sandboxRunning ? "Executing..." : ("Exit Code: " + root.sandboxExitCode)
                        font.pixelSize: 10
                        font.bold: true
                        color: root.sandboxRunning ? Theme.yellow : (root.sandboxExitCode === 0 ? Theme.green : Theme.red)
                        font.family: Theme.fontFamily
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 120
                    radius: 8
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1

                    ScrollView {
                        anchors.fill: parent
                        anchors.margins: 10
                        clip: true

                        Text {
                            text: root.sandboxOutput !== "" ? root.sandboxOutput : "Initializing on-demand shell runner..."
                            font.pixelSize: 10
                            font.family: "monospace"
                            color: Theme.fgMuted
                            wrapMode: Text.WrapAnywhere
                        }

                    }

                }

            }

            Item {
                height: 20
            }

        }

    }

    // --- Glassmorphic Cron Job Creator Modal Overlay ---
    Rectangle {
        id: cronModalOverlay

        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: root.showCronModal
        z: 100

        Rectangle {
            id: modalContainer

            width: Math.min(460, parent.width - 40)
            height: root.activeCronInterval === "custom" ? 340 : 280
            anchors.centerIn: parent
            radius: 16
            color: Qt.rgba(Theme.bgTertiary.r, Theme.bgTertiary.g, Theme.bgTertiary.b, 0.95)
            border.color: Theme.borderActive
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                Text {
                    text: "New Scheduled Automation Task"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                // Preset selector segmented buttons
                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Task Execution Interval"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: [{
                                "name": "Hourly",
                                "value": "hourly"
                            }, {
                                "name": "Daily",
                                "value": "daily"
                            }, {
                                "name": "Weekly",
                                "value": "weekly"
                            }, {
                                "name": "Custom",
                                "value": "custom"
                            }]

                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 32
                                radius: 6
                                color: root.activeCronInterval === modelData.value ? Theme.redBg : Theme.bgSecondary
                                border.color: root.activeCronInterval === modelData.value ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.name
                                    font.pixelSize: 10
                                    font.bold: root.activeCronInterval === modelData.value
                                    color: root.activeCronInterval === modelData.value ? Theme.fg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                TapHandler {
                                    onTapped: root.activeCronInterval = modelData.value
                                }

                            }

                        }

                    }

                }

                // Custom Cron pattern input (only if selected)
                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true
                    visible: root.activeCronInterval === "custom"

                    Text {
                        text: "Cron Expression Pattern (Min Hour DOM Month DOW)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: cronPatternInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: cronPatternInput

                            anchors.fill: parent
                            anchors.margins: 8
                            text: root.customCronPattern
                            color: Theme.fg
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            onTextChanged: root.customCronPattern = text

                            Text {
                                text: "e.g. */15 * * * *"
                                color: Theme.fgDark
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                    }

                }

                // Shell Command Input
                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Automation Command / Shell Script"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: cronCmdInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: cronCmdInput

                            anchors.fill: parent
                            anchors.margins: 8
                            text: root.cronCommand
                            color: Theme.fg
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            onTextChanged: root.cronCommand = text

                            Text {
                                text: "e.g. /bin/bash /home/user/script.sh"
                                color: Theme.fgDark
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                    }

                }

                // Modal Control Buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Layout.topMargin: 12

                    Rectangle {
                        width: 80
                        height: 32
                        radius: 6
                        color: "transparent"
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 10
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.showCronModal = false
                        }

                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        width: 130
                        height: 32
                        radius: 6
                        color: (root.cronCommand.trim() !== "" && (root.activeCronInterval !== "custom" || root.customCronPattern.trim() !== "")) ? Theme.red : Theme.bgSecondary
                        border.color: (root.cronCommand.trim() !== "" && (root.activeCronInterval !== "custom" || root.customCronPattern.trim() !== "")) ? Theme.red : Theme.border
                        border.width: 1
                        opacity: (root.cronCommand.trim() !== "" && (root.activeCronInterval !== "custom" || root.customCronPattern.trim() !== "")) ? 1 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "Register Task"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            enabled: (root.cronCommand.trim() !== "" && (root.activeCronInterval !== "custom" || root.customCronPattern.trim() !== ""))
                            onTapped: root.saveCronJob()
                        }

                    }

                }

            }

            Behavior on height {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutQuad
                }

            }

        }

        // Catch and consume clicks inside overlay but outside modal
        TapHandler {
            onTapped: {
            }
        }

    }

    // --- Smooth Unified Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
