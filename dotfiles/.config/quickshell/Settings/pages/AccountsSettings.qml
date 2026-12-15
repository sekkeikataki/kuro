import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // Smooth Scrollbar with coordinate-mapping drag physics

    id: root

    property string username: ""
    property string fullName: ""
    property string homeDir: ""
    property string defaultShell: ""
    property string userId: ""
    property bool hasWheel: false
    property bool polkitRunning: false
    property bool hasCustomAvatar: false
    property int avatarCacheBuster: 0
    property string avatarPath: ""

    function runPhotoUpdate(filePath) {
        photoUpdater.running = false;
        photoUpdater.command = ["sh", "-c", "mkdir -p ~/.config/quickshell && " + "cp -f \"" + filePath + "\" ~/.face.icon && " + "cp -f ~/.face.icon ~/.face && " + "dbus-send --system --dest=org.freedesktop.Accounts --type=method_call " + "/org/freedesktop/Accounts/User" + root.userId + " " + "org.freedesktop.Accounts.User.SetIconFile string:\"" + root.homeDir + "/.face.icon\" || true"];
        photoUpdater.running = true;
    }

    function runAction(cmd) {
        accountAction.running = false;
        accountAction.command = cmd;
        accountAction.running = true;
    }

    function queryState() {
        loadUserInfo.running = false;
        loadUserInfo.running = true;
        loadGroups.running = false;
        loadGroups.running = true;
        loadPolkit.running = false;
        loadPolkit.running = true;
        loadSessions.running = false;
        loadSessions.running = true;
    }

    ListModel {
        id: groupsModel
    }

    ListModel {
        id: sessionsModel
    }

    // Check if user has an active face icon
    Process {
        id: checkAvatar

        command: ["sh", "-c", "if [ -f ~/.face.icon ]; then echo 'yes'; else echo 'no'; fi"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.hasCustomAvatar = (text.trim() === "yes");
                if (root.hasCustomAvatar)
                    root.avatarPath = "file://" + root.homeDir + "/.face.icon?cb=" + root.avatarCacheBuster;

            }
        }

    }

    // Zenity GTK File Selector (Runs detached & asynchronously)
    Process {
        id: photoChooser

        command: ["/usr/bin/zenity", "--file-selection", "--title=Select Profile Photo", "--file-filter=Images (png, jpg, jpeg, webp) | *.png *.jpg *.jpeg *.webp"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let selectedPath = text.trim();
                if (selectedPath !== "")
                    root.runPhotoUpdate(selectedPath);

            }
        }

    }

    // Photo updates & shell script copy
    Process {
        id: photoUpdater

        stdout: StdioCollector {
            onStreamFinished: {
                root.avatarCacheBuster += 1;
                root.hasCustomAvatar = true;
                root.avatarPath = "file://" + root.homeDir + "/.face.icon?cb=" + root.avatarCacheBuster;
            }
        }

    }

    // ── Action process (for chsh) ──
    Process {
        id: accountAction

        stdout: StdioCollector {
            onStreamFinished: {
                refreshTimer.running = true;
            }
        }

    }

    Timer {
        id: refreshTimer

        interval: 400
        running: false
        repeat: false
        onTriggered: queryState()
    }

    // ── Load user info as JSON ──
    Process {
        id: loadUserInfo

        command: ["sh", "-c", "printf '{\"user\":\"%s\",\"full\":\"%s\",\"home\":\"%s\",\"shell\":\"%s\",\"uid\":\"%s\"}' " + "\"$(whoami)\" " + "\"$(getent passwd $(whoami) | cut -d: -f5 | cut -d, -f1)\" " + "\"$HOME\" " + "\"$(getent passwd $(whoami) | cut -d: -f7)\" " + "\"$(id -u)\""]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse(text);
                    root.username = d.user;
                    root.fullName = d.full || d.user;
                    root.homeDir = d.home;
                    root.defaultShell = d.shell;
                    root.userId = d.uid;
                    checkAvatar.running = false;
                    checkAvatar.running = true;
                } catch (e) {
                    console.log("AccountsSettings user info parse error: " + e);
                }
            }
        }

    }

    // ── Load groups ──
    Process {
        id: loadGroups

        command: ["groups"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                groupsModel.clear();
                root.hasWheel = false;
                let groups = text.trim().split(/\s+/);
                groups.forEach((g) => {
                    if (g === "")
                        return ;

                    let priv = (g === "wheel" || g === "sudo");
                    if (priv)
                        root.hasWheel = true;

                    groupsModel.append({
                        "name": g,
                        "privileged": priv
                    });
                });
            }
        }

    }

    // ── Check polkit agent ──
    Process {
        id: loadPolkit

        command: ["sh", "-c", "pgrep -f polkit > /dev/null 2>&1 && echo running || echo stopped"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                root.polkitRunning = text.trim() === "running";
            }
        }

    }

    // ── Load active sessions ──
    Process {
        id: loadSessions

        command: ["loginctl", "list-sessions", "--no-legend"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                sessionsModel.clear();
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let parts = line.trim().split(/\s+/);
                    if (parts.length >= 3)
                        sessionsModel.append({
                            "sid": parts[0],
                            "suser": parts[1],
                            "seat": parts[2] || "-",
                            "state": parts.length >= 4 ? parts[3] : "-"
                        });

                });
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

            Text {
                text: "User Accounts"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // ═══════════════════════════════════════════
            // 1. USER PROFILE CARD
            // ═══════════════════════════════════════════
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: profileCardCol.implicitHeight + 32
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: profileCardCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 16

                    // Top row: avatar + name block
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 16

                        // Premium Avatar Upload Component
                        Rectangle {
                            id: avatarContainer

                            width: 68
                            height: 68
                            radius: 34
                            color: Theme.redBg
                            clip: true
                            border.color: avatarHover.hovered ? Theme.red : Theme.border
                            border.width: 1

                            // 1. Placeholder User Icon / Initials
                            Text {
                                visible: !root.hasCustomAvatar
                                anchors.centerIn: parent
                                text: root.fullName ? root.fullName.charAt(0).toUpperCase() : "U"
                                font.pixelSize: 26
                                font.bold: true
                                color: Theme.red
                                font.family: Theme.fontFamily
                            }

                            // 2. Custom Avatar Image
                            Image {
                                visible: root.hasCustomAvatar
                                anchors.fill: parent
                                source: root.avatarPath
                                fillMode: Image.PreserveAspectCrop
                                cache: false
                            }

                            // 3. Cyber Glassmorphic Hover Editor Overlay
                            Rectangle {
                                id: hoverOverlay

                                anchors.fill: parent
                                color: "#000000"
                                opacity: avatarHover.hovered || photoChooser.running ? 0.65 : 0

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: 2

                                    // Pulse spinner if zenity file selection is active
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: photoChooser.running ? "󰚔" : "󰏫"
                                        font.pixelSize: 18
                                        color: "white"

                                        // Infinite spinning if running
                                        RotationAnimation on rotation {
                                            running: photoChooser.running
                                            loops: Animation.Infinite
                                            from: 0
                                            to: 360
                                            duration: 1000
                                        }

                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: photoChooser.running ? "Picking..." : "Edit"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "white"
                                        font.family: Theme.fontFamily
                                    }

                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 180
                                    }

                                }

                            }

                            HoverHandler {
                                id: avatarHover
                            }

                            TapHandler {
                                onTapped: {
                                    if (!photoChooser.running)
                                        photoChooser.running = true;

                                }
                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: root.fullName ? root.fullName : "Loading..."
                                font.pixelSize: 18
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.username ? ("@" + root.username + "  •  UID " + root.userId) : ""
                                font.pixelSize: 11
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Detail rows
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        // Home Directory
                        RowLayout {
                            spacing: 10

                            Text {
                                text: "󰉋"
                                font.pixelSize: 15
                                color: Theme.red
                            }

                            ColumnLayout {
                                spacing: 1

                                Text {
                                    text: "Home Directory"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.homeDir ? root.homeDir : "~"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Default Shell
                        RowLayout {
                            spacing: 10

                            Text {
                                text: ""
                                font.pixelSize: 15
                                color: Theme.red
                            }

                            ColumnLayout {
                                spacing: 1

                                Text {
                                    text: "Default Shell"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.defaultShell ? root.defaultShell : "/bin/bash"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // User ID
                        RowLayout {
                            spacing: 10

                            Text {
                                text: "󰀄"
                                font.pixelSize: 15
                                color: Theme.red
                            }

                            ColumnLayout {
                                spacing: 1

                                Text {
                                    text: "User ID"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.userId ? root.userId : "1000"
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

            // ═══════════════════════════════════════════
            // 2. GROUP MEMBERSHIPS
            // ═══════════════════════════════════════════
            Text {
                text: "Group Memberships"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: groupFlowCol.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: groupFlowCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 10

                    Text {
                        text: "Member of " + groupsModel.count + " groups"
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: groupsModel

                            delegate: Rectangle {
                                implicitWidth: groupPillText.implicitWidth + 18
                                height: 24
                                radius: 12
                                color: model.privileged ? Theme.redBg : Theme.bgSecondary
                                border.color: model.privileged ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    id: groupPillText

                                    anchors.centerIn: parent
                                    text: model.name
                                    font.pixelSize: 10
                                    font.bold: model.privileged
                                    color: model.privileged ? Theme.red : Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                    }

                }

            }

            // ═══════════════════════════════════════════
            // 3. PRIVILEGE STATUS CARD
            // ═══════════════════════════════════════════
            Text {
                text: "Privilege Status"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 110
                radius: 10
                color: Theme.bgTertiary
                border.color: root.hasWheel ? Theme.green : Theme.red
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Privilege icon
                    Rectangle {
                        width: 50
                        height: 50
                        radius: 25
                        color: root.hasWheel ? "#153315" : "#3b1a1a"

                        Text {
                            anchors.centerIn: parent
                            text: root.hasWheel ? "󰒃" : "󰒄"
                            font.pixelSize: 22
                            color: root.hasWheel ? Theme.green : Theme.red
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "Superuser Access (sudo / wheel)"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: root.hasWheel ? "GRANTED — User is a member of the wheel group" : "DENIED — User is not in wheel or sudo group"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.hasWheel ? Theme.green : Theme.red
                            font.family: Theme.fontFamily
                        }

                        RowLayout {
                            spacing: 6

                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: root.polkitRunning ? Theme.green : Theme.fgDark
                            }

                            Text {
                                text: root.polkitRunning ? "Polkit authentication agent active" : "No polkit agent detected"
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // ═══════════════════════════════════════════
            // 4. ACTIVE SESSIONS
            // ═══════════════════════════════════════════
            Text {
                text: "Active Login Sessions"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: sessionsInnerCol.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: sessionsInnerCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 8

                    // Table header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: "SESSION"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 80
                        }

                        Text {
                            text: "USER"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 120
                        }

                        Text {
                            text: "SEAT"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.preferredWidth: 100
                        }

                        Text {
                            text: "STATE"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }

                    }

                    // Divider
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Theme.border
                    }

                    // Session rows
                    Repeater {
                        model: sessionsModel

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 32
                            radius: 6
                            color: index % 2 === 0 ? Theme.bgSecondary : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6
                                spacing: 0

                                Text {
                                    text: model.sid
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 80
                                }

                                Text {
                                    text: model.suser
                                    font.pixelSize: 10
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 120
                                }

                                Text {
                                    text: model.seat
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 100
                                }

                                // State badge
                                Rectangle {
                                    implicitWidth: stateBadgeText.implicitWidth + 14
                                    height: 18
                                    radius: 9
                                    color: model.state === "active" ? "#153315" : Theme.bgSecondary
                                    border.color: model.state === "active" ? Theme.green : Theme.border
                                    border.width: 1

                                    Text {
                                        id: stateBadgeText

                                        anchors.centerIn: parent
                                        text: model.state
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: model.state === "active" ? Theme.green : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                Item {
                                    Layout.fillWidth: true
                                }

                            }

                        }

                    }

                    // Empty state
                    Text {
                        visible: sessionsModel.count === 0
                        text: "No active sessions found."
                        font.pixelSize: 9
                        font.italic: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                }

            }

            // ═══════════════════════════════════════════
            // 5. CHANGE DEFAULT SHELL
            // ═══════════════════════════════════════════
            Text {
                text: "Change Default Shell"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: shellCol.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: shellCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 12

                    Text {
                        text: "Select a shell to set as your default login shell"
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        // /bin/bash
                        Rectangle {
                            Layout.fillWidth: true
                            height: 60
                            radius: 8
                            color: root.defaultShell === "/bin/bash" ? Theme.redBg : Theme.bgSecondary
                            border.color: root.defaultShell === "/bin/bash" ? Theme.red : Theme.border
                            border.width: root.defaultShell === "/bin/bash" ? 2 : 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    text: ""
                                    font.pixelSize: 18
                                    color: root.defaultShell === "/bin/bash" ? Theme.red : Theme.fgMuted
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Text {
                                    text: "Bash"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.defaultShell === "/bin/bash" ? Theme.fg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.alignment: Qt.AlignHCenter
                                }

                            }

                            TapHandler {
                                onTapped: {
                                    if (root.defaultShell !== "/bin/bash")
                                        root.runAction(["chsh", "-s", "/bin/bash"]);

                                }
                            }

                        }

                        // /bin/zsh
                        Rectangle {
                            property bool isActive: root.defaultShell === "/bin/zsh" || root.defaultShell === "/usr/bin/zsh"

                            Layout.fillWidth: true
                            height: 60
                            radius: 8
                            color: root.defaultShell === "/bin/zsh" || root.defaultShell === "/usr/bin/zsh" ? Theme.redBg : Theme.bgSecondary
                            border.color: root.defaultShell === "/bin/zsh" || root.defaultShell === "/usr/bin/zsh" ? Theme.red : Theme.border
                            border.width: root.defaultShell === "/bin/zsh" || root.defaultShell === "/usr/bin/zsh" ? 2 : 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    text: ""
                                    font.pixelSize: 18
                                    color: parent.parent.isActive ? Theme.red : Theme.fgMuted
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Text {
                                    text: "Zsh"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: parent.parent.isActive ? Theme.fg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.alignment: Qt.AlignHCenter
                                }

                            }

                            TapHandler {
                                onTapped: {
                                    if (!parent.isActive)
                                        root.runAction(["chsh", "-s", "/bin/zsh"]);

                                }
                            }

                        }

                        // /bin/fish
                        Rectangle {
                            property bool isActive: root.defaultShell === "/bin/fish" || root.defaultShell === "/usr/bin/fish"

                            Layout.fillWidth: true
                            height: 60
                            radius: 8
                            color: root.defaultShell === "/bin/fish" || root.defaultShell === "/usr/bin/fish" ? Theme.redBg : Theme.bgSecondary
                            border.color: root.defaultShell === "/bin/fish" || root.defaultShell === "/usr/bin/fish" ? Theme.red : Theme.border
                            border.width: root.defaultShell === "/bin/fish" || root.defaultShell === "/usr/bin/fish" ? 2 : 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                Text {
                                    text: "󰈺"
                                    font.pixelSize: 18
                                    color: parent.parent.isActive ? Theme.red : Theme.fgMuted
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Text {
                                    text: "Fish"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: parent.parent.isActive ? Theme.fg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.alignment: Qt.AlignHCenter
                                }

                            }

                            TapHandler {
                                onTapped: {
                                    if (!parent.isActive)
                                        root.runAction(["chsh", "-s", "/usr/bin/fish"]);

                                }
                            }

                        }

                    }

                    // Current shell indicator
                    RowLayout {
                        spacing: 6

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: Theme.green
                        }

                        Text {
                            text: "Current shell: " + (root.defaultShell ? root.defaultShell : "detecting...")
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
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
        target: pageFlickable
        topMargin: 80
    }

}
