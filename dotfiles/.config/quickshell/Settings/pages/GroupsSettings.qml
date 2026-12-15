import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    property string username: "sekkei"
    property bool loading: true
    property bool restartRequired: false
    property string actionInProgress: ""
    property string statusMessage: ""
    property string toastType: "info"
    property bool showStatusToast: false

    function getGroupDescription(name) {
        switch (name) {
        case "wheel":
            return "Superuser / Administrator privileges (sudo, pkexec)";
        case "docker":
            return "Access to the Docker daemon and containers without sudo";
        case "libvirt":
            return "Manage virtual machine configurations and domains";
        case "kvm":
            return "Hardware acceleration for Kernel-based Virtual Machines";
        case "audio":
            return "Direct access to audio input/output devices";
        case "video":
            return "Direct access to video capture hardware and webcams";
        case "input":
            return "Direct access to input devices (keyboards, mice, gamepads)";
        case "wireshark":
            return "Run packet captures without root privileges";
        case "uinput":
            return "Creation of user-level virtual input devices";
        case "network":
            return "Access to advanced network configuration tools";
        case "systemd-journal":
            return "Read system logs without root permissions";
        default:
            return "System control group";
        }
    }

    function getGroupIcon(name) {
        switch (name) {
        case "wheel":
            return "󰀄";
        case "docker":
            return "󰡨";
        case "libvirt":
            return "󰢹";
        case "kvm":
            return "󰍛";
        case "audio":
            return "󰓃";
        case "video":
            return "󰕧";
        case "input":
            return "󰌌";
        case "wireshark":
            return "󰛵";
        case "uinput":
            return "󰌌";
        case "network":
            return "󰖩";
        case "systemd-journal":
            return "󰓙";
        default:
            return "󰒓";
        }
    }

    ListModel {
        id: groupsModel
    }

    // Startup process to fetch actual username
    Process {
        id: loadUsername

        command: ["whoami"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                let u = text.trim();
                if (u !== "")
                    root.username = u;

                // Once username is fetched, query group status
                queryGroups.running = false;
                queryGroups.running = true;
            }
        }

    }

    // Python process to query group databases and session state
    Process {
        id: queryGroups

        command: ["python3", "-c", "import grp, json, subprocess, os; u = os.getenv('USER') or '" + root.username + "'; sess_groups = subprocess.check_output(['id', '-Gn']).decode().strip().split(); print(json.dumps([{ 'name': g, 'active': u in grp.getgrnam(g).gr_mem, 'session_active': g in sess_groups, 'restart_required': (u in grp.getgrnam(g).gr_mem) and (g not in sess_groups), 'members': ', '.join(grp.getgrnam(g).gr_mem) } for g in ['wheel', 'docker', 'libvirt', 'audio', 'video', 'input', 'wireshark', 'kvm', 'network', 'systemd-journal', 'uinput'] if g in [x.gr_name for x in grp.getgrall()]]))"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                groupsModel.clear();
                root.restartRequired = false;
                try {
                    let list = JSON.parse(text.trim());
                    list.forEach((item) => {
                        groupsModel.append(item);
                        if (item.restart_required)
                            root.restartRequired = true;

                    });
                } catch (e) {
                    console.log("Error parsing groups json: " + e);
                }
                root.loading = false;
            }
        }

    }

    // Group update executor using update_groups.py via pkexec
    Process {
        id: runGroupUpdate

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.actionInProgress = "";
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success) {
                        root.statusMessage = "Group membership successfully updated.";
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
                // Refresh list to update states
                queryGroups.running = false;
                queryGroups.running = true;
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    root.actionInProgress = "";
                    root.statusMessage = "Authorization failed or process error: " + text.trim();
                    root.toastType = "error";
                    root.showStatusToast = true;
                    toastTimer.restart();
                    // Refresh in case changes were partially made or cancelled
                    queryGroups.running = false;
                    queryGroups.running = true;
                }
            }
        }

    }

    Flickable {
        id: pageFlickable

        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 40
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol

            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 20

            // Header Section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 2

                    Text {
                        text: "User Groups & Permissions"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Manage user accounts access to hardware, virtualization containers, and administrative roles."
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
                    height: 28
                    width: 90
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
                        onTapped: {
                            root.loading = true;
                            queryGroups.running = false;
                            queryGroups.running = true;
                        }
                    }

                }

            }

            // Elegant Session Warning Banner
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: warningLayout.implicitHeight + 24
                radius: 10
                color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.08)
                border.color: Theme.yellow
                border.width: 1
                visible: root.restartRequired

                RowLayout {
                    id: warningLayout

                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    // Warning icon
                    Rectangle {
                        width: 32
                        height: 32
                        radius: 16
                        color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.15)

                        Text {
                            anchors.centerIn: parent
                            text: "󰀪"
                            font.pixelSize: 16
                            color: Theme.yellow
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Session Restart Required"
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.yellow
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "You have modified group memberships for groups marked with the yellow warning badge. You must log out and log back in, or restart active terminals and system sessions for these permissions to take effect."
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }

                    }

                }

            }

            // Group Memberships Roster
            Text {
                text: "System Control Groups"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // ListView of Groups
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: groupsModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 72
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: cardHover.hovered ? Theme.red : Theme.border
                        border.width: 1

                        HoverHandler {
                            id: cardHover
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            // Leftside group icon circle
                            Rectangle {
                                width: 40
                                height: 40
                                radius: 8
                                color: model.active ? Theme.redBg : Theme.bgSecondary
                                border.color: model.active ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: root.getGroupIcon(model.name)
                                    font.pixelSize: 18
                                    color: model.active ? Theme.red : Theme.fgMuted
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

                            // Group details
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.name
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    // Restart badge
                                    Rectangle {
                                        visible: model.restart_required
                                        height: 16
                                        implicitWidth: restartBadgeText.implicitWidth + 10
                                        radius: 4
                                        color: Qt.rgba(Theme.yellow.r, Theme.yellow.g, Theme.yellow.b, 0.1)
                                        border.color: Theme.yellow
                                        border.width: 0.5

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 3

                                            Text {
                                                text: "󰀪"
                                                font.pixelSize: 8
                                                color: Theme.yellow
                                            }

                                            Text {
                                                id: restartBadgeText

                                                text: "Restart Required"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: Theme.yellow
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                    }

                                }

                                Text {
                                    text: root.getGroupDescription(model.name)
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: model.members ? ("Members: " + model.members) : "No members"
                                    font.pixelSize: 8
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                            }

                            // Toggle Switch
                            Rectangle {
                                id: toggleSwitch

                                Layout.alignment: Qt.AlignVCenter
                                width: 44
                                height: 24
                                radius: 12
                                color: model.active ? Theme.redBg : Theme.bgSecondary
                                border.color: switchHover.hovered ? Theme.red : (model.active ? Theme.red : Theme.border)
                                border.width: 1

                                Rectangle {
                                    id: handle

                                    x: model.active ? 22 : 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: model.active ? Theme.red : Theme.fgDark

                                    // Spinning loader inside handle if this group is being modified
                                    Text {
                                        anchors.centerIn: parent
                                        visible: root.actionInProgress === model.name
                                        text: "󰚔"
                                        font.pixelSize: 11
                                        color: "white"

                                        RotationAnimation on rotation {
                                            running: root.actionInProgress === model.name
                                            loops: Animation.Infinite
                                            from: 0
                                            to: 360
                                            duration: 1000
                                        }

                                    }

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: 150
                                        }

                                    }

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 150
                                        }

                                    }

                                }

                                HoverHandler {
                                    id: switchHover
                                }

                                TapHandler {
                                    enabled: root.actionInProgress === ""
                                    onTapped: {
                                        root.actionInProgress = model.name;
                                        let nextAction = model.active ? "remove" : "add";
                                        runGroupUpdate.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_groups.py", "--user", root.username, "--group", model.name, "--action", nextAction];
                                        runGroupUpdate.running = true;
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

                        Behavior on border.color {
                            ColorAnimation {
                                duration: 150
                            }

                        }

                    }

                }

            }

            Item {
                height: 40
            }

        }

    }

    // Beautiful Slide-in Notification Toast
    Rectangle {
        id: toast

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.showStatusToast ? 24 : -60
        width: Math.min(parent.width - 48, 400)
        height: 48
        radius: 8
        color: root.toastType === "success" ? "#122a12" : (root.toastType === "error" ? "#381212" : "#1a1a1a")
        border.color: root.toastType === "success" ? Theme.green : (root.toastType === "error" ? Theme.red : Theme.border)
        border.width: 1
        clip: true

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

    // Beautiful Shimmer/Loading screen overlay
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
                text: "Scanning System Group Databases..."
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
