import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    property string username: "sekkei"
    property bool loading: true
    property string actionInProgress: ""
    property string statusMessage: ""
    property string toastType: "info"
    property bool showStatusToast: false
    // Shell state
    property string currentShell: "/bin/bash"
    // Prompt engines state
    property bool starshipInstalled: false
    property bool starshipBashActive: false
    property bool starshipZshActive: false
    property bool starshipFishActive: false
    property bool omzInstalled: false
    property bool omzActive: false
    property bool omfInstalled: false
    property bool omfActive: false
    // Alias editor state
    property string selectedAliasShell: "bash"
    property bool showAliasEditor: false
    property string aliasEditAction: "add"
    property string aliasEditName: ""
    property string aliasEditCommand: ""

    function hasAliasesForShell(shellName) {
        for (let i = 0; i < aliasesModel.count; i++) {
            if (aliasesModel.get(i).shell === shellName)
                return true;

        }
        return false;
    }

    ListModel {
        id: shellsModel
    }

    ListModel {
        id: aliasesModel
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

                // Once username is fetched, query terminal settings
                queryTerminal.running = false;
                queryTerminal.running = true;
            }
        }

    }

    // Python process to query terminal status
    Process {
        id: queryTerminal

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--get-status", "--user", root.username]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    root.currentShell = res.current_shell;
                    // Populate shells
                    shellsModel.clear();
                    res.installed_shells.forEach((s) => {
                        shellsModel.append(s);
                    });
                    // Prompt engines status
                    root.starshipInstalled = res.prompt_engines.starship.installed;
                    root.starshipBashActive = res.prompt_engines.starship.active_bash;
                    root.starshipZshActive = res.prompt_engines.starship.active_zsh;
                    root.starshipFishActive = res.prompt_engines.starship.active_fish;
                    root.omzInstalled = res.prompt_engines.oh_my_zsh.installed;
                    root.omzActive = res.prompt_engines.oh_my_zsh.active;
                    root.omfInstalled = res.prompt_engines.oh_my_fish.installed;
                    root.omfActive = res.prompt_engines.oh_my_fish.active;
                    // Populate aliases
                    aliasesModel.clear();
                    res.aliases.forEach((a) => {
                        aliasesModel.append(a);
                    });
                } catch (e) {
                    console.log("Error parsing terminal settings json: " + e);
                }
                root.loading = false;
            }
        }

    }

    // Settings update executor
    Process {
        id: runTerminalUpdate

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.actionInProgress = "";
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success) {
                        root.statusMessage = res.message ? res.message : "Settings successfully updated.";
                        root.toastType = "success";
                    } else {
                        root.statusMessage = "Error: " + res.error;
                        root.toastType = "error";
                    }
                } catch (e) {
                    root.statusMessage = "Completed: " + text.trim();
                    root.toastType = "info";
                }
                root.showStatusToast = true;
                toastTimer.restart();
                // Refresh list
                queryTerminal.running = false;
                queryTerminal.running = true;
            }
        }

        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") {
                    root.actionInProgress = "";
                    root.statusMessage = "Execution failed or cancelled: " + text.trim();
                    root.toastType = "error";
                    root.showStatusToast = true;
                    toastTimer.restart();
                    // Refresh list
                    queryTerminal.running = false;
                    queryTerminal.running = true;
                }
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
                        text: "Terminal & Shell Customizer"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Manage user shells, prompt engines, frameworks, and command aliases dynamically."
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
                            queryTerminal.running = false;
                            queryTerminal.running = true;
                        }
                    }

                }

            }

            // User Shell Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: shellLayout.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: shellLayout

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true

                        ColumnLayout {
                            spacing: 2

                            Text {
                                text: "Default Shell Settings"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Choose your primary shell. Modifying requires authentication."
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        // Active shell badge
                        Rectangle {
                            height: 24
                            implicitWidth: activeShellText.implicitWidth + 16
                            radius: 12
                            color: Theme.redBg
                            border.color: Theme.red
                            border.width: 1

                            Text {
                                id: activeShellText

                                anchors.centerIn: parent
                                text: root.currentShell.split("/").pop()
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.red
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // Shell Options Grid
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: shellsModel

                            delegate: Rectangle {
                                implicitWidth: shellLabel.implicitWidth + 36
                                height: 32
                                radius: 6
                                color: root.currentShell === model.path ? Theme.redBg : (shellBtnHover.hovered ? Theme.bgSecondary : Theme.bg)
                                border.color: root.currentShell === model.path ? Theme.red : Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: root.currentShell === model.path ? "󰄲" : "󰝦"
                                        font.pixelSize: 10
                                        color: root.currentShell === model.path ? Theme.red : Theme.fgMuted
                                    }

                                    Text {
                                        id: shellLabel

                                        text: model.name
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        font.bold: root.currentShell === model.path
                                        color: root.currentShell === model.path ? Theme.fg : Theme.fgMuted
                                    }

                                }

                                HoverHandler {
                                    id: shellBtnHover
                                }

                                TapHandler {
                                    enabled: root.actionInProgress === ""
                                    onTapped: {
                                        if (root.currentShell !== model.path) {
                                            root.actionInProgress = "shell";
                                            runTerminalUpdate.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--change-shell", model.path, "--user", root.username];
                                            runTerminalUpdate.running = true;
                                        }
                                    }
                                }

                            }

                        }

                    }

                }

            }

            // Prompt Engines Title
            Text {
                text: "Prompt Engines & Customizers"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // Starship Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: starshipLayout.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: starshipLayout

                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    RowLayout {
                        spacing: 12

                        Rectangle {
                            width: 36
                            height: 36
                            radius: 6
                            color: root.starshipInstalled ? Theme.redBg : Theme.bgSecondary
                            border.color: root.starshipInstalled ? Theme.red : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "🚀"
                                font.pixelSize: 18
                            }

                        }

                        ColumnLayout {
                            spacing: 1

                            Text {
                                text: "Starship Prompt Customizer"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "The minimal, blazing-fast, and infinitely customizable prompt for any shell."
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            implicitHeight: 22
                            implicitWidth: statusText.implicitWidth + 18
                            radius: 6
                            color: root.starshipInstalled ? Qt.rgba(Theme.green.r, Theme.green.g, Theme.green.b, 0.12) : Theme.bgSecondary
                            border.color: root.starshipInstalled ? Theme.green : Theme.border
                            border.width: 1

                            Text {
                                id: statusText
                                anchors.centerIn: parent
                                text: root.starshipInstalled ? "Installed" : "Not Found"
                                font.pixelSize: 10
                                font.bold: true
                                color: root.starshipInstalled ? Theme.green : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                    // Toggles per shell
                    RowLayout {
                        visible: root.starshipInstalled
                        spacing: 12
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36

                        Repeater {
                            model: [{
                                "name": "Bash",
                                "active": root.starshipBashActive,
                                "shell": "bash"
                            }, {
                                "name": "Zsh",
                                "active": root.starshipZshActive,
                                "shell": "zsh"
                            }, {
                                "name": "Fish",
                                "active": root.starshipFishActive,
                                "shell": "fish"
                            }]

                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                radius: 6
                                color: modelData.active ? Theme.redBg : Theme.bg
                                border.color: modelData.active ? Theme.red : Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10

                                    Text {
                                        text: modelData.name + " Integration"
                                        font.pixelSize: 10
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                    }

                                    // Switch toggle
                                    Rectangle {
                                        width: 32
                                        height: 18
                                        radius: 9
                                        color: modelData.active ? Theme.redBg : Theme.bgSecondary
                                        border.color: modelData.active ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: modelData.active ? 15 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 14
                                            height: 14
                                            radius: 7
                                            color: modelData.active ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                }

                                            }

                                        }

                                        TapHandler {
                                            enabled: root.actionInProgress === ""
                                            onTapped: {
                                                root.actionInProgress = "starship_" + modelData.shell;
                                                let nextState = modelData.active ? "false" : "true";
                                                runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--toggle-prompt", "--engine", "starship", "--shell", modelData.shell, "--enable", nextState, "--user", root.username];
                                                runTerminalUpdate.running = true;
                                            }
                                        }

                                    }

                                }

                            }

                        }

                    }

                }

            }

            // OMZ and OMF Row Layout
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                // Oh-My-Zsh Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 104
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰘳"
                                font.pixelSize: 18
                                color: Theme.fg
                            }

                            ColumnLayout {
                                spacing: 0

                                Text {
                                    text: "Oh-My-Zsh Framework"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "Zsh themes and helper configurations."
                                    font.pixelSize: 8
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        Item {
                            Layout.fillHeight: true
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: root.omzInstalled ? "Installed" : "Not Installed"
                                font.pixelSize: 9
                                font.bold: true
                                color: root.omzInstalled ? Theme.green : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            // Action button
                            Rectangle {
                                height: 22
                                implicitWidth: actionLabelOMZ.implicitWidth + 16
                                radius: 4
                                color: actionBtnOMZHover.hovered ? Theme.bgSecondary : Theme.bg
                                border.color: actionBtnOMZHover.hovered ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    id: actionLabelOMZ

                                    anchors.centerIn: parent
                                    text: root.omzInstalled ? (root.omzActive ? "Disable" : "Enable") : "Install"
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                HoverHandler {
                                    id: actionBtnOMZHover
                                }

                                TapHandler {
                                    enabled: root.actionInProgress === ""
                                    onTapped: {
                                        if (root.omzInstalled) {
                                            root.actionInProgress = "omz";
                                            let nextState = root.omzActive ? "false" : "true";
                                            runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--toggle-prompt", "--engine", "oh_my_zsh", "--enable", nextState, "--user", root.username];
                                            runTerminalUpdate.running = true;
                                        } else {
                                            root.actionInProgress = "install_omz";
                                            root.loading = true;
                                            runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--install-engine", "oh_my_zsh", "--user", root.username];
                                            runTerminalUpdate.running = true;
                                        }
                                    }
                                }

                            }

                        }

                    }

                }

                // Oh-My-Fish Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 104
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "󰈺"
                                font.pixelSize: 18
                                color: Theme.fg
                            }

                            ColumnLayout {
                                spacing: 0

                                Text {
                                    text: "Oh-My-Fish Framework"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "Fish shell configuration and theme loader."
                                    font.pixelSize: 8
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                        }

                        Item {
                            Layout.fillHeight: true
                        }

                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                text: root.omfInstalled ? "Installed" : "Not Installed"
                                font.pixelSize: 9
                                font.bold: true
                                color: root.omfInstalled ? Theme.green : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            // Action button
                            Rectangle {
                                height: 22
                                implicitWidth: actionLabelOMF.implicitWidth + 16
                                radius: 4
                                color: actionBtnOMFHover.hovered ? Theme.bgSecondary : Theme.bg
                                border.color: actionBtnOMFHover.hovered ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    id: actionLabelOMF

                                    anchors.centerIn: parent
                                    text: root.omfInstalled ? (root.omfActive ? "Disable" : "Enable") : "Install"
                                    font.pixelSize: 8
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                HoverHandler {
                                    id: actionBtnOMFHover
                                }

                                TapHandler {
                                    enabled: root.actionInProgress === ""
                                    onTapped: {
                                        if (root.omfInstalled) {
                                            root.actionInProgress = "omf";
                                            let nextState = root.omfActive ? "false" : "true";
                                            runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--toggle-prompt", "--engine", "oh_my_fish", "--enable", nextState, "--user", root.username];
                                            runTerminalUpdate.running = true;
                                        } else {
                                            root.actionInProgress = "install_omf";
                                            root.loading = true;
                                            runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--install-engine", "oh_my_fish", "--user", root.username];
                                            runTerminalUpdate.running = true;
                                        }
                                    }
                                }

                            }

                        }

                    }

                }

            }

            // Aliases Title / Tab / Header Section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 2

                    Text {
                        text: "Interactive Command Aliases"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Create custom alias shortcuts for your shells safely."
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                Item {
                    Layout.fillWidth: true
                }

                // Add Alias Button
                Rectangle {
                    height: 26
                    width: 90
                    radius: 6
                    color: addAliasHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: addAliasHover.hovered ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            text: "+"
                            font.pixelSize: 11
                            color: Theme.fg
                        }

                        Text {
                            text: "Add Alias"
                            font.pixelSize: 9
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: addAliasHover
                    }

                    TapHandler {
                        onTapped: {
                            root.aliasEditAction = "add";
                            root.aliasEditName = "";
                            root.aliasEditCommand = "";
                            root.showAliasEditor = !root.showAliasEditor;
                        }
                    }

                }

            }

            // Inline Alias Editor Card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: root.showAliasEditor ? editorLayout.implicitHeight + 24 : 0
                visible: root.showAliasEditor
                clip: true
                radius: 10
                color: Theme.bgSecondary
                border.color: Theme.red
                border.width: 1

                ColumnLayout {
                    id: editorLayout

                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    Text {
                        text: root.aliasEditAction === "add" ? "ADD NEW ALIAS" : "EDIT ALIAS"
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // Alias Name Input
                        ColumnLayout {
                            spacing: 4
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1

                            Text {
                                text: "Alias Shortcut"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 6
                                color: nameInput.activeFocus ? Theme.bgTertiary : Theme.bg
                                border.color: nameInput.activeFocus ? Theme.red : Theme.border
                                border.width: 1

                                TextInput {
                                    id: nameInput

                                    anchors.fill: parent
                                    anchors.margins: 6
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                    clip: true
                                    text: root.aliasEditName
                                    onTextChanged: root.aliasEditName = text
                                    enabled: root.aliasEditAction === "add"
                                }

                            }

                        }

                        // Target Command Input
                        ColumnLayout {
                            spacing: 4
                            Layout.fillWidth: true
                            Layout.preferredWidth: parent.width * 0.6

                            Text {
                                text: "Expansion Command"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 6
                                color: cmdInput.activeFocus ? Theme.bgTertiary : Theme.bg
                                border.color: cmdInput.activeFocus ? Theme.red : Theme.border
                                border.width: 1

                                TextInput {
                                    id: cmdInput

                                    anchors.fill: parent
                                    anchors.margins: 6
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                    clip: true
                                    text: root.aliasEditCommand
                                    onTextChanged: root.aliasEditCommand = text
                                }

                            }

                        }

                    }

                    // Save / Cancel Buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item {
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            height: 24
                            width: 60
                            radius: 4
                            color: Theme.bg
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "Cancel"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                onTapped: {
                                    root.showAliasEditor = false;
                                }
                            }

                        }

                        Rectangle {
                            height: 24
                            width: 60
                            radius: 4
                            color: Theme.redBg
                            border.color: Theme.red
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "Save"
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                onTapped: {
                                    if (root.aliasEditName.trim() === "" || root.aliasEditCommand.trim() === "")
                                        return ;

                                    root.actionInProgress = "alias_save";
                                    runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--manage-alias", "--action", root.aliasEditAction, "--shell", root.selectedAliasShell, "--name", root.aliasEditName, "--command", root.aliasEditCommand, "--user", root.username];
                                    runTerminalUpdate.running = true;
                                    root.showAliasEditor = false;
                                }
                            }

                        }

                    }

                }

                Behavior on height {
                    NumberAnimation {
                        duration: 180
                    }

                }

            }

            // Shell Filter Tab Buttons
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                spacing: 6

                Repeater {
                    model: ["bash", "zsh", "fish"]

                    delegate: Rectangle {
                        width: 72
                        height: 28
                        radius: 6
                        color: root.selectedAliasShell === modelData ? Theme.redBg : Theme.bgTertiary
                        border.color: root.selectedAliasShell === modelData ? Theme.red : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.toUpperCase()
                            font.family: Theme.fontFamily
                            font.pixelSize: 9
                            font.bold: true
                            color: root.selectedAliasShell === modelData ? Theme.fg : Theme.fgMuted
                        }

                        TapHandler {
                            onTapped: {
                                root.selectedAliasShell = modelData;
                            }
                        }

                    }

                }

            }

            // Dynamic Roster of Aliases
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: aliasesModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: root.selectedAliasShell === model.shell ? 56 : 0
                        visible: root.selectedAliasShell === model.shell
                        clip: true
                        radius: 8
                        color: Theme.bgTertiary
                        border.color: aliasCardHover.hovered ? Theme.red : Theme.border
                        border.width: 1

                        HoverHandler {
                            id: aliasCardHover
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            Text {
                                text: "󰘔"
                                font.pixelSize: 14
                                color: Theme.fgMuted
                            }

                            ColumnLayout {
                                spacing: 1
                                Layout.fillWidth: true

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.name
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    // Managed Badge
                                    Rectangle {
                                        visible: model.managed
                                        height: 14
                                        implicitWidth: mBadgeText.implicitWidth + 8
                                        radius: 3
                                        color: Theme.redBg
                                        border.color: Theme.red
                                        border.width: 0.5

                                        Text {
                                            id: mBadgeText

                                            anchors.centerIn: parent
                                            text: "Managed"
                                            font.pixelSize: 7
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    Rectangle {
                                        visible: !model.managed
                                        height: 14
                                        implicitWidth: uBadgeText.implicitWidth + 8
                                        radius: 3
                                        color: Theme.bgSecondary
                                        border.color: Theme.border
                                        border.width: 0.5

                                        Text {
                                            id: uBadgeText

                                            anchors.centerIn: parent
                                            text: "System"
                                            font.pixelSize: 7
                                            font.bold: true
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                Text {
                                    text: model.command
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                            }

                            // Edit/Remove Controls (Only for managed aliases)
                            RowLayout {
                                visible: model.managed
                                spacing: 8

                                // Edit button
                                Rectangle {
                                    height: 22
                                    width: 22
                                    radius: 4
                                    color: editBtnHover.hovered ? Theme.bgSecondary : Theme.bg
                                    border.color: editBtnHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰏫"
                                        font.pixelSize: 10
                                        color: Theme.fg
                                    }

                                    HoverHandler {
                                        id: editBtnHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.aliasEditAction = "edit";
                                            root.aliasEditName = model.name;
                                            root.aliasEditCommand = model.command;
                                            root.showAliasEditor = true;
                                        }
                                    }

                                }

                                // Delete button
                                Rectangle {
                                    height: 22
                                    width: 22
                                    radius: 4
                                    color: delBtnHover.hovered ? "#381212" : Theme.bg
                                    border.color: delBtnHover.hovered ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰆴"
                                        font.pixelSize: 10
                                        color: delBtnHover.hovered ? Theme.red : Theme.fgMuted
                                    }

                                    HoverHandler {
                                        id: delBtnHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.actionInProgress = "alias_delete";
                                            runTerminalUpdate.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_terminal.py", "--manage-alias", "--action", "remove", "--shell", root.selectedAliasShell, "--name", model.name, "--user", root.username];
                                            runTerminalUpdate.running = true;
                                        }
                                    }

                                }

                            }

                            // System Lock Icon
                            Text {
                                visible: !model.managed
                                text: "󰌾"
                                font.pixelSize: 12
                                color: Theme.fgDark
                            }

                        }

                    }

                }

            }

            // Fallback for empty alias roster
            Text {
                visible: !root.hasAliasesForShell(root.selectedAliasShell)
                text: "No aliases defined in " + root.selectedAliasShell.toUpperCase() + "."
                font.pixelSize: 10
                font.family: Theme.fontFamily
                font.italic: true
                color: Theme.fgDark
                leftPadding: 8
            }

            Item {
                height: 40
            }

        }

    }

    // Gorgeous Toast Notification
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

    // Gorgeous Shimmer/Loading screen overlay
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
                text: "Scanning Shell Environments..."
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
