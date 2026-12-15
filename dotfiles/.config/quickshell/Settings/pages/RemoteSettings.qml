import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property bool loading: true
    property string actionInProgress: ""
    property string statusMessage: ""
    property string toastType: "info"
    property bool showStatusToast: false
    // Editable SSH configs
    property int sshPort: 22
    property bool passwordAuth: true
    property bool pubkeyAuth: true
    // Active SSH configs from system
    property int activeSshPort: 22
    property bool activePasswordAuth: true
    property bool activePubkeyAuth: true
    // SSH Service running state
    property bool sshServiceActive: false
    property bool sshServiceEnabled: false
    // WayVNC Screen sharing state
    property bool wayvncActive: false
    property bool wayvncEnabled: false
    // Plasma KRDP Screen sharing state
    property bool rdpActive: false
    property bool rdpEnabled: false
    // Check if SSH config is modified
    property bool sshConfigModified: (sshPort !== activeSshPort || passwordAuth !== activePasswordAuth || pubkeyAuth !== activePubkeyAuth)

    // --- Actions ---
    function refreshData() {
        root.loading = true;
        queryRemoteSettings.running = false;
        queryRemoteSettings.running = true;
    }

    function saveSshConfig() {
        root.actionInProgress = "ssh_config";
        runSshWriteProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_remote.py", "write", "--json", JSON.stringify({
            "port": parseInt(root.sshPort),
            "password_auth": root.passwordAuth,
            "pubkey_auth": root.pubkeyAuth
        })];
        runSshWriteProcess.running = false;
        runSshWriteProcess.running = true;
    }

    function toggleSshService(active, enabled) {
        root.actionInProgress = "ssh_service";
        runSshWriteProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_remote.py", "write", "--json", JSON.stringify({
            "ssh_service_active": active,
            "ssh_service_enabled": enabled
        })];
        runSshWriteProcess.running = false;
        runSshWriteProcess.running = true;
    }

    function toggleWayVnc(active, enabled) {
        root.actionInProgress = "wayvnc";
        runUserWriteProcess.command = ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_remote.py", "write", "--json", JSON.stringify({
            "wayvnc_service_active": active,
            "wayvnc_service_enabled": enabled
        })];
        runUserWriteProcess.running = false;
        runUserWriteProcess.running = true;
    }

    function toggleRdp(active, enabled) {
        root.actionInProgress = "rdp";
        runUserWriteProcess.command = ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_remote.py", "write", "--json", JSON.stringify({
            "rdp_service_active": active,
            "rdp_service_enabled": enabled
        })];
        runUserWriteProcess.running = false;
        runUserWriteProcess.running = true;
    }

    Component.onCompleted: {
        root.refreshData();
    }

    ListModel {
        id: sessionsModel
    }

    // --- Processes ---
    // 1. Read configuration and sessions
    Process {
        id: queryRemoteSettings

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_remote.py", "read"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    root.activeSshPort = res.ssh.port;
                    root.sshPort = res.ssh.port;
                    root.activePasswordAuth = res.ssh.password_auth;
                    root.passwordAuth = res.ssh.password_auth;
                    root.activePubkeyAuth = res.ssh.pubkey_auth;
                    root.pubkeyAuth = res.ssh.pubkey_auth;
                    root.sshServiceActive = res.ssh.active;
                    root.sshServiceEnabled = res.ssh.enabled;
                    root.wayvncActive = res.sharing.wayvnc_active;
                    root.wayvncEnabled = res.sharing.wayvnc_enabled;
                    root.rdpActive = res.sharing.rdp_active;
                    root.rdpEnabled = res.sharing.rdp_enabled;
                    sessionsModel.clear();
                    if (res.sessions && res.sessions.length > 0)
                        res.sessions.forEach((sess) => {
                            sessionsModel.append(sess);
                        });

                } catch (e) {
                    console.log("Error parsing remote settings JSON: " + e);
                }
                root.loading = false;
            }
        }

    }

    // 2. Write SSH changes securely via pkexec
    Process {
        id: runSshWriteProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.actionInProgress = "";
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success) {
                        root.statusMessage = "SSH service configuration successfully updated.";
                        root.toastType = "success";
                    } else {
                        root.statusMessage = "Error: " + res.error;
                        root.toastType = "error";
                    }
                } catch (e) {
                    root.statusMessage = "Execution completed: " + text.trim();
                    root.toastType = "info";
                }
                root.showStatusToast = true;
                toastTimer.restart();
                root.refreshData();
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    root.actionInProgress = "";
                    root.statusMessage = "Authorization failed or configuration rejected: " + text.trim();
                    root.toastType = "error";
                    root.showStatusToast = true;
                    toastTimer.restart();
                    root.refreshData();
                }
            }
        }

    }

    // 3. Write User changes (WayVNC, RDP) immediately (no pkexec)
    Process {
        id: runUserWriteProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.actionInProgress = "";
                root.refreshData();
            }
        }

    }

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
                        text: "Remote Access & Sharing"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Manage secure terminal shell access, configure listener ports, and toggle graphical screen sharing options."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Refresh Button
                Rectangle {
                    width: 90
                    height: 28
                    radius: 6
                    color: refreshHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: refreshHover.hovered ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰚔"
                            font.pixelSize: 11
                            color: Theme.fg

                            RotationAnimation on rotation {
                                running: root.loading
                                loops: Animation.Infinite
                                from: 0
                                to: 360
                                duration: 1000
                            }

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
                        onTapped: root.refreshData()
                    }

                }

            }

            // SECTION 1: Secure Shell (SSH) Configuration Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "SSH DAEMON SERVICE"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fgDark
                    font.family: Theme.fontFamily
                    font.letterSpacing: 1
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: sshCardCol.implicitHeight + 32
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: sshCardCol

                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        // Header block inside the card
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 40
                                height: 40
                                radius: 8
                                color: root.sshServiceActive ? Theme.redBg : Theme.bgTertiary
                                border.color: root.sshServiceActive ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰠞"
                                    font.pixelSize: 20
                                    color: root.sshServiceActive ? Theme.red : Theme.fgMuted
                                }

                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: "Secure Shell (sshd)"
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    // Active Status Badge
                                    Rectangle {
                                        implicitWidth: sshActiveText.implicitWidth + 14
                                        height: 18
                                        radius: 9
                                        color: root.sshServiceActive ? Qt.rgba(0.1, 0.8, 0.1, 0.12) : Theme.bgTertiary
                                        border.color: root.sshServiceActive ? Theme.green : Theme.border
                                        border.width: 1

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 4

                                            Rectangle {
                                                width: 6
                                                height: 6
                                                radius: 3
                                                color: root.sshServiceActive ? Theme.green : Theme.fgMuted

                                                SequentialAnimation on opacity {
                                                    running: root.sshServiceActive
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
                                                id: sshActiveText

                                                text: root.sshServiceActive ? "ACTIVE" : "INACTIVE"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: root.sshServiceActive ? Theme.green : Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                    // Boot Enabled Badge
                                    Rectangle {
                                        visible: root.sshServiceEnabled
                                        implicitWidth: bootText.implicitWidth + 10
                                        height: 18
                                        radius: 4
                                        color: Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.08)
                                        border.color: Theme.red
                                        border.width: 0.5

                                        Text {
                                            id: bootText

                                            anchors.centerIn: parent
                                            text: "BOOT"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                Text {
                                    text: "Provides encrypted communication sessions over non-secure networks."
                                    font.pixelSize: 10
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

                        // Switches and Port Layout
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 24

                            // Service State Controls
                            ColumnLayout {
                                spacing: 12
                                Layout.preferredWidth: 200

                                // Toggle Active State
                                RowLayout {
                                    spacing: 12

                                    Rectangle {
                                        width: 40
                                        height: 22
                                        radius: 11
                                        color: root.sshServiceActive ? Theme.redBg : Theme.bgTertiary
                                        border.color: root.sshServiceActive ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.sshServiceActive ? 20 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 18
                                            height: 18
                                            radius: 9
                                            color: root.sshServiceActive ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: root.toggleSshService(!root.sshServiceActive, root.sshServiceEnabled)
                                        }

                                    }

                                    Text {
                                        text: "Service Active"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Toggle Boot State
                                RowLayout {
                                    spacing: 12

                                    Rectangle {
                                        width: 40
                                        height: 22
                                        radius: 11
                                        color: root.sshServiceEnabled ? Theme.redBg : Theme.bgTertiary
                                        border.color: root.sshServiceEnabled ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.sshServiceEnabled ? 20 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 18
                                            height: 18
                                            radius: 9
                                            color: root.sshServiceEnabled ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: root.toggleSshService(root.sshServiceActive, !root.sshServiceEnabled)
                                        }

                                    }

                                    Text {
                                        text: "Start on Boot"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            // Port Input
                            ColumnLayout {
                                spacing: 4
                                Layout.fillWidth: true

                                Text {
                                    text: "Listener Port"
                                    font.pixelSize: 9
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    font.bold: true
                                }

                                RowLayout {
                                    spacing: 10

                                    Rectangle {
                                        width: 80
                                        height: 32
                                        radius: 6
                                        color: Theme.bgTertiary
                                        border.color: portInput.activeFocus ? Theme.red : Theme.border
                                        border.width: 1

                                        TextInput {
                                            id: portInput

                                            anchors.fill: parent
                                            anchors.margins: 6
                                            text: root.sshPort.toString()
                                            font.pixelSize: 12
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                            verticalAlignment: TextInput.AlignVCenter
                                            horizontalAlignment: TextInput.AlignHCenter
                                            onTextChanged: {
                                                if (text !== "") {
                                                    let p = parseInt(text);
                                                    if (p >= 1 && p <= 65535)
                                                        root.sshPort = p;

                                                }
                                            }

                                            validator: IntValidator {
                                                bottom: 1
                                                top: 65535
                                            }

                                        }

                                    }

                                    Text {
                                        text: "Default port is 22. High ports are recommended to prevent scan attacks."
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                        wrapMode: Text.WordWrap
                                    }

                                }

                            }

                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Theme.border
                        }

                        // Authentication Overrides
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Text {
                                text: "AUTHENTICATION OVERRIDES"
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                font.letterSpacing: 0.5
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 20

                                // Password Auth Switch
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 52
                                    radius: 8
                                    color: Theme.bgTertiary
                                    border.color: Theme.border
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12

                                        ColumnLayout {
                                            spacing: 2
                                            Layout.fillWidth: true

                                            Text {
                                                text: "Password Authentication"
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                            Text {
                                                text: "Allow connecting using system user passwords."
                                                font.pixelSize: 8
                                                color: Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                        Rectangle {
                                            width: 40
                                            height: 22
                                            radius: 11
                                            color: root.passwordAuth ? Theme.redBg : Theme.bgSecondary
                                            border.color: root.passwordAuth ? Theme.red : Theme.border
                                            border.width: 1

                                            Rectangle {
                                                x: root.passwordAuth ? 20 : 2
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 18
                                                height: 18
                                                radius: 9
                                                color: root.passwordAuth ? Theme.red : Theme.fgDark

                                                Behavior on x {
                                                    NumberAnimation {
                                                        duration: 150
                                                    }

                                                }

                                            }

                                            TapHandler {
                                                onTapped: root.passwordAuth = !root.passwordAuth
                                            }

                                        }

                                    }

                                }

                                // Pubkey Auth Switch
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 52
                                    radius: 8
                                    color: Theme.bgTertiary
                                    border.color: Theme.border
                                    border.width: 1

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12

                                        ColumnLayout {
                                            spacing: 2
                                            Layout.fillWidth: true

                                            Text {
                                                text: "Public Key Authentication"
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                            Text {
                                                text: "Allow highly secure cryptographic key file entry."
                                                font.pixelSize: 8
                                                color: Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                        Rectangle {
                                            width: 40
                                            height: 22
                                            radius: 11
                                            color: root.pubkeyAuth ? Theme.redBg : Theme.bgSecondary
                                            border.color: root.pubkeyAuth ? Theme.red : Theme.border
                                            border.width: 1

                                            Rectangle {
                                                x: root.pubkeyAuth ? 20 : 2
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: 18
                                                height: 18
                                                radius: 9
                                                color: root.pubkeyAuth ? Theme.red : Theme.fgDark

                                                Behavior on x {
                                                    NumberAnimation {
                                                        duration: 150
                                                    }

                                                }

                                            }

                                            TapHandler {
                                                onTapped: root.pubkeyAuth = !root.pubkeyAuth
                                            }

                                        }

                                    }

                                }

                            }

                        }

                        // Save Configuration Action Bar
                        RowLayout {
                            visible: root.sshConfigModified
                            Layout.fillWidth: true
                            Layout.topMargin: 4

                            Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                radius: 8
                                color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.08)
                                border.color: Theme.yellow
                                border.width: 0.5

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 8

                                    Text {
                                        text: "󰀪"
                                        font.pixelSize: 10
                                        color: Theme.yellow
                                    }

                                    Text {
                                        text: "You have unsaved changes. Apply them to update the SSH Daemon override configs."
                                        font.pixelSize: 9
                                        color: Theme.yellow
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                    }

                                }

                            }

                            Rectangle {
                                width: 150
                                height: 36
                                radius: 8
                                color: saveHover.hovered ? Theme.red : Theme.redBg
                                border.color: Theme.red
                                border.width: 1
                                enabled: root.actionInProgress === ""

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: "󰦛"
                                        font.pixelSize: 11
                                        color: Theme.fg
                                    }

                                    Text {
                                        text: "Save & Restart"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                HoverHandler {
                                    id: saveHover
                                }

                                TapHandler {
                                    onTapped: root.saveSshConfig()
                                }

                            }

                        }

                    }

                }

            }

            // SECTION 2: Wayland Screen Sharing (VNC / RDP)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "WAYLAND SCREEN SHARING"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fgDark
                    font.family: Theme.fontFamily
                    font.letterSpacing: 1
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    // VNC Screen Sharing (WayVNC) Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 180
                        radius: 12
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            RowLayout {
                                spacing: 10
                                Layout.fillWidth: true

                                Rectangle {
                                    width: 32
                                    height: 32
                                    radius: 6
                                    color: root.wayvncActive ? Theme.redBg : Theme.bgTertiary
                                    border.color: root.wayvncActive ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰢹"
                                        font.pixelSize: 16
                                        color: root.wayvncActive ? Theme.red : Theme.fgMuted
                                    }

                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: "VNC Screen Sharing"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "WayVNC protocol on port 5900"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            Text {
                                text: "Allows clients to view and control the active Wayland graphical desktop environment."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                Layout.fillHeight: true
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Theme.border
                            }

                            RowLayout {
                                Layout.fillWidth: true

                                // Active Toggle
                                RowLayout {
                                    spacing: 6
                                    Layout.fillWidth: true

                                    Rectangle {
                                        width: 34
                                        height: 18
                                        radius: 9
                                        color: root.wayvncActive ? Theme.redBg : Theme.bgTertiary
                                        border.color: root.wayvncActive ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.wayvncActive ? 18 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: root.wayvncActive ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: root.toggleWayVnc(!root.wayvncActive, root.wayvncEnabled)
                                        }

                                    }

                                    Text {
                                        text: "Share Screen"
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Boot Enabled Toggle
                                RowLayout {
                                    spacing: 6

                                    Rectangle {
                                        width: 34
                                        height: 18
                                        radius: 9
                                        color: root.wayvncEnabled ? Theme.redBg : Theme.bgTertiary
                                        border.color: root.wayvncEnabled ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.wayvncEnabled ? 18 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: root.wayvncEnabled ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: root.toggleWayVnc(root.wayvncActive, !root.wayvncEnabled)
                                        }

                                    }

                                    Text {
                                        text: "Boot"
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                    }

                    // RDP Screen Sharing (Plasma KRDP) Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: 180
                        radius: 12
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            RowLayout {
                                spacing: 10
                                Layout.fillWidth: true

                                Rectangle {
                                    width: 32
                                    height: 32
                                    radius: 6
                                    color: root.rdpActive ? Theme.redBg : Theme.bgTertiary
                                    border.color: root.rdpActive ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰒍"
                                        font.pixelSize: 16
                                        color: root.rdpActive ? Theme.red : Theme.fgMuted
                                    }

                                }

                                ColumnLayout {
                                    spacing: 1
                                    Layout.fillWidth: true

                                    Text {
                                        text: "RDP Screen Sharing"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "Plasma KRDP Protocol on port 3389"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            Text {
                                text: "Provides secure graphical desktop access utilizing native Remote Desktop Protocol (RDP) modules."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                                Layout.fillHeight: true
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Theme.border
                            }

                            RowLayout {
                                Layout.fillWidth: true

                                // Active Toggle
                                RowLayout {
                                    spacing: 6
                                    Layout.fillWidth: true

                                    Rectangle {
                                        width: 34
                                        height: 18
                                        radius: 9
                                        color: root.rdpActive ? Theme.redBg : Theme.bgTertiary
                                        border.color: root.rdpActive ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.rdpActive ? 18 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: root.rdpActive ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: root.toggleRdp(!root.rdpActive, root.rdpEnabled)
                                        }

                                    }

                                    Text {
                                        text: "Share Screen"
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Boot Enabled Toggle
                                RowLayout {
                                    spacing: 6

                                    Rectangle {
                                        width: 34
                                        height: 18
                                        radius: 9
                                        color: root.rdpEnabled ? Theme.redBg : Theme.bgTertiary
                                        border.color: root.rdpEnabled ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: root.rdpEnabled ? 18 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: root.rdpEnabled ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: root.toggleRdp(root.rdpActive, !root.rdpEnabled)
                                        }

                                    }

                                    Text {
                                        text: "Boot"
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                        }

                    }

                }

            }

            // SECTION 3: Active Connected Sessions
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "ACTIVE REMOTE SESSIONS"
                    font.pixelSize: 10
                    font.bold: true
                    color: Theme.fgDark
                    font.family: Theme.fontFamily
                    font.letterSpacing: 1
                }

                // Table Header when list has items
                RowLayout {
                    visible: sessionsModel.count > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    spacing: 12

                    Text {
                        text: "PROTOCOL"
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 80
                    }

                    Text {
                        text: "USER / LOGIN"
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "CONNECTED CLIENT IP"
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 150
                    }

                    Text {
                        text: "DURATION"
                        font.pixelSize: 8
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 100
                        horizontalAlignment: Text.AlignRight
                    }

                }

                Rectangle {
                    visible: sessionsModel.count > 0
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // Sessions List
                Repeater {
                    model: sessionsModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 48
                        radius: 8
                        color: index % 2 === 0 ? Theme.bgSecondary : "transparent"
                        border.color: Theme.border
                        border.width: index % 2 === 0 ? 1 : 0

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            // Protocol Badge
                            Rectangle {
                                Layout.preferredWidth: 70
                                height: 22
                                radius: 4
                                color: model.protocol === "SSH" ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.1) : Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.1)
                                border.color: model.protocol === "SSH" ? Theme.red : Theme.green
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 4

                                    Text {
                                        text: model.protocol === "SSH" ? "󰠞" : (model.protocol === "VNC" ? "󰢹" : "󰒍")
                                        font.pixelSize: 10
                                        color: model.protocol === "SSH" ? Theme.red : Theme.green
                                    }

                                    Text {
                                        text: model.protocol
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: model.protocol === "SSH" ? Theme.red : Theme.green
                                        font.family: Theme.fontFamily
                                    }

                                }

                            }

                            // User and Login Time
                            ColumnLayout {
                                spacing: 1
                                Layout.fillWidth: true

                                Text {
                                    text: model.user
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "Logged in: " + model.login_time
                                    font.pixelSize: 8
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            // Client IP Address
                            Text {
                                text: model.ip
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 150
                            }

                            // Duration Badge
                            Rectangle {
                                Layout.preferredWidth: 90
                                height: 22
                                radius: 4
                                color: Theme.bgTertiary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: model.duration
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                }

                // Empty State when no sessions exist
                Rectangle {
                    visible: sessionsModel.count === 0
                    Layout.fillWidth: true
                    height: 100
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰦛"
                            font.pixelSize: 24
                            color: Theme.fgDark
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No Active Remote Connections"
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Remote SSH clients or graphic screen sharing connections will show here."
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                    }

                }

            }

            Item {
                height: 40
            }

        }

    }

    // --- Elegant Notification Toast Dialog ---
    Rectangle {
        id: toast

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.showStatusToast ? 24 : -60
        width: Math.min(parent.width - 48, 420)
        height: 48
        radius: 8
        color: root.toastType === "success" ? "#122a12" : (root.toastType === "error" ? "#381212" : "#1a1a1a")
        border.color: root.toastType === "success" ? Theme.green : (root.toastType === "error" ? Theme.red : Theme.border)
        border.width: 1
        clip: true
        z: 50

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Text {
                text: root.toastType === "success" ? "󰗡" : (root.toastType === "error" ? "󰀨" : "󰋼")
                font.pixelSize: 16
                color: root.toastType === "success" ? Theme.green : (root.toastType === "error" ? Theme.red : Theme.fg)
            }

            Text {
                text: root.statusMessage
                font.pixelSize: 10
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            Text {
                text: "✕"
                font.pixelSize: 10
                color: Theme.fgMuted
                font.family: Theme.fontFamily

                TapHandler {
                    onTapped: root.showStatusToast = false
                }

            }

        }

        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutCubic
            }

        }

    }

    Timer {
        id: toastTimer

        interval: 4000
        running: false
        repeat: false
        onTriggered: root.showStatusToast = false
    }

    // --- Loading overlay ---
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        visible: root.loading
        opacity: root.loading ? 1 : 0

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 12

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "󰚔"
                font.pixelSize: 32
                color: Theme.red

                RotationAnimation on rotation {
                    running: root.loading
                    loops: Animation.Infinite
                    from: 0
                    to: 360
                    duration: 1000
                }

            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Polling System SSH & Share Configurations..."
                font.pixelSize: 11
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: 150
            }

        }

    }

    // Smooth Scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
