import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // Fallback generic kernel

    id: root

    // --- State Properties ---
    property string grubDefault: "0"
    property int grubTimeout: 5
    property string grubCmdline: ""
    property string activeCmdline: ""
    property int selectedEntryIndex: 0
    property bool isRebuilding: false
    property bool rebuildSuccess: false
    property string statusMessage: ""
    property string statusType: "" // "success", "error", "info"
    // Common boot flags array
    property var commonFlags: [{
        "name": "Quiet Boot",
        "flag": "quiet",
        "desc": "Suppresses non-essential log messages during startup."
    }, {
        "name": "Splash Screen",
        "flag": "splash",
        "desc": "Displays clean graphical animation at boot."
    }, {
        "name": "Nvidia KMS",
        "flag": "nvidia-drm.modeset=1",
        "desc": "Enables Wayland/DRM kernel modesetting for Nvidia drivers."
    }, {
        "name": "AMD P-State",
        "flag": "amd_pstate=active",
        "desc": "Enables Ryzen active hardware power profiles."
    }, {
        "name": "AMD GPU Clock",
        "flag": "amdgpu.ppfeaturemask=0xffffffff",
        "desc": "Unlocks advanced clocking controls for Radeon GPUs."
    }, {
        "name": "Loglevel 3",
        "flag": "loglevel=3",
        "desc": "Filters system startup console logs down to warnings."
    }, {
        "name": "No CPU Mitigations",
        "flag": "mitigations=off",
        "desc": "Disables safety mitigations for raw hardware speed."
    }]

    // Helper to identify visual icons for boot options
    function getIconForEntry(title) {
        let lower = title.toLowerCase();
        if (lower.includes("arch"))
            return "󰣇";

        // Arch Linux icon
        if (lower.includes("uefi") || lower.includes("firmware") || lower.includes("setup"))
            return "󰒲";

        // System Settings
        if (lower.includes("windows"))
            return "󰖳";

        // Windows icon
        if (lower.includes("ubuntu"))
            return "󰕈";

        // Ubuntu icon
        if (lower.includes("fedora"))
            return "󰣛";

        // Fedora icon
        if (lower.includes("gentoo"))
            return "󰣨";

        // Gentoo icon
        if (lower.includes("debian"))
            return "󰣚";

        // Debian icon
        return "󰏗";
    }

    function toggleFlagInCmdline(flag) {
        let current = root.grubCmdline.trim();
        let parts = current.split(/\s+/).filter((x) => {
            return x.length > 0;
        });
        let index = -1;
        let flagKey = flag.includes("=") ? flag.split("=")[0] : flag;
        for (let i = 0; i < parts.length; i++) {
            let partKey = parts[i].includes("=") ? parts[i].split("=")[0] : parts[i];
            if (partKey === flagKey) {
                index = i;
                break;
            }
        }
        if (index >= 0)
            parts.splice(index, 1);
        else
            parts.push(flag);
        root.grubCmdline = parts.join(" ");
    }

    function isFlagInCmdline(flag) {
        let current = root.grubCmdline.trim();
        let parts = current.split(/\s+/).filter((x) => {
            return x.length > 0;
        });
        let flagKey = flag.includes("=") ? flag.split("=")[0] : flag;
        for (let i = 0; i < parts.length; i++) {
            let partKey = parts[i].includes("=") ? parts[i].split("=")[0] : parts[i];
            if (partKey === flagKey)
                return true;

        }
        return false;
    }

    function refreshGrub() {
        readGrubProcess.running = false;
        readGrubProcess.running = true;
        readCmdlineProcess.running = false;
        readCmdlineProcess.running = true;
    }

    function saveAllSettings() {
        let selectedVal = "0";
        if (grubEntriesModel.count > 0 && root.selectedEntryIndex >= 0 && root.selectedEntryIndex < grubEntriesModel.count) {
            let entry = grubEntriesModel.get(root.selectedEntryIndex);
            // Default to matching ID/value (highly robust) or index path
            selectedVal = entry.value || entry.index_path || "0";
        }
        let overrides = {
            "GRUB_DEFAULT": selectedVal,
            "GRUB_TIMEOUT": root.grubTimeout.toString(),
            "GRUB_CMDLINE_LINUX_DEFAULT": root.grubCmdline
        };
        let jsonStr = JSON.stringify(overrides);
        root.statusType = "info";
        root.statusMessage = "Saving settings to /etc/default/grub (authenticating)...";
        saveGrubProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_grub.py", "update", "--json", jsonStr];
        saveGrubProcess.running = false;
        saveGrubProcess.running = true;
    }

    function rebuildGrubConfig() {
        root.isRebuilding = true;
        rebuildGrubProcess.running = false;
        rebuildGrubProcess.running = true;
    }

    Component.onCompleted: {
        refreshGrub();
    }

    // --- Data Models ---
    ListModel {
        id: grubEntriesModel
    }

    // --- Process Executors ---
    // 1. Read Grub Config and Options
    Process {
        id: readGrubProcess

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_grub.py", "read"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    if (parsed && parsed.error) {
                        console.log("Error reading grub config: " + parsed.error);
                        return ;
                    }
                    // Parse config properties
                    root.grubDefault = parsed.config.GRUB_DEFAULT || "0";
                    root.grubTimeout = parseInt(parsed.config.GRUB_TIMEOUT) || 0;
                    root.grubCmdline = parsed.config.GRUB_CMDLINE_LINUX_DEFAULT || "";
                    // Populate option list
                    grubEntriesModel.clear();
                    let currentSelectionIndex = 0;
                    parsed.entries.forEach((item, idx) => {
                        grubEntriesModel.append(item);
                        // Match current GRUB_DEFAULT setting to selected entry index
                        if (item.value === root.grubDefault || item.id === root.grubDefault || item.index_path === root.grubDefault || item.title === root.grubDefault)
                            currentSelectionIndex = idx;

                    });
                    root.selectedEntryIndex = currentSelectionIndex;
                } catch (e) {
                    console.log("Error parsing GRUB reader JSON: " + e);
                }
            }
        }

    }

    // 2. Read live cmdline
    Process {
        id: readCmdlineProcess

        command: ["cat", "/proc/cmdline"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.activeCmdline = text.trim();
            }
        }

    }

    // 3. Save overrides
    Process {
        id: saveGrubProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    if (parsed && parsed.success) {
                        root.statusType = "success";
                        root.statusMessage = "Configuration saved successfully to /etc/default/grub.";
                        statusTimer.start();
                        root.refreshGrub();
                    } else {
                        root.statusType = "error";
                        root.statusMessage = parsed.error || "Failed to save configuration.";
                    }
                } catch (e) {
                    root.statusType = "error";
                    root.statusMessage = "Authentication rejected or parsing failed.";
                }
            }
        }

    }

    // 4. Asynchronous Config Rebuilder
    Process {
        id: rebuildGrubProcess

        command: ["pkexec", "grub-mkconfig", "-o", "/boot/grub/grub.cfg"]
        running: false

        onExited: (exitCode) => {
            root.isRebuilding = false;
            root.statusType = exitCode === 0 ? "success" : "error";
            root.statusMessage = exitCode === 0 ? "GRUB bootloader menu entries rebuilt successfully." : "Failed to rebuild GRUB configuration (exit code " + exitCode + ").";
            statusTimer.start();
            if (exitCode === 0)
                root.refreshGrub();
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

            // Header Section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Bootloader & Startup Settings"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Configure the system's GRUB boot manager, kernel optimization arguments, startup timeouts, and build parameters."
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
                            onTapped: root.refreshGrub()
                        }

                    }

                    // Master Save Button
                    Rectangle {
                        width: 140
                        height: 28
                        radius: 6
                        color: saveAllHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Apply All Changes"
                            font.pixelSize: 11
                            font.bold: true
                            color: saveAllHover.hovered ? Theme.bg : Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: saveAllHover
                        }

                        TapHandler {
                            onTapped: root.saveAllSettings()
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

            // SECTION 1: OS Selection List
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "Default OS Boot Selector"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: grubEntriesModel

                        delegate: Rectangle {
                            id: entryCard

                            Layout.fillWidth: true
                            height: 48
                            radius: 8
                            color: index === root.selectedEntryIndex ? Theme.redBg : (entryHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                            border.color: index === root.selectedEntryIndex ? Theme.red : (entryHover.hovered ? Theme.borderActive : Theme.border)
                            border.width: 1

                            HoverHandler {
                                id: entryHover
                            }

                            TapHandler {
                                onTapped: {
                                    root.selectedEntryIndex = index;
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                // OS Brand/Type Icon
                                Text {
                                    text: root.getIconForEntry(model.title)
                                    font.pixelSize: 18
                                    color: index === root.selectedEntryIndex ? Theme.red : Theme.fgMuted
                                }

                                // Entry Info
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        text: model.title
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: model.submenu_title !== "" ? ("Inside submenu: " + model.submenu_title) : "Top-level main boot choice"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Path badge
                                Rectangle {
                                    height: 18
                                    radius: 4
                                    implicitWidth: pathLabel.implicitWidth + 10
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        id: pathLabel

                                        anchors.centerIn: parent
                                        text: model.index_path
                                        font.pixelSize: 8
                                        font.family: Theme.fontFamily
                                        color: Theme.fgDark
                                    }

                                }

                                // Radio/Check Circle
                                Rectangle {
                                    width: 16
                                    height: 16
                                    radius: 8
                                    color: index === root.selectedEntryIndex ? Theme.red : "transparent"
                                    border.color: index === root.selectedEntryIndex ? Theme.red : Theme.fgDark
                                    border.width: index === root.selectedEntryIndex ? 0 : 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: "white"
                                        visible: index === root.selectedEntryIndex
                                    }

                                }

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

            // SECTION 2: GRUB Menu Timeout Adjuster
            Rectangle {
                Layout.fillWidth: true
                height: 104
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 1
                            Layout.fillWidth: true

                            Text {
                                text: "Grub Menu Timeout"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "The delay in seconds before auto-launching the default boot option."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        // Custom Slider Control
                        Slider {
                            id: timeoutSlider

                            Layout.fillWidth: true
                            from: 0
                            to: 30
                            value: root.grubTimeout
                            onMoved: (val) => {
                                root.grubTimeout = Math.round(val);
                            }
                        }

                        // Numerical Input Field
                        Rectangle {
                            width: 60
                            height: 28
                            radius: 6
                            color: Theme.bgSecondary
                            border.color: timeoutInput.activeFocus ? Theme.red : Theme.border
                            border.width: 1

                            TextInput {
                                id: timeoutInput

                                anchors.fill: parent
                                anchors.margins: 4
                                horizontalAlignment: TextInput.AlignHCenter
                                verticalAlignment: TextInput.AlignVCenter
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                font.bold: true
                                color: Theme.fg
                                text: root.grubTimeout.toString()
                                onTextChanged: {
                                    let val = parseInt(text);
                                    if (!isNaN(val))
                                        root.grubTimeout = val;

                                }

                                validator: IntValidator {
                                    bottom: 0
                                    top: 99
                                }

                            }

                        }

                        Text {
                            text: "seconds"
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                }

            }

            // SECTION 3: Kernel Command Line Flags Panel
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Kernel Command Line Parameters"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                // Optimization Badges List
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "Common Optimizations & Flags (Click to Toggle)"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: root.commonFlags

                            delegate: Rectangle {
                                id: flagBadge

                                height: 26
                                radius: 13
                                implicitWidth: flagBadgeText.implicitWidth + 24
                                color: root.isFlagInCmdline(modelData.flag) ? Theme.redBg : Theme.bgTertiary
                                border.color: root.isFlagInCmdline(modelData.flag) ? Theme.red : (badgeHover.hovered ? Theme.fgDark : Theme.border)
                                border.width: 1

                                HoverHandler {
                                    id: badgeHover
                                }

                                TapHandler {
                                    onTapped: {
                                        root.toggleFlagInCmdline(modelData.flag);
                                    }
                                }

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: root.isFlagInCmdline(modelData.flag) ? "✓" : "+"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.isFlagInCmdline(modelData.flag) ? Theme.red : Theme.fgMuted
                                    }

                                    Text {
                                        id: flagBadgeText

                                        text: modelData.name
                                        font.pixelSize: 10
                                        font.bold: root.isFlagInCmdline(modelData.flag)
                                        color: root.isFlagInCmdline(modelData.flag) ? Theme.fg : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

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

                // Configured Editor
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Configured Boot Flags (GRUB_CMDLINE_LINUX_DEFAULT)"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 52
                        radius: 8
                        color: Theme.bgTertiary
                        border.color: cmdlineEditor.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8

                            Text {
                                text: "󰞵"
                                font.pixelSize: 16
                                color: Theme.fgMuted
                            }

                            TextInput {
                                id: cmdlineEditor

                                Layout.fillWidth: true
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                color: Theme.fg
                                clip: true
                                text: root.grubCmdline
                                selectByMouse: true
                                onTextChanged: {
                                    root.grubCmdline = text;
                                }

                                Text {
                                    text: "No boot flags defined. Enter custom kernel parameters here..."
                                    font.pixelSize: 11
                                    font.family: Theme.fontFamily
                                    color: Theme.fgDark
                                    visible: cmdlineEditor.text === ""
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                }

                            }

                            Text {
                                text: "✕"
                                font.pixelSize: 10
                                font.family: Theme.fontFamily
                                color: Theme.fgMuted
                                visible: cmdlineEditor.text !== ""

                                TapHandler {
                                    onTapped: cmdlineEditor.text = ""
                                }

                            }

                        }

                    }

                }

                // Read-only Live Proc Cmdline Block
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Live Active Boot Arguments (/proc/cmdline)"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: activeCmdlineLabel.implicitHeight + 16
                        radius: 8
                        color: "#050505"
                        border.color: "#181818"
                        border.width: 1

                        Text {
                            id: activeCmdlineLabel

                            anchors.fill: parent
                            anchors.margins: 10
                            text: root.activeCmdline || "Failed to read active boot parameters."
                            font.pixelSize: 10
                            font.family: "monospace"
                            color: "#00ff66"
                            wrapMode: Text.Wrap
                        }

                    }

                }

            }

            // SECTION 4: Rebuilder Actions
            Rectangle {
                Layout.fillWidth: true
                height: 84
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 8
                        color: Theme.redBg

                        Text {
                            anchors.centerIn: parent
                            text: "󰚑"
                            font.pixelSize: 20
                            color: Theme.red
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Regenerate GRUB Configuration"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Rebuild grub.cfg output files to write system changes dynamically to the boot sector partition."
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                    Rectangle {
                        width: 150
                        height: 32
                        radius: 6
                        color: rebuildHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Rebuild Bootloader"
                            font.pixelSize: 11
                            font.bold: true
                            color: rebuildHover.hovered ? Theme.bg : Theme.red
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: rebuildHover
                        }

                        TapHandler {
                            onTapped: root.rebuildGrubConfig()
                        }

                    }

                }

            }

            Item {
                height: 20
            }

        }

    }

    // Smooth scrollbar
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

    // Glassmorphic Spinner Overlay for Rebuilding Configuration
    Rectangle {
        id: spinnerOverlay

        anchors.fill: parent
        color: "#d5000000"
        visible: root.isRebuilding
        z: 9999

        // Block inputs
        TapHandler {
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 16

            Rectangle {
                width: 60
                height: 60
                radius: 30
                color: "transparent"
                border.color: Theme.red
                border.width: 4
                Layout.alignment: Qt.AlignHCenter

                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    color: "white"
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                }

                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 1000
                    loops: Animation.Infinite
                    running: root.isRebuilding
                }

            }

            Text {
                text: "Regenerating Boot Configuration..."
                font.pixelSize: 13
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
                Layout.alignment: Qt.AlignHCenter
            }

            Text {
                text: "Invoking system utility: pkexec grub-mkconfig -o /boot/grub/grub.cfg"
                font.pixelSize: 10
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                Layout.alignment: Qt.AlignHCenter
            }

        }

    }

}
