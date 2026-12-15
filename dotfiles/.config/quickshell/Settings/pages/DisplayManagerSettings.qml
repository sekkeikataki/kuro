import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string activeDm: "unknown"
    property string activeSddmTheme: ""
    property bool autologinEnabled: false
    property string autologinUser: ""
    property string autologinSession: ""
    // Live visual state detected by python helper
    property string activeWallpaper: ""
    property string activeCursorTheme: ""
    property int activeCursorSize: 24
    // UI Feedback Banner
    property string statusMessage: ""
    property string statusType: "" // "success", "error", "info"

    function refreshData() {
        readDmProcess.running = false;
        readDmProcess.running = true;
    }

    function applyChanges() {
        let overrides = {
            "autologin": {
                "enabled": root.autologinEnabled,
                "user": root.autologinUser,
                "session": root.autologinSession
            }
        };
        if (root.activeDm === "sddm")
            overrides.sddm_theme = root.activeSddmTheme;

        root.statusType = "info";
        root.statusMessage = "Saving system authentication configuration...";
        saveDmProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_dm.py", "update", "--json", JSON.stringify(overrides)];
        saveDmProcess.running = false;
        saveDmProcess.running = true;
    }

    function syncVisuals() {
        let overrides = {
            "visuals_sync": true
        };
        root.statusType = "info";
        root.statusMessage = "Synchronizing active wallpaper & cursor to login interface...";
        saveDmProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_dm.py", "update", "--json", JSON.stringify(overrides)];
        saveDmProcess.running = false;
        saveDmProcess.running = true;
    }

    Component.onCompleted: {
        refreshData();
    }

    // --- Data Models ---
    ListModel {
        id: themesModel
    }

    ListModel {
        id: usersModel
    }

    ListModel {
        id: sessionsModel
    }

    // --- Process Executors ---
    Process {
        id: readDmProcess

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/update_dm.py", "read"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    root.activeDm = parsed.active_dm;
                    root.activeSddmTheme = parsed.active_sddm_theme;
                    root.autologinEnabled = parsed.autologin.enabled;
                    root.autologinUser = parsed.autologin.user;
                    root.autologinSession = parsed.autologin.session;
                    root.activeWallpaper = parsed.visuals.active_wallpaper.trim();
                    root.activeCursorTheme = parsed.visuals.active_cursor_theme;
                    root.activeCursorSize = parsed.visuals.active_cursor_size;
                    // Update models
                    themesModel.clear();
                    parsed.sddm_themes.forEach((item) => {
                        themesModel.append(item);
                    });
                    usersModel.clear();
                    parsed.users.forEach((item) => {
                        usersModel.append(item);
                    });
                    sessionsModel.clear();
                    parsed.sessions.forEach((item) => {
                        sessionsModel.append(item);
                    });
                } catch (e) {
                    console.log("Error parsing Display Manager reader JSON: " + e);
                }
            }
        }

    }

    Process {
        id: saveDmProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(text.trim());
                    if (parsed && parsed.success) {
                        root.statusType = "success";
                        root.statusMessage = "Display Manager configuration updated successfully!";
                        statusTimer.start();
                        root.refreshData();
                    } else {
                        root.statusType = "error";
                        root.statusMessage = parsed.error || "Update operation failed.";
                    }
                } catch (e) {
                    root.statusType = "error";
                    root.statusMessage = "Authentication failed or process was rejected.";
                }
            }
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

            // --- Header Section ---
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Login Screen & Display Manager"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Configure login service defaults, automatic login options, SDDM visual parameters, and wallpaper synchronizers."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Global Actions
                RowLayout {
                    spacing: 12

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
                            onTapped: root.refreshData()
                        }

                    }

                    Rectangle {
                        width: 140
                        height: 28
                        radius: 6
                        color: saveHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Apply All Changes"
                            font.pixelSize: 11
                            font.bold: true
                            color: saveHover.hovered ? Theme.bg : Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: saveHover
                        }

                        TapHandler {
                            onTapped: root.applyChanges()
                        }

                    }

                }

            }

            // --- Status Message Banner ---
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

            // --- Section 1: Display Manager Core ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "SYSTEM SERVICE STATUS"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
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
                        anchors.margins: 16
                        spacing: 12

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 8
                            color: Theme.redBg

                            Text {
                                anchors.centerIn: parent
                                text: "󰞔"
                                font.pixelSize: 20
                                color: Theme.red
                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                spacing: 8

                                Text {
                                    text: "Active Display Manager:"
                                    font.pixelSize: 12
                                    font.family: Theme.fontFamily
                                    color: Theme.fgMuted
                                }

                                Text {
                                    text: root.activeDm.toUpperCase()
                                    font.pixelSize: 12
                                    font.bold: true
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                }

                            }

                            Text {
                                text: "The graphical greeter providing authentication on boot."
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                        // Status Badge
                        Rectangle {
                            height: 20
                            radius: 4
                            implicitWidth: dmBadgeText.implicitWidth + 12
                            color: root.activeDm !== "unknown" ? "#0f2318" : "#2f2015"
                            border.color: root.activeDm !== "unknown" ? Theme.green : Theme.yellow
                            border.width: 1

                            Text {
                                id: dmBadgeText

                                anchors.centerIn: parent
                                text: root.activeDm !== "unknown" ? "ONLINE" : "UNKNOWN"
                                font.pixelSize: 9
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: root.activeDm !== "unknown" ? Theme.green : Theme.yellow
                            }

                        }

                    }

                }

            }

            // --- Section 2: Visual Synchronizer (SDDM Special Feature) ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 10
                visible: root.activeDm === "sddm"

                Text {
                    text: "LOGIN VISUAL SYNCHRONIZER"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 128
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.redBg
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 32
                                height: 32
                                radius: 6
                                color: Theme.redBg

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰹑"
                                    font.pixelSize: 16
                                    color: Theme.red
                                }

                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: "Synchronize System Wallpaper & Cursors"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "Synchronize user configurations securely across system folders for a seamless login layout."
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        // Parameters row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16

                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true

                                Text {
                                    text: "WALLPAPER PATH"
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.activeWallpaper.split("/").pop() || "None"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }

                            }

                            ColumnLayout {
                                spacing: 2
                                width: 140

                                Text {
                                    text: "CURSOR THEME"
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.activeCursorTheme || "Default"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                }

                            }

                            ColumnLayout {
                                spacing: 2
                                width: 60

                                Text {
                                    text: "CURSOR SIZE"
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.activeCursorSize + " px"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                width: 130
                                height: 32
                                radius: 6
                                color: syncHover.hovered ? Theme.red : Theme.redBg
                                border.color: Theme.red
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: "󰔎"
                                        font.pixelSize: 12
                                        color: syncHover.hovered ? Theme.bg : Theme.fg
                                    }

                                    Text {
                                        text: "Sync Visuals"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: syncHover.hovered ? Theme.bg : Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                HoverHandler {
                                    id: syncHover
                                }

                                TapHandler {
                                    onTapped: root.syncVisuals()
                                }

                            }

                        }

                    }

                }

            }

            // --- Section 3: SDDM Theme Selector ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                visible: root.activeDm === "sddm" && themesModel.count > 0

                Text {
                    text: "AVAILABLE SDDM THEMES"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: themesModel

                        delegate: Rectangle {
                            id: themeCard

                            Layout.fillWidth: true
                            height: 60
                            radius: 8
                            color: model.id === root.activeSddmTheme ? Theme.redBg : (themeCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                            border.color: model.id === root.activeSddmTheme ? Theme.red : (themeCardHover.hovered ? Theme.borderActive : Theme.border)
                            border.width: 1

                            HoverHandler {
                                id: themeCardHover
                            }

                            TapHandler {
                                onTapped: root.activeSddmTheme = model.id
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 12

                                Rectangle {
                                    width: 32
                                    height: 32
                                    radius: 6
                                    color: model.id === root.activeSddmTheme ? Theme.red : Theme.bgSecondary

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰃟"
                                        font.pixelSize: 16
                                        color: model.id === root.activeSddmTheme ? Theme.bg : Theme.fgMuted
                                    }

                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: model.name
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: model.description || "SDDM Theme"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                }

                                Rectangle {
                                    width: 14
                                    height: 14
                                    radius: 7
                                    color: model.id === root.activeSddmTheme ? Theme.red : "transparent"
                                    border.color: model.id === root.activeSddmTheme ? Theme.red : Theme.fgDark
                                    border.width: model.id === root.activeSddmTheme ? 0 : 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.pixelSize: 8
                                        font.bold: true
                                        color: "white"
                                        visible: model.id === root.activeSddmTheme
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

            // --- Section 4: Autologin Configuration ---
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "AUTOMATIC LOGIN CONFIGURATION"
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                // Autologin Switch Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 60
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16

                        Column {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "Enable Autologin"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Bypass the password input graphical greeter on system startup."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        // Beautiful Accent Switch
                        Rectangle {
                            width: 44
                            height: 24
                            radius: 12
                            color: root.autologinEnabled ? Theme.redBg : Theme.bgSecondary
                            border.color: root.autologinEnabled ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.autologinEnabled ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                height: 20
                                radius: 10
                                color: root.autologinEnabled ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: root.autologinEnabled = !root.autologinEnabled
                            }

                        }

                    }

                }

                // Sub-selectors (Only visible when Autologin is Enabled)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    visible: root.autologinEnabled

                    // User selector
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Select User Account"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: usersModel

                                delegate: Rectangle {
                                    id: userCard

                                    Layout.fillWidth: true
                                    height: 48
                                    radius: 8
                                    color: model.username === root.autologinUser ? Theme.redBg : (userCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                                    border.color: model.username === root.autologinUser ? Theme.red : (userCardHover.hovered ? Theme.borderActive : Theme.border)
                                    border.width: 1

                                    HoverHandler {
                                        id: userCardHover
                                    }

                                    TapHandler {
                                        onTapped: root.autologinUser = model.username
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 10

                                        Text {
                                            text: "󰨕"
                                            font.pixelSize: 16
                                            color: model.username === root.autologinUser ? Theme.red : Theme.fgMuted
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1

                                            Text {
                                                text: model.realname
                                                font.pixelSize: 10
                                                font.bold: true
                                                color: Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                            Text {
                                                text: "System User (UID " + model.uid + ")"
                                                font.pixelSize: 8
                                                color: Theme.fgDark
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                        Rectangle {
                                            width: 12
                                            height: 12
                                            radius: 6
                                            color: model.username === root.autologinUser ? Theme.red : "transparent"
                                            border.color: model.username === root.autologinUser ? Theme.red : Theme.fgDark
                                            border.width: model.username === root.autologinUser ? 0 : 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: "✓"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: "white"
                                                visible: model.username === root.autologinUser
                                            }

                                        }

                                    }

                                }

                            }

                        }

                    }

                    // Session selector
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "Select Desktop Environment Session"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 10
                            rowSpacing: 10

                            Repeater {
                                model: sessionsModel

                                delegate: Rectangle {
                                    id: sessCard

                                    Layout.fillWidth: true
                                    height: 48
                                    radius: 8
                                    color: model.id === root.autologinSession ? Theme.redBg : (sessCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                                    border.color: model.id === root.autologinSession ? Theme.red : (sessCardHover.hovered ? Theme.borderActive : Theme.border)
                                    border.width: 1

                                    HoverHandler {
                                        id: sessCardHover
                                    }

                                    TapHandler {
                                        onTapped: root.autologinSession = model.id
                                    }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 10

                                        Text {
                                            text: model.type === "wayland" ? "󰄛" : "󰖲"
                                            font.pixelSize: 16
                                            color: model.id === root.autologinSession ? Theme.red : Theme.fgMuted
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
                                            }

                                            Text {
                                                text: model.type.toUpperCase() + " Desktop Protocol"
                                                font.pixelSize: 8
                                                color: Theme.fgDark
                                                font.family: Theme.fontFamily
                                            }

                                        }

                                        Rectangle {
                                            width: 12
                                            height: 12
                                            radius: 6
                                            color: model.id === root.autologinSession ? Theme.red : "transparent"
                                            border.color: model.id === root.autologinSession ? Theme.red : Theme.fgDark
                                            border.width: model.id === root.autologinSession ? 0 : 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: "✓"
                                                font.pixelSize: 8
                                                font.bold: true
                                                color: "white"
                                                visible: model.id === root.autologinSession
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

    }

    // --- Unified Smooth Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
