import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property bool wifiBlocked: false
    property bool btBlocked: false
    property bool micMuted: false
    property bool ufwActive: false
    property bool wifiAvailable: false
    property bool btAvailable: false
    // Telemetry Toggles
    property bool dotnetOptOut: false
    property bool nextjsOptOut: false
    property bool vscodeOptOut: false
    property bool hostsBlockActive: false
    // Exif Stripper Properties
    property bool strippingActive: false
    property string activeFile: ""
    property string stripStatus: ""

    function runAction(cmd) {
        privacyAction.running = false;
        privacyAction.command = cmd;
        privacyAction.running = true;
    }

    // --- Core Refresh Logic ---
    function refreshData() {
        rfkillCheck.running = false;
        rfkillCheck.running = true;
        micCheck.running = false;
        micCheck.running = true;
        ufwCheck.running = false;
        ufwCheck.running = true;
        telemetryCheck.running = false;
        telemetryCheck.running = true;
        hostsCheck.running = false;
        hostsCheck.running = true;
        flatpakListProcess.running = false;
        flatpakListProcess.running = true;
    }

    function probePermissions(idx, appId) {
        let p = flatpakPermProcess.createObject(root, {
            "appIndex": idx,
            "appId": appId
        });
        p.running = true;
    }

    // Toggle Flatpak Permission Overrides
    function setFlatpakPermission(idx, appId, type, active) {
        let cmd = [];
        if (type === "network")
            cmd = ["flatpak", "override", "--user", active ? "--share=network" : "--unshare=network", appId];
        else if (type === "home")
            cmd = ["flatpak", "override", "--user", active ? "--filesystem=home" : "--nofilesystem=home", appId];
        flatpakModel.setProperty(idx, "probing", true);
        let proc = flatpakOverrideProcess.createObject(root, {
            "appIndex": idx,
            "appId": appId,
            "command": cmd
        });
        proc.running = true;
    }

    // --- Telemetry Config File Writer processes ---
    function toggleSystemdEnv(key, active) {
        let commandStr = "";
        if (active)
            commandStr = "mkdir -p ~/.config/environment.d && touch ~/.config/environment.d/99-privacy.conf && grep -q '" + key + "' ~/.config/environment.d/99-privacy.conf || echo '" + key + "=1' >> ~/.config/environment.d/99-privacy.conf";
        else
            commandStr = "mkdir -p ~/.config/environment.d && touch ~/.config/environment.d/99-privacy.conf && sed -i '/" + key + "/d' ~/.config/environment.d/99-privacy.conf";
        runAction(["sh", "-c", commandStr]);
    }

    function toggleVSCodeTelemetry(active) {
        // Safe node/python parser to inject/overwrite code settings cleanly without breaking JSON structure
        let script = `
import json, os
path = os.path.expanduser('~/.config/Code/User/settings.json')
os.makedirs(os.path.dirname(path), exist_ok=True)
data = {}
if os.path.exists(path):
    try:
        with open(path, 'r') as f: data = json.load(f)
    except: pass
if ${active ? 'True' : 'False'}:
    data['telemetry.telemetryLevel'] = 'off'
    data['telemetry.enableTelemetry'] = False
else:
    data.pop('telemetry.telemetryLevel', None)
    data.pop('telemetry.enableTelemetry', None)
with open(path, 'w') as f: json.dump(data, f, indent=4)
`;
        runAction(["python3", "-c", script]);
    }

    function toggleHostsBlocker(active) {
        let script = "";
        if (active)
            script = "grep -q 'telemetry-blocker' /etc/hosts || printf '\\n# telemetry-blocker\\n127.0.0.1 telemetry.microsoft.com\\n127.0.0.1 vortex.data.microsoft.com\\n127.0.0.1 telemetry.ng.bluemix.net\\n127.0.0.1 dc.services.visualstudio.com\\n127.0.0.1 olog.microsoft.com\\n127.0.0.1 visualstudio.com\\n' | pkexec tee -a /etc/hosts";
        else
            script = "pkexec sed -i '/# telemetry-blocker/,/visualstudio.com/d' /etc/hosts";
        runAction(["sh", "-c", script]);
    }

    Component.onCompleted: {
        refreshData();
    }

    // --- Action Handler Process ---
    Process {
        id: privacyAction

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshData();
            }
        }

    }

    // 1. Hardware RFKill checking
    Process {
        id: rfkillCheck

        command: ["sh", "-c", "wifi_avail=0; wifi_blocked=0; bt_avail=0; bt_blocked=0; if rfkill list | grep -q \"Wireless LAN\"; then wifi_avail=1; if rfkill list | grep -A 2 \"Wireless LAN\" | grep -q \"Soft blocked: yes\"; then wifi_blocked=1; fi; fi; if rfkill list | grep -q \"Bluetooth\"; then bt_avail=1; if rfkill list | grep -A 2 \"Bluetooth\" | grep -q \"Soft blocked: yes\"; then bt_blocked=1; fi; fi; echo \"WIFI_AVAIL:$wifi_avail\"; echo \"WIFI_BLOCKED:$wifi_blocked\"; echo \"BT_AVAIL:$bt_avail\"; echo \"BT_BLOCKED:$bt_blocked\""]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let parts = line.split(":");
                    if (parts.length === 2) {
                        let key = parts[0];
                        let val = parts[1] === "1";
                        if (key === "WIFI_AVAIL")
                            root.wifiAvailable = val;
                        else if (key === "WIFI_BLOCKED")
                            root.wifiBlocked = val;
                        else if (key === "BT_AVAIL")
                            root.btAvailable = val;
                        else if (key === "BT_BLOCKED")
                            root.btBlocked = val;
                    }
                });
            }
        }

    }

    // 2. Microphone Status check
    Process {
        id: micCheck

        command: ["wpctl", "get-volume", "@DEFAULT_AUDIO_SOURCE@"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.micMuted = text.includes("[MUTED]");
            }
        }

    }

    // 3. UFW Active check
    Process {
        id: ufwCheck

        command: ["systemctl", "is-active", "ufw"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.ufwActive = text.trim() === "active";
            }
        }

    }

    // 4. Telemetry Configuration probe
    Process {
        id: telemetryCheck

        command: ["sh", "-c", "mkdir -p ~/.config/environment.d && touch ~/.config/environment.d/99-privacy.conf && cat ~/.config/environment.d/99-privacy.conf && echo '---' && (cat ~/.config/Code/User/settings.json 2>/dev/null || echo '{}')"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parts = text.split("---");
                    if (parts.length >= 2) {
                        let envContent = parts[0];
                        root.dotnetOptOut = envContent.includes("DOTNET_CLI_TELEMETRY_OPTOUT=1");
                        root.nextjsOptOut = envContent.includes("NEXT_TELEMETRY_DISABLED=1");
                        let vsContent = parts[1].trim();
                        if (vsContent !== "") {
                            let data = JSON.parse(vsContent);
                            root.vscodeOptOut = data["telemetry.telemetryLevel"] === "off";
                        }
                    }
                } catch (e) {
                    console.log("Telemetry parse error: " + e);
                }
            }
        }

    }

    // 5. Hosts file block checker
    Process {
        id: hostsCheck

        command: ["grep", "-q", "telemetry-blocker", "/etc/hosts"]
        running: false
        onExited: (exitCode) => {
            root.hostsBlockActive = exitCode === 0;
        }
    }

    // --- Flatpak Permissions Model & Process ---
    ListModel {
        id: flatpakModel
    }

    Process {
        id: flatpakListProcess

        command: ["flatpak", "list", "--app", "--columns=application,name"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                flatpakModel.clear();
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let parts = line.split(/\s{2,}/);
                    if (parts.length >= 2) {
                        let id = parts[0].trim();
                        let name = parts[1].trim();
                        flatpakModel.append({
                            "appId": id,
                            "appName": name,
                            "hasNetwork": true,
                            "hasHome": true,
                            "probing": true
                        });
                        // Probe permissions for this app
                        probePermissions(flatpakModel.count - 1, id);
                    }
                });
            }
        }

    }

    Component {
        id: flatpakPermProcess

        Process {
            property int appIndex: 0
            property string appId: ""

            command: ["flatpak", "override", "--show", appId]

            stdout: StdioCollector {
                onStreamFinished: {
                    let overrides = text.trim();
                    let noNet = overrides.includes("unshare=network");
                    let noHome = overrides.includes("nofilesystem=home");
                    if (appIndex < flatpakModel.count) {
                        let item = flatpakModel.get(appIndex);
                        if (item && item.appId === appId) {
                            flatpakModel.setProperty(appIndex, "hasNetwork", !noNet);
                            flatpakModel.setProperty(appIndex, "hasHome", !noHome);
                            flatpakModel.setProperty(appIndex, "probing", false);
                        }
                    }
                }
            }

        }

    }

    Component {
        id: flatpakOverrideProcess

        Process {
            property int appIndex: 0
            property string appId: ""

            stdout: StdioCollector {
                onStreamFinished: {
                    probePermissions(appIndex, appId);
                }
            }

        }

    }

    // --- Exif Metadata Stripper Actions ---
    Process {
        id: zenityPicker

        command: ["/usr/bin/zenity", "--file-selection", "--title=Select Document or Image to Clean Metadata"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let filePath = text.trim();
                if (filePath !== "" && !filePath.includes("no")) {
                    root.activeFile = filePath;
                    root.strippingActive = true;
                    root.stripStatus = "Scrubbing Exif metadata...";
                    exifScrubber.command = ["exiftool", "-all=", "-overwrite_original", filePath];
                    exifScrubber.running = true;
                }
            }
        }

    }

    Process {
        id: exifScrubber

        running: false
        onRunningChanged: {
            if (!running) {
                root.strippingActive = false;
                if (exitCode === 0)
                    root.stripStatus = "SUCCESS: " + root.activeFile.split('/').pop() + " fully scrubbed!";
                else
                    root.stripStatus = "ERROR: Failed to strip file metadata.";
                statusTimer.start();
            }
        }
    }

    Timer {
        id: statusTimer

        interval: 5000
        onTriggered: root.stripStatus = ""
    }

    // --- Main Layout UI ---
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
            ColumnLayout {
                spacing: 4
                Layout.fillWidth: true

                Text {
                    text: "Privacy & App Sandboxing Shield"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Text {
                    text: "Toggle hardware killswitches, restrict telemetry modules, block tracker servers, and strip file EXIF metadata."
                    font.pixelSize: 10
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

            }

            // Section 1: Hardware Killswitches Grid
            Text {
                text: "Hardware Accessories & System Ports"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            GridLayout {
                columns: 2
                Layout.fillWidth: true
                columnSpacing: 12
                rowSpacing: 12

                // WIFI Switch
                PrivacyToggle {
                    title: "WiFi Access point"
                    statusText: !root.wifiAvailable ? "NOT PRESENT" : (root.wifiBlocked ? "DISABLED" : "SHIELD ACTIVE")
                    active: root.wifiAvailable && !root.wifiBlocked
                    available: root.wifiAvailable
                    icon: "󰖩"
                    onToggled: root.runAction(["rfkill", root.wifiBlocked ? "unblock" : "block", "wlan"])
                }

                // BT Switch
                PrivacyToggle {
                    title: "Bluetooth Radio"
                    statusText: !root.btAvailable ? "NOT PRESENT" : (root.btBlocked ? "DISABLED" : "SHIELD ACTIVE")
                    active: root.btAvailable && !root.btBlocked
                    available: root.btAvailable
                    icon: "󰂯"
                    onToggled: root.runAction(["rfkill", root.btBlocked ? "unblock" : "block", "bluetooth"])
                }

                // Mic Switch
                PrivacyToggle {
                    title: "Microphone Stream"
                    statusText: root.micMuted ? "MUTED / SHIELDED" : "LIVE LISTENING"
                    active: !root.micMuted
                    icon: "󰍬"
                    onToggled: root.runAction(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])
                }

                // UFW Toggle
                PrivacyToggle {
                    title: "UFW Firewall"
                    statusText: root.ufwActive ? "PROTECTING INCOMING" : "PORT EXPOSED"
                    active: root.ufwActive
                    icon: "󰒃"
                    onToggled: root.runAction(["pkexec", "systemctl", root.ufwActive ? "stop" : "start", "ufw"])
                }

            }

            // Section 2: Global Telemetry Shields
            Text {
                text: "Application Telemetry Opt-Out & Shielding"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: teleCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: teleCol

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Dotnet CLI Telemetry Shield
                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            Text {
                                text: ".NET Core CLI Telemetry"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Stops MS Dotnet SDK from sending command line behavior logs in background"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Rectangle {
                            width: 40
                            height: 20
                            radius: 10
                            color: root.dotnetOptOut ? Theme.redBg : Theme.bgSecondary
                            border.color: root.dotnetOptOut ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.dotnetOptOut ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                radius: 8
                                color: root.dotnetOptOut ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: root.toggleSystemdEnv("DOTNET_CLI_TELEMETRY_OPTOUT", !root.dotnetOptOut)
                            }

                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // NextJS SDK Telemetry Shield
                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            Text {
                                text: "Next.js / Gatsby Telemetry"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Blocks deployment structures and metric stats from being sent to Vercel/builders"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Rectangle {
                            width: 40
                            height: 20
                            radius: 10
                            color: root.nextjsOptOut ? Theme.redBg : Theme.bgSecondary
                            border.color: root.nextjsOptOut ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.nextjsOptOut ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                radius: 8
                                color: root.nextjsOptOut ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: root.toggleSystemdEnv("NEXT_TELEMETRY_DISABLED", !root.nextjsOptOut)
                            }

                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // VS Code Telemetry Shield
                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            Text {
                                text: "VS Code / VSCodium Analytics"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Forces Microsoft telemetry.telemetryLevel configuration to 'off' in settings.json"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Rectangle {
                            width: 40
                            height: 20
                            radius: 10
                            color: root.vscodeOptOut ? Theme.redBg : Theme.bgSecondary
                            border.color: root.vscodeOptOut ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.vscodeOptOut ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                radius: 8
                                color: root.vscodeOptOut ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: root.toggleVSCodeTelemetry(!root.vscodeOptOut)
                            }

                        }

                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Global Hosts-based Server Blocker
                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            Text {
                                text: "Master Server Hosts Blocker"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Reroutes MS Diagnostic and metric endpoints inside /etc/hosts directly to loopback (127.0.0.1)"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Rectangle {
                            width: 40
                            height: 20
                            radius: 10
                            color: root.hostsBlockActive ? Theme.green : Theme.bgSecondary
                            border.color: root.hostsBlockActive ? Theme.green : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.hostsBlockActive ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                radius: 8
                                color: root.hostsBlockActive ? Theme.green : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: root.toggleHostsBlocker(!root.hostsBlockActive)
                            }

                        }

                    }

                }

            }

            // Section 3: Metadata Stripper Action Card
            Text {
                text: "Document & Photo Metadata Stripper"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 12
                color: Theme.bgTertiary
                border.color: root.stripStatus.includes("SUCCESS") ? Theme.green : (root.stripStatus.includes("ERROR") ? Theme.red : Theme.border)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 16

                    Rectangle {
                        width: 50
                        height: 50
                        radius: 25
                        color: root.stripStatus.includes("SUCCESS") ? "#153315" : Theme.bgSecondary

                        Text {
                            anchors.centerIn: parent
                            text: root.stripStatus.includes("SUCCESS") ? "󰄬" : "󰛵"
                            font.pixelSize: 22
                            color: root.stripStatus.includes("SUCCESS") ? Theme.green : Theme.red
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: root.stripStatus !== "" ? root.stripStatus : "Strip Photo & Document Exif Metadata"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Select any JPG, PNG, or PDF file to clean out GPS stamps, camera hardware indices, creator credits, and creation dates immediately."
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                    }

                    Rectangle {
                        width: 110
                        height: 38
                        radius: 6
                        color: Theme.redBg
                        border.color: Theme.red
                        border.width: 1
                        enabled: !root.strippingActive

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰅖"
                                font.pixelSize: 12
                                color: Theme.red
                            }

                            Text {
                                text: "Scrub File"
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        TapHandler {
                            onTapped: {
                                zenityPicker.running = false;
                                zenityPicker.running = true;
                            }
                        }

                    }

                }

            }

            // Section 4: Flatpak Permissions Sandbox Inspector
            Text {
                text: "Flatpak Application Sandbox Permissions"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                visible: flatpakModel.count > 0

                Repeater {
                    model: flatpakModel

                    delegate: Rectangle {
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

                            // App Icon replacement
                            Rectangle {
                                width: 36
                                height: 36
                                radius: 18
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: model.appName ? model.appName.charAt(0).toUpperCase() : "A"
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }

                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: model.appName
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: model.appId
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                            }

                            // Sockets Network Toggle
                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Network Sockets"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 32
                                    height: 16
                                    radius: 8
                                    color: model.hasNetwork ? Theme.redBg : Theme.bgSecondary
                                    border.color: model.hasNetwork ? Theme.red : Theme.border
                                    border.width: 1

                                    Rectangle {
                                        x: model.hasNetwork ? 18 : 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 12
                                        height: 12
                                        radius: 6
                                        color: model.hasNetwork ? Theme.red : Theme.fgDark

                                        Behavior on x {
                                            NumberAnimation {
                                                duration: 150
                                            }

                                        }

                                    }

                                    TapHandler {
                                        enabled: !model.probing
                                        onTapped: root.setFlatpakPermission(index, model.appId, "network", !model.hasNetwork)
                                    }

                                }

                            }

                            Item {
                                width: 4
                            }

                            // Home Filesystem Toggle
                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Home Folders"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    width: 32
                                    height: 16
                                    radius: 8
                                    color: model.hasHome ? Theme.redBg : Theme.bgSecondary
                                    border.color: model.hasHome ? Theme.red : Theme.border
                                    border.width: 1

                                    Rectangle {
                                        x: model.hasHome ? 18 : 2
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 12
                                        height: 12
                                        radius: 6
                                        color: model.hasHome ? Theme.red : Theme.fgDark

                                        Behavior on x {
                                            NumberAnimation {
                                                duration: 150
                                            }

                                        }

                                    }

                                    TapHandler {
                                        enabled: !model.probing
                                        onTapped: root.setFlatpakPermission(index, model.appId, "home", !model.hasHome)
                                    }

                                }

                            }

                            // Probing spinner
                            Text {
                                text: "󰚔"
                                font.pixelSize: 12
                                color: Theme.red
                                visible: model.probing

                                RotationAnimation on rotation {
                                    from: 0
                                    to: 360
                                    duration: 1000
                                    loops: Animation.Infinite
                                    running: model.probing
                                }

                            }

                        }

                    }

                }

            }

            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: flatpakModel.count === 0

                Text {
                    anchors.centerIn: parent
                    text: "No Flatpak sandboxed applications found on host system."
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                    color: Theme.fgMuted
                }

            }

            Item {
                height: 20
            }

        }

    }

    // --- Glassmorphic Scrubbing Progress Overlay ---
    Rectangle {
        id: scrubOverlay

        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: root.strippingActive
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
                        running: scrubOverlay.visible
                    }

                }

                Text {
                    text: "Scrubbing Exif Metadata..."
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                    horizontalAlignment: Text.AlignHCenter
                    Layout.alignment: Qt.AlignHCenter
                }

                Text {
                    text: "Removing tags and geographic stamps asynchronously."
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
