import "../../Modules"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    property bool loading: false
    property string statusMessage: ""
    property string errorMessage: ""
    // CUPS systemd service status
    property string cupsActiveState: "inactive"
    property bool cupsEnabledState: false
    property string cupsActionPending: ""

    function setStatus(msg) {
        root.statusMessage = msg;
        root.errorMessage = "";
        bannerTimer.restart();
    }

    function setError(err) {
        root.errorMessage = err;
        root.statusMessage = "";
        bannerTimer.restart();
    }

    // Helper functions
    function reload() {
        root.loading = true;
        printersLoader.running = false;
        printersLoader.running = true;
    }

    function addVirtualPdfPrinter(name, uri) {
        let trimmed = name.trim();
        if (!trimmed) {
            root.setError("Please enter a valid name for the PDF printer.");
            return ;
        }
        root.setStatus("Provisioning virtual PDF printer '" + trimmed + "'...");
        printerActionExecutor.running = false;
        printerActionExecutor.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_printers.py", "--action", "add", "--name", trimmed, "--uri", uri.trim() ? uri.trim() : "cups-pdf:/"];
        printerActionExecutor.running = true;
    }

    function deletePrinter(name) {
        root.setStatus("Removing configuration for '" + name + "'...");
        printerActionExecutor.running = false;
        printerActionExecutor.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_printers.py", "--action", "delete", "--name", name];
        printerActionExecutor.running = true;
    }

    function setDefaultPrinter(name) {
        root.setStatus("Setting '" + name + "' as default print target...");
        printerActionExecutor.running = false;
        printerActionExecutor.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_printers.py", "--action", "default", "--name", name];
        printerActionExecutor.running = true;
    }

    function cancelAllJobs(name) {
        root.setStatus("Cancelling print queue jobs for '" + name + "'...");
        printerActionExecutor.running = false;
        printerActionExecutor.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_printers.py", "--action", "cancel-all", "--name", name];
        printerActionExecutor.running = true;
    }

    function controlCupsService(cmd) {
        root.cupsActionPending = cmd;
        root.setStatus("Requesting daemon " + cmd + " for CUPS service...");
        serviceControlExecutor.running = false;
        serviceControlExecutor.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_printers.py", "--action", "service-control", "--name", "cups", "--cmd", cmd];
        serviceControlExecutor.running = true;
    }

    Component.onCompleted: {
        root.reload();
    }

    ListModel {
        id: printersModel
    }

    ListModel {
        id: scannersModel
    }

    // Timer to automatically fade alert banners
    Timer {
        id: bannerTimer

        interval: 6000
        onTriggered: {
            root.statusMessage = "";
            root.errorMessage = "";
        }
    }

    // Process to load current printers, scanners, and service status
    Process {
        id: printersLoader

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_printers.py"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    // default resolution Choice

                    let data = JSON.parse(text);
                    // Update CUPS Service state
                    root.cupsActiveState = data.cups_status.active;
                    root.cupsEnabledState = data.cups_status.enabled;
                    // Load Configured Printers
                    printersModel.clear();
                    if (data.printers && data.printers.length > 0)
                        data.printers.forEach((p) => {
                        printersModel.append({
                            "name": p.name,
                            "status": p.status,
                            "uri": p.uri,
                            "port_type": p.port_type,
                            "is_default": p.is_default,
                            "jobsJson": JSON.stringify(p.jobs || [])
                        });
                    });

                    // Load Discovered Scanners
                    scannersModel.clear();
                    if (data.scanners && data.scanners.length > 0)
                        data.scanners.forEach((s) => {
                        scannersModel.append({
                            "name": s.name,
                            "device": s.device,
                            "port": s.port,
                            "resolutionsJson": JSON.stringify(s.resolutions || []),
                            "selectedResolution": "300"
                        });
                    });

                } catch (e) {
                    console.log("Error reading printers output: " + e);
                    root.setError("Failed to parse CUPS printers or scanners configuration.");
                }
            }
        }

    }

    // Process to execute Printers CRUD Actions (Add, Delete, Default, Clear)
    Process {
        id: printerActionExecutor

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text);
                    if (res.success) {
                        root.setStatus("Operation completed successfully.");
                        newPrinterName.text = "";
                        newPrinterUri.text = "cups-pdf:/";
                        root.reload();
                    } else {
                        root.setError(res.error || "Printer operation failed.");
                    }
                } catch (e) {
                    root.setStatus("Requested operation finished.");
                    root.reload();
                }
            }
        }

    }

    // Process to execute Service Control Actions (Start, Stop, Restart)
    Process {
        id: serviceControlExecutor

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.cupsActionPending = "";
                try {
                    let res = JSON.parse(text);
                    if (res.success) {
                        root.setStatus("CUPS service status updated successfully.");
                        root.reload();
                    } else {
                        root.setError(res.error || "CUPS service control failed.");
                    }
                } catch (e) {
                    root.setStatus("CUPS service state changed.");
                    root.reload();
                }
            }
        }

    }

    // Main layout with support for unified smooth scrolling
    Flickable {
        id: pageFlickable

        anchors.fill: parent
        contentHeight: mainColumn.implicitHeight + 100
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: mainColumn

            width: parent.width - 24
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 24

            // Page Header card
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4

                    Text {
                        text: "Printers & Scanners"
                        font.pixelSize: 18
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Configure local and network printers, queues, virtual PDFs, and scanners."
                        font.pixelSize: 11
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                Item {
                    Layout.fillWidth: true
                }

                // Refresh Button
                Rectangle {
                    width: 90
                    height: 32
                    radius: 8
                    color: hoverRefresh.hovered ? Theme.bgTertiary : Theme.bgSecondary
                    border.color: hoverRefresh.hovered ? Theme.red : Theme.border
                    border.width: 1
                    clip: true

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: root.loading ? "↻" : "⟳"
                            font.pixelSize: 13
                            color: Theme.fg
                            font.bold: true

                            RotationAnimation on rotation {
                                running: root.loading
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 1000
                            }

                        }

                        Text {
                            text: root.loading ? "Syncing..." : "Sync State"
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: hoverRefresh
                    }

                    TapHandler {
                        onTapped: root.reload()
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

            // High-fidelity notifications / Alert banner
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: (root.statusMessage || root.errorMessage) ? innerAlertCol.implicitHeight + 24 : 0
                radius: 10
                color: root.errorMessage ? Theme.redBg : Qt.rgba(0.1, 0.8, 0.1, 0.12)
                border.color: root.errorMessage ? Theme.red : Theme.green
                border.width: 1
                clip: true
                visible: height > 0

                ColumnLayout {
                    id: innerAlertCol

                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4

                    RowLayout {
                        spacing: 8

                        Text {
                            text: root.errorMessage ? "󰅚" : "󰄬"
                            font.pixelSize: 14
                            color: root.errorMessage ? Theme.red : Theme.green
                        }

                        Text {
                            text: root.errorMessage ? "System Alert" : "Process Update"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    Text {
                        text: root.errorMessage ? root.errorMessage : root.statusMessage
                        font.pixelSize: 11
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }

                }

                Behavior on height {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutQuad
                    }

                }

            }

            // 1. CUPS SYSTEMD SERVICE STATUS PANEL
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: cupsInnerCol.implicitHeight + 32
                radius: 12
                color: Theme.bgSecondary
                border.color: Theme.border
                border.width: 1
                clip: true

                ColumnLayout {
                    id: cupsInnerCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 14

                    // Section Title Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 18
                            color: root.cupsActiveState === "active" ? Qt.rgba(0.1, 0.8, 0.1, 0.15) : Theme.redBg
                            border.color: root.cupsActiveState === "active" ? Theme.green : Theme.red
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰓦"
                                font.pixelSize: 18
                                color: root.cupsActiveState === "active" ? Theme.green : Theme.red
                            }

                        }

                        ColumnLayout {
                            spacing: 1

                            Text {
                                text: "Common Unix Printing System (CUPS) Service"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "systemd daemon: cups.service  •  Boot enabled: " + (root.cupsEnabledState ? "YES" : "NO")
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Pulse active state badge
                        Rectangle {
                            width: 120
                            height: 26
                            radius: 13
                            color: root.cupsActiveState === "active" ? Qt.rgba(0.1, 0.8, 0.1, 0.15) : Theme.redBg
                            border.color: root.cupsActiveState === "active" ? Theme.green : Theme.red
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: root.cupsActiveState === "active" ? Theme.green : Theme.red

                                    SequentialAnimation on opacity {
                                        running: true
                                        loops: Animation.Infinite

                                        NumberAnimation {
                                            from: 1
                                            to: 0.3
                                            duration: 1000
                                            easing.type: Easing.InOutQuad
                                        }

                                        NumberAnimation {
                                            from: 0.3
                                            to: 1
                                            duration: 1000
                                            easing.type: Easing.InOutQuad
                                        }

                                    }

                                }

                                Text {
                                    text: root.cupsActiveState.toUpperCase()
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: root.cupsActiveState === "active" ? Theme.green : Theme.red
                                    font.family: Theme.fontFamily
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

                    // Async service management action buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // Start Button
                        Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            radius: 8
                            color: root.cupsActionPending === "start" ? Theme.bgTertiary : root.cupsActiveState === "active" ? Theme.bgTertiary : Theme.redBg
                            border.color: root.cupsActionPending === "start" ? Theme.border : root.cupsActiveState === "active" ? Theme.border : Theme.red
                            border.width: 1
                            enabled: root.cupsActiveState !== "active" && root.cupsActionPending === ""

                            Text {
                                anchors.centerIn: parent
                                text: root.cupsActionPending === "start" ? "Starting..." : "Start Service"
                                font.pixelSize: 11
                                font.bold: parent.enabled
                                color: parent.enabled ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: hoverStart

                                enabled: parent.enabled
                            }

                            TapHandler {
                                onTapped: root.controlCupsService("start")
                            }

                        }

                        // Stop Button
                        Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            radius: 8
                            color: root.cupsActionPending === "stop" ? Theme.bgTertiary : root.cupsActiveState !== "active" ? Theme.bgTertiary : Theme.redBg
                            border.color: root.cupsActionPending === "stop" ? Theme.border : root.cupsActiveState !== "active" ? Theme.border : Theme.red
                            border.width: 1
                            enabled: root.cupsActiveState === "active" && root.cupsActionPending === ""

                            Text {
                                anchors.centerIn: parent
                                text: root.cupsActionPending === "stop" ? "Stopping..." : "Stop Service"
                                font.pixelSize: 11
                                font.bold: parent.enabled
                                color: parent.enabled ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: hoverStop

                                enabled: parent.enabled
                            }

                            TapHandler {
                                onTapped: root.controlCupsService("stop")
                            }

                        }

                        // Restart Button
                        Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            radius: 8
                            color: root.cupsActionPending === "restart" ? Theme.bgTertiary : Theme.bgSecondary
                            border.color: root.cupsActionPending === "restart" ? Theme.border : Theme.border
                            border.width: 1
                            enabled: root.cupsActionPending === ""

                            Text {
                                anchors.centerIn: parent
                                text: root.cupsActionPending === "restart" ? "Restarting..." : "Restart Service"
                                font.pixelSize: 11
                                font.bold: parent.enabled
                                color: parent.enabled ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: hoverRestartBtn

                                enabled: parent.enabled
                            }

                            TapHandler {
                                onTapped: root.controlCupsService("restart")
                            }

                        }

                    }

                }

            }

            // 2. CONFIGURED PRINTERS LIST SECTION
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Configured Printers & Active Queues"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        height: 1
                        Layout.fillWidth: true
                        color: Theme.border
                    }

                }

                // Empty State Card for Printers
                Rectangle {
                    Layout.fillWidth: true
                    height: 120
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    visible: printersModel.count === 0

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰐪"
                            font.pixelSize: 32
                            color: Theme.fgDark
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No active print systems discovered"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Add a virtual PDF printer below to start."
                            font.pixelSize: 10
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Repeater of printers
                Repeater {
                    model: printersModel

                    delegate: Rectangle {
                        id: printerCard

                        Layout.fillWidth: true
                        Layout.preferredHeight: pCol.implicitHeight + 28
                        radius: 12
                        color: hoverPrinter.hovered ? Theme.bgTertiary : Theme.bgSecondary
                        border.color: hoverPrinter.hovered ? Theme.red : Theme.border
                        border.width: 1
                        clip: true

                        HoverHandler {
                            id: hoverPrinter
                        }

                        ColumnLayout {
                            id: pCol

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                // Port/Type Icon
                                Rectangle {
                                    width: 40
                                    height: 40
                                    radius: 20
                                    color: model.is_default ? Theme.redBg : Theme.bgSecondary
                                    border.color: model.is_default ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: model.port_type === "Virtual PDF Port" ? "󰈦" : "󰐪"
                                        font.pixelSize: 18
                                        color: model.is_default ? Theme.red : Theme.fg
                                    }

                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true

                                    RowLayout {
                                        spacing: 8

                                        Text {
                                            text: model.name
                                            font.pixelSize: 14
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                        // Default Badge
                                        Rectangle {
                                            visible: model.is_default
                                            width: 60
                                            height: 18
                                            radius: 9
                                            color: Theme.redBg
                                            border.color: Theme.red
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: "DEFAULT"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: Theme.red
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                    Text {
                                        text: "URI: " + model.uri + "  •  " + model.port_type
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                                // Status Badge
                                Rectangle {
                                    width: 76
                                    height: 22
                                    radius: 11
                                    color: model.status === "Idle" ? Qt.rgba(0.1, 0.8, 0.1, 0.12) : model.status === "Printing" ? Qt.rgba(1, 0.8, 0, 0.12) : Theme.redBg
                                    border.color: model.status === "Idle" ? Theme.green : model.status === "Printing" ? Theme.yellow : Theme.red
                                    border.width: 1

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: model.status === "Idle" ? Theme.green : model.status === "Printing" ? Theme.yellow : Theme.red
                                        }

                                        Text {
                                            text: model.status.toUpperCase()
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: model.status === "Idle" ? Theme.green : model.status === "Printing" ? Theme.yellow : Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                            }

                            // Dynamic Job Queue List if jobs exist
                            ColumnLayout {
                                property var jobs: JSON.parse(model.jobsJson)

                                Layout.fillWidth: true
                                spacing: 6
                                visible: jobs.length > 0

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 1
                                    color: Theme.border
                                }

                                Text {
                                    text: "Active Print Job Queue (" + parent.jobs.length + ")"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Repeater {
                                    model: parent.jobs

                                    delegate: Rectangle {
                                        width: ListView.view ? ListView.view.width : parent.width
                                        Layout.fillWidth: true
                                        height: 38
                                        radius: 6
                                        color: Theme.bgSecondary
                                        border.color: Theme.border
                                        border.width: 1

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 10
                                            anchors.rightMargin: 10
                                            spacing: 12

                                            Text {
                                                text: "󰐪 Job #" + modelData.job_num
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                            Text {
                                                text: "User: " + modelData.user
                                                font.pixelSize: 10
                                                color: Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                            Text {
                                                text: "Size: " + modelData.size
                                                font.pixelSize: 10
                                                color: Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                            Item {
                                                Layout.fillWidth: true
                                            }

                                            Text {
                                                text: modelData.date
                                                font.pixelSize: 9
                                                color: Theme.fgDark
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                }

                            }

                            // Actions row
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                // "Set Default" Action Button
                                Rectangle {
                                    height: 28
                                    Layout.fillWidth: true
                                    radius: 6
                                    color: model.is_default ? Theme.bgTertiary : Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1
                                    enabled: !model.is_default && root.loading === false

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Set Default"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: parent.enabled ? Theme.fg : Theme.fgDark
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: hoverDef

                                        enabled: parent.enabled
                                    }

                                    TapHandler {
                                        onTapped: root.setDefaultPrinter(model.name)
                                    }

                                }

                                // "Clear Queue" Action Button
                                Rectangle {
                                    height: 28
                                    Layout.fillWidth: true
                                    radius: 6
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1
                                    enabled: root.loading === false

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Clear Queue"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: hoverClr
                                    }

                                    TapHandler {
                                        onTapped: root.cancelAllJobs(model.name)
                                    }

                                }

                                // "Delete Printer" Action Button
                                Rectangle {
                                    height: 28
                                    Layout.fillWidth: true
                                    radius: 6
                                    color: hoverDel.hovered ? Theme.redBg : Theme.bgSecondary
                                    border.color: hoverDel.hovered ? Theme.red : Theme.border
                                    border.width: 1
                                    enabled: root.loading === false

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Delete"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: hoverDel.hovered ? Theme.fg : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: hoverDel
                                    }

                                    TapHandler {
                                        onTapped: root.deletePrinter(model.name)
                                    }

                                }

                            }

                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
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

            // 3. SCANNER DISCOVERY SECTION
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Hardware Document Scanners"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        height: 1
                        Layout.fillWidth: true
                        color: Theme.border
                    }

                }

                // Empty State Card for Scanners
                Rectangle {
                    Layout.fillWidth: true
                    height: 120
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    visible: scannersModel.count === 0

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰚝"
                            font.pixelSize: 32
                            color: Theme.fgDark
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No imaging devices discovered"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Ensure scanners are connected, powered, or visible on local subnet."
                            font.pixelSize: 10
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Repeater of scanners
                Repeater {
                    model: scannersModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: scCol.implicitHeight + 28
                        radius: 12
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1
                        clip: true

                        ColumnLayout {
                            id: scCol

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 14
                            spacing: 12

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                Rectangle {
                                    width: 40
                                    height: 40
                                    radius: 20
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰚝"
                                        font.pixelSize: 18
                                        color: Theme.fg
                                    }

                                }

                                ColumnLayout {
                                    spacing: 2
                                    Layout.fillWidth: true

                                    Text {
                                        text: model.name
                                        font.pixelSize: 14
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "Device Path: " + model.device
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                                // Port Badge
                                Rectangle {
                                    width: 80
                                    height: 20
                                    radius: 10
                                    color: Theme.bgTertiary
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: model.port
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Theme.border
                            }

                            // Dynamic Glassmorphic Resolution Choices Chips
                            ColumnLayout {
                                property var resChoices: JSON.parse(model.resolutionsJson)

                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "Choose Active Scanning Resolution Choice"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    Repeater {
                                        model: parent.resChoices

                                        delegate: Rectangle {
                                            width: 70
                                            height: 28
                                            radius: 6
                                            color: model.selectedResolution === modelData ? Theme.redBg : Theme.bgTertiary
                                            border.color: model.selectedResolution === modelData ? Theme.red : Theme.border
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData + " DPI"
                                                font.pixelSize: 10
                                                font.bold: model.selectedResolution === modelData
                                                color: model.selectedResolution === modelData ? Theme.fg : Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                            HoverHandler {
                                                id: hoverChip
                                            }

                                            TapHandler {
                                                onTapped: {
                                                    model.selectedResolution = modelData;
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

            // 4. PRINTERS CRUD - ADD VIRTUAL PRINTER FORM
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Add Virtual Print Configuration"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        height: 1
                        Layout.fillWidth: true
                        color: Theme.border
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: crudFormCol.implicitHeight + 32
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        id: crudFormCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "Provision Virtual PDF Printer"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        // Printer Name Input
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "Printer Name"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 38
                                radius: 8
                                color: Theme.bgTertiary
                                border.color: newPrinterName.activeFocus ? Theme.red : Theme.border
                                border.width: 1

                                TextInput {
                                    id: newPrinterName

                                    anchors.fill: parent
                                    anchors.margins: 10
                                    color: Theme.fg
                                    font.pixelSize: 12
                                    font.family: Theme.fontFamily
                                    selectByMouse: true

                                    Text {
                                        text: "Enter printer name (e.g. PDF_Backup)..."
                                        color: Theme.fgDark
                                        font.pixelSize: 12
                                        font.family: Theme.fontFamily
                                        visible: newPrinterName.text === ""
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                    }

                                }

                            }

                        }

                        // Printer Connection URI Input
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "Connection Port / Device URI"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 38
                                radius: 8
                                color: Theme.bgTertiary
                                border.color: newPrinterUri.activeFocus ? Theme.red : Theme.border
                                border.width: 1

                                TextInput {
                                    id: newPrinterUri

                                    anchors.fill: parent
                                    anchors.margins: 10
                                    color: Theme.fg
                                    font.pixelSize: 12
                                    font.family: Theme.fontFamily
                                    selectByMouse: true
                                    text: "cups-pdf:/"

                                    Text {
                                        text: "Enter Connection URI (e.g. cups-pdf:/)..."
                                        color: Theme.fgDark
                                        font.pixelSize: 12
                                        font.family: Theme.fontFamily
                                        visible: newPrinterUri.text === ""
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                    }

                                }

                            }

                        }

                        // Provision Button
                        Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            radius: 8
                            color: newPrinterName.text.trim() !== "" ? Theme.redBg : Theme.bgTertiary
                            border.color: newPrinterName.text.trim() !== "" ? Theme.red : Theme.border
                            border.width: 1
                            enabled: newPrinterName.text.trim() !== "" && root.loading === false

                            Text {
                                anchors.centerIn: parent
                                text: "Provision Printer"
                                font.pixelSize: 11
                                font.bold: true
                                color: parent.enabled ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: hoverFormBtn

                                enabled: parent.enabled
                            }

                            TapHandler {
                                onTapped: root.addVirtualPdfPrinter(newPrinterName.text, newPrinterUri.text)
                            }

                        }

                    }

                }

            }

        }

    }

    // Smooth scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
