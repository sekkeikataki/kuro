import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property bool loading: false
    property string activeTask: ""
    property string errorMessage: ""
    property string successMessage: ""
    // Modal Form State
    property bool showAddModal: false
    property string formSource: ""
    property string formMountpoint: ""
    property string formType: "samba" // samba, nfs, sshfs
    property string formWriteMode: "fstab" // fstab, systemd
    property bool sambaCredentials: false
    property string formUsername: ""
    property string formPassword: ""
    property string formOptions: ""

    function refreshStatus() {
        root.loading = true;
        errorMessage = "";
        readProcess.running = false;
        readProcess.running = true;
    }

    function addShare() {
        if (root.formSource.trim() === "" || root.formMountpoint.trim() === "") {
            root.errorMessage = "Source and mount point cannot be empty.";
            return ;
        }
        root.loading = true;
        root.activeTask = "Adding share configuration...";
        let cmd = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_shares.py", "add", "--source", root.formSource.trim(), "--mountpoint", root.formMountpoint.trim(), "--type", root.formType, "--write-mode", root.formWriteMode];
        if (root.formType === "samba" && root.sambaCredentials) {
            if (root.formUsername.trim() !== "")
                cmd.push("--username", root.formUsername.trim());

            if (root.formPassword.trim() !== "")
                cmd.push("--password", root.formPassword.trim());

        }
        if (root.formOptions.trim() !== "")
            cmd.push("--options", root.formOptions.trim());

        actionProcess.command = cmd;
        actionProcess.running = false;
        actionProcess.running = true;
    }

    function removeShare(mountpoint) {
        root.loading = true;
        root.activeTask = "Removing share configuration...";
        actionProcess.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_shares.py", "remove", "--mountpoint", mountpoint];
        actionProcess.running = false;
        actionProcess.running = true;
    }

    function mountShare(mountpoint) {
        root.loading = true;
        root.activeTask = "Mounting share volume...";
        actionProcess.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_shares.py", "mount", "--mountpoint", mountpoint];
        actionProcess.running = false;
        actionProcess.running = true;
    }

    function unmountShare(mountpoint) {
        root.loading = true;
        root.activeTask = "Unmounting share volume...";
        actionProcess.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_shares.py", "unmount", "--mountpoint", mountpoint];
        actionProcess.running = false;
        actionProcess.running = true;
    }

    function resetForm() {
        root.formSource = "";
        root.formMountpoint = "";
        root.formType = "samba";
        root.formWriteMode = "fstab";
        root.sambaCredentials = false;
        root.formUsername = "";
        root.formPassword = "";
        root.formOptions = "";
    }

    function suggestMountpoint(source, type) {
        if (!source || source.trim() === "")
            return "";

        let clean = source.replace(/\\/g, "/");
        let parts = clean.split("/");
        let baseName = "";
        for (let i = parts.length - 1; i >= 0; i--) {
            if (parts[i].trim() !== "") {
                baseName = parts[i].trim();
                break;
            }
        }
        // Clean characters that are invalid in filenames
        baseName = baseName.replace(/[:@\$\%\^\&\*\(\)\{\}\[\]\<\>\?\|\\]/g, "_").toLowerCase();
        if (!baseName || baseName === "")
            baseName = "share";

        return "/mnt/" + type + "_" + baseName;
    }

    // Auto-update suggested mount point when source changes if user hasn't typed a custom one
    onFormSourceChanged: {
        if (root.formSource.trim() !== "") {
            let suggested = suggestMountpoint(root.formSource, root.formType);
            if (root.formMountpoint === "" || root.formMountpoint.startsWith("/mnt/"))
                root.formMountpoint = suggested;

        }
    }
    onFormTypeChanged: {
        if (root.formSource.trim() !== "") {
            let suggested = suggestMountpoint(root.formSource, root.formType);
            if (root.formMountpoint === "" || root.formMountpoint.startsWith("/mnt/"))
                root.formMountpoint = suggested;

        }
    }
    Component.onCompleted: {
        refreshStatus();
    }
    onErrorMessageChanged: {
        if (errorMessage !== "")
            errorDismissTimer.restart();

    }

    // --- Models ---
    ListModel {
        id: sharesModel
    }

    ListModel {
        id: discoveredModel
    }

    // --- Processes ---
    // 1. Read Process
    Process {
        id: readProcess

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_shares.py", "read"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                sharesModel.clear();
                discoveredModel.clear();
                try {
                    let data = JSON.parse(text.trim());
                    if (data.configured)
                        data.configured.forEach((item) => {
                            sharesModel.append({
                                "source": item.source,
                                "mountpoint": item.mountpoint,
                                "type": item.type,
                                "options": item.options,
                                "write_mode": item.write_mode,
                                "active": item.active || false
                            });
                        });

                    // Also find non-configured active mounts to display them
                    if (data.mounts)
                        data.mounts.forEach((m) => {
                            // Check if already in model
                            let exists = false;
                            for (let i = 0; i < sharesModel.count; i++) {
                                if (sharesModel.get(i).mountpoint === m.mountpoint) {
                                    exists = true;
                                    break;
                                }
                            }
                            if (!exists)
                                sharesModel.append({
                                    "source": m.source,
                                    "mountpoint": m.mountpoint,
                                    "type": m.type,
                                    "options": m.options,
                                    "write_mode": "runtime",
                                    "active": true
                                });

                        });

                    if (data.discovered)
                        data.discovered.forEach((item) => {
                            discoveredModel.append(item);
                        });

                } catch (e) {
                    console.log("Error parsing update_shares.py read output: " + e);
                    root.errorMessage = "Failed to parse system network shares data.";
                }
                root.loading = false;
            }
        }

    }

    // 2. Action Process (Write/Delete/Mount/Unmount)
    Process {
        id: actionProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    if (res && res.success) {
                        root.successMessage = "Action completed successfully!";
                        successTimer.start();
                        root.showAddModal = false;
                        root.resetForm();
                    } else {
                        root.errorMessage = res.error || "An unknown error occurred during administrative share operations.";
                    }
                } catch (e) {
                    console.log("Action Process JSON parse error: " + e);
                    root.errorMessage = "Failed to apply share settings changes.";
                }
                root.activeTask = "";
                root.refreshStatus();
            }
        }

    }

    Timer {
        id: successTimer

        interval: 3500
        onTriggered: root.successMessage = ""
    }

    Timer {
        id: errorDismissTimer

        interval: 5000
        onTriggered: root.errorMessage = ""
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
                        text: "Network Shares & Mounts"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Configure persistent network connections to Samba/CIFS, NFS, and SSHFS network storage directories."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Header Control Row
                RowLayout {
                    spacing: 8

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
                            text: root.loading ? "Loading..." : "Refresh"
                            font.pixelSize: 10
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: refreshHover
                        }

                        TapHandler {
                            enabled: !root.loading
                            onTapped: root.refreshStatus()
                        }

                    }

                    // Add Share button
                    Rectangle {
                        width: 100
                        height: 28
                        radius: 4
                        color: addBtnHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "+ Add Share"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: addBtnHover
                        }

                        TapHandler {
                            onTapped: {
                                root.resetForm();
                                root.showAddModal = true;
                            }
                        }

                    }

                }

            }

            // Task Active/Error Status Banner
            Rectangle {
                Layout.fillWidth: true
                height: visible ? 32 : 0
                radius: 6
                color: root.errorMessage !== "" ? Theme.redBg : (root.successMessage !== "" ? "#1a3b1a" : Theme.redBg)
                border.color: root.errorMessage !== "" ? Theme.red : (root.successMessage !== "" ? Theme.green : Theme.red)
                border.width: 1
                visible: root.errorMessage !== "" || root.successMessage !== "" || root.activeTask !== ""

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Text {
                        text: root.errorMessage !== "" ? "󰅚" : (root.successMessage !== "" ? "󰄬" : "󰚔")
                        font.pixelSize: 12
                        color: root.errorMessage !== "" ? Theme.red : (root.successMessage !== "" ? Theme.green : Theme.red)
                    }

                    Text {
                        text: root.errorMessage !== "" ? root.errorMessage : (root.successMessage !== "" ? root.successMessage : root.activeTask)
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: "✕"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgMuted
                        visible: root.errorMessage !== "" || root.successMessage !== ""

                        TapHandler {
                            onTapped: {
                                root.errorMessage = "";
                                root.successMessage = "";
                            }
                        }

                    }

                }

            }

            // Section 1: Configured & Active Volumes
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Configured Volumes & Mount Points"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // If list is empty
                Rectangle {
                    Layout.fillWidth: true
                    height: 100
                    radius: 10
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    visible: sharesModel.count === 0 && !root.loading

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            text: "No Network Shares Configured"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Click '+ Add Share' above or select a discovered share to establish a network mount."
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Volume Cards Repeater
                Repeater {
                    model: sharesModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 72
                        radius: 10
                        color: Theme.bgSecondary
                        border.color: model.active ? Theme.red : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 16

                            // Fstype Icon
                            Rectangle {
                                width: 44
                                height: 44
                                radius: 8
                                color: model.active ? Theme.redBg : Theme.bgTertiary

                                Text {
                                    anchors.centerIn: parent
                                    text: model.type === "samba" ? "󰘚" : (model.type === "nfs" ? "󰖟" : "󰒍")
                                    font.pixelSize: 22
                                    color: model.active ? Theme.red : Theme.fgMuted
                                }

                            }

                            // Share Details
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.mountpoint
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    // Active Status Badge
                                    Rectangle {
                                        implicitWidth: statusText.implicitWidth + 10
                                        height: 16
                                        radius: 8
                                        color: model.active ? "#1a3b1a" : "#2d2d2d"
                                        border.color: model.active ? Theme.green : Theme.fgDark
                                        border.width: 1

                                        Text {
                                            id: statusText

                                            anchors.centerIn: parent
                                            text: model.active ? "Mounted" : "Offline / Unmounted"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: model.active ? Theme.green : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    // Write Mode Badge
                                    Rectangle {
                                        implicitWidth: writeModeText.implicitWidth + 10
                                        height: 16
                                        radius: 8
                                        color: Theme.bgTertiary
                                        border.color: Theme.border
                                        border.width: 1

                                        Text {
                                            id: writeModeText

                                            anchors.centerIn: parent
                                            text: model.write_mode === "fstab" ? "fstab" : (model.write_mode === "systemd" ? "systemd" : "runtime")
                                            font.pixelSize: 8
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                Text {
                                    text: model.source
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: "Options: " + (model.options ? model.options : "defaults")
                                    font.pixelSize: 8
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                            }

                            // Share Actions
                            RowLayout {
                                spacing: 8

                                // Mount / Unmount Toggle
                                Rectangle {
                                    width: 72
                                    height: 28
                                    radius: 5
                                    color: model.active ? Theme.bgTertiary : Theme.redBg
                                    border.color: model.active ? Theme.border : Theme.red
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: model.active ? "Unmount" : "Mount"
                                        font.pixelSize: 10
                                        font.bold: !model.active
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (model.active)
                                                root.unmountShare(model.mountpoint);
                                            else
                                                root.mountShare(model.mountpoint);
                                        }
                                    }

                                }

                                // Delete Configuration
                                Rectangle {
                                    width: 32
                                    height: 28
                                    radius: 5
                                    color: delHover.hovered ? Theme.red : Theme.redBg
                                    border.color: Theme.red
                                    border.width: 1
                                    visible: model.write_mode !== "runtime"

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰩹"
                                        font.pixelSize: 14
                                        color: delHover.hovered ? Theme.fg : Theme.red
                                    }

                                    HoverHandler {
                                        id: delHover
                                    }

                                    TapHandler {
                                        onTapped: root.removeShare(model.mountpoint)
                                    }

                                }

                            }

                        }

                    }

                }

            }

            // Section 2: Discovered Network Shares
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Discovered Network Shares (LAN)"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Text {
                    text: "Automatically scanned active network storage directories. Click a share card to pre-fill configuration."
                    font.pixelSize: 9
                    color: Theme.fgDark
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // If scan is empty
                Rectangle {
                    Layout.fillWidth: true
                    height: 80
                    radius: 10
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    visible: discoveredModel.count === 0 && !root.loading

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "No network hosts discovered yet."
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Ensure Samba, NFS, or SSH servers are active and reachable in your local subnet."
                            font.pixelSize: 8
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Grid Flow of discovered shares
                Flow {
                    Layout.fillWidth: true
                    spacing: 12

                    Repeater {
                        model: discoveredModel

                        delegate: Rectangle {
                            width: Math.max(220, (pageCol.width - 24) / 3)
                            height: 56
                            radius: 8
                            color: Theme.bgSecondary
                            border.color: discHover.hovered ? Theme.red : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 10

                                Text {
                                    text: model.type === "samba" ? "󰘚" : (model.type === "nfs" ? "󰖟" : "󰒍")
                                    font.pixelSize: 18
                                    color: Theme.red
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: model.name
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: model.description
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                            HoverHandler {
                                id: discHover
                            }

                            TapHandler {
                                onTapped: {
                                    root.formSource = model.name;
                                    root.formType = model.type;
                                    root.showAddModal = true;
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

            }

            Item {
                height: 20
            }

        }

    }

    // --- Glassmorphic Modal Dialog Overlay ---
    Rectangle {
        id: modalOverlay

        anchors.fill: parent
        color: "#d0000000" // premium dark blur overlay
        visible: root.showAddModal
        z: 100

        // consume inputs
        TapHandler {
        }

        Rectangle {
            id: modalContainer

            anchors.centerIn: parent
            width: Math.min(500, parent.width - 40)
            height: root.formType === "samba" && root.sambaCredentials ? 450 : 360
            radius: 12
            color: Theme.bgSecondary
            border.color: Theme.border
            border.width: 1

            // Colorful premium border at top
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: 3
                radius: 1.5
                color: Theme.red
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                ColumnLayout {
                    spacing: 2
                    Layout.fillWidth: true

                    Text {
                        text: "Establish Network Share Mount"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "🔒 Administrator authentication (pkexec) will be requested to secure changes."
                        font.pixelSize: 8
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                // Type & Write Strategy Selectors
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    // Type
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "Filesystem Type"
                            font.pixelSize: 8
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        RowLayout {
                            spacing: 4

                            Repeater {
                                model: ["samba", "nfs", "sshfs"]

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: 24
                                    radius: 4
                                    color: root.formType === modelData ? Theme.redBg : Theme.bgTertiary
                                    border.color: root.formType === modelData ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.toUpperCase()
                                        font.pixelSize: 8
                                        font.bold: root.formType === modelData
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: root.formType = modelData
                                    }

                                }

                            }

                        }

                    }

                    // Strategy
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "Storage Strategy"
                            font.pixelSize: 8
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        RowLayout {
                            spacing: 4

                            Repeater {
                                model: ["fstab", "systemd"]

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: 24
                                    radius: 4
                                    color: root.formWriteMode === modelData ? Theme.redBg : Theme.bgTertiary
                                    border.color: root.formWriteMode === modelData ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData === "fstab" ? "/etc/fstab" : "systemd unit"
                                        font.pixelSize: 8
                                        font.bold: root.formWriteMode === modelData
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: root.formWriteMode = modelData
                                    }

                                }

                            }

                        }

                    }

                }

                // Remote Source Input
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Remote Source Path (e.g. 192.168.1.100:/srv/nfs or //server/share)"
                        font.pixelSize: 8
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.bgTertiary
                        border.color: srcInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: srcInput

                            anchors.fill: parent
                            anchors.margins: 8
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            text: root.formSource
                            onTextChanged: root.formSource = text
                        }

                    }

                }

                // Mountpoint Input
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Local Mount Point Directory"
                        font.pixelSize: 8
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.bgTertiary
                        border.color: mntInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: mntInput

                            anchors.fill: parent
                            anchors.margins: 8
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            text: root.formMountpoint
                            onTextChanged: root.formMountpoint = text
                        }

                    }

                }

                // Private Samba Toggle
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    visible: root.formType === "samba"

                    Text {
                        text: "Private share requiring login credentials"
                        font.pixelSize: 9
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        id: swt

                        width: 36
                        height: 18
                        radius: 9
                        color: root.sambaCredentials ? Theme.red : Theme.bgTertiary
                        border.color: root.sambaCredentials ? Theme.red : Theme.border
                        border.width: 1

                        Rectangle {
                            width: 12
                            height: 12
                            radius: 6
                            color: Theme.fg
                            x: root.sambaCredentials ? (swt.width - width - 3) : 3
                            anchors.verticalCenter: parent.verticalCenter

                            Behavior on x {
                                NumberAnimation {
                                    duration: 150
                                }

                            }

                        }

                        TapHandler {
                            onTapped: root.sambaCredentials = !root.sambaCredentials
                        }

                    }

                }

                // Samba Credentials Form Inputs
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    visible: root.formType === "samba" && root.sambaCredentials

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "Username"
                            font.pixelSize: 8
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 30
                            radius: 5
                            color: Theme.bgTertiary
                            border.color: usrInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: usrInput

                                anchors.fill: parent
                                anchors.margins: 8
                                font.pixelSize: 10
                                font.family: Theme.fontFamily
                                color: Theme.fg
                                text: root.formUsername
                                onTextChanged: root.formUsername = text
                            }

                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "Password"
                            font.pixelSize: 8
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 30
                            radius: 5
                            color: Theme.bgTertiary
                            border.color: pwdInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: pwdInput

                                anchors.fill: parent
                                anchors.margins: 8
                                font.pixelSize: 10
                                font.family: Theme.fontFamily
                                color: Theme.fg
                                echoMode: TextInput.Password
                                text: root.formPassword
                                onTextChanged: root.formPassword = text
                            }

                        }

                    }

                }

                // Custom Options Input
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Custom Mount Options (Optional - override defaults)"
                        font.pixelSize: 8
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.bgTertiary
                        border.color: optInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: optInput

                            anchors.fill: parent
                            anchors.margins: 8
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            text: root.formOptions
                            onTextChanged: root.formOptions = text
                        }

                    }

                }

                // Modal Actions Button
                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 12
                    Layout.topMargin: 8

                    Rectangle {
                        width: 80
                        height: 28
                        radius: 5
                        color: cncH.hovered ? Theme.bgSecondary : Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: cncH
                        }

                        TapHandler {
                            onTapped: {
                                root.showAddModal = false;
                                root.resetForm();
                            }
                        }

                    }

                    Rectangle {
                        width: 80
                        height: 28
                        radius: 5
                        color: (root.formSource !== "" && root.formMountpoint !== "") ? (savH.hovered ? Theme.red : Theme.redBg) : Theme.bgSecondary
                        border.color: (root.formSource !== "" && root.formMountpoint !== "") ? Theme.red : Theme.border
                        border.width: 1
                        opacity: (root.formSource !== "" && root.formMountpoint !== "") ? 1 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "Add Share"
                            font.pixelSize: 10
                            font.bold: true
                            color: (root.formSource !== "" && root.formMountpoint !== "" && savH.hovered) ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: savH
                        }

                        TapHandler {
                            enabled: root.formSource !== "" && root.formMountpoint !== ""
                            onTapped: root.addShare()
                        }

                    }

                }

            }

        }

    }

    // --- Smooth Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
