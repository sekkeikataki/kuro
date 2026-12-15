import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property bool loading: false
    property bool mirrorOptimizing: false
    property string aurHelper: "none"
    property bool aurCleanBuild: false
    property string aurSearchProvider: "name-desc"
    property string customRepoName: ""
    property string customRepoUrl: ""

    // Refresh configurations
    function refreshStatus() {
        root.loading = true;
        statusReader.running = false;
        statusReader.running = true;
    }

    function toggleRepo(name, enable) {
        root.loading = true;
        repoToggler.running = false;
        repoToggler.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_pacman.py", "toggle", name, enable ? "enable" : "disable"];
        repoToggler.running = true;
    }

    function addCustomRepo(name, url) {
        if (name === "" || url === "")
            return ;

        root.loading = true;
        customRepoAdder.running = false;
        customRepoAdder.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_pacman.py", "add-custom", name, url];
        customRepoAdder.running = true;
    }

    function removeCustomRepo(name) {
        root.loading = true;
        customRepoRemover.running = false;
        customRepoRemover.command = ["pkexec", "/home/sekkei/.config/quickshell/Settings/scripts/update_pacman.py", "remove-custom", name];
        customRepoRemover.running = true;
    }

    function configureAur(key, value) {
        aurConfigurator.running = false;
        aurConfigurator.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_pacman.py", "configure-aur", key, value];
        aurConfigurator.running = true;
    }

    function upgradeAur() {
        if (root.aurHelper === "none")
            return ;

        aurUpgradeProc.running = false;
        aurUpgradeProc.command = ["kitty", "-e", "bash", "-c", root.aurHelper + " -Syu; echo; echo Done. Press Enter to close.; read"];
        aurUpgradeProc.running = true;
    }

    function runMirrorOptimization() {
        root.mirrorOptimizing = true;
        mirrorOptimizer.running = false;
        mirrorOptimizer.running = true;
    }

    // --- Helper function for repo descriptions ---
    function getRepoDescription(name) {
        if (name === "core")
            return "Essential core system packages (kernel, systemd, system libraries)";

        if (name === "extra")
            return "Standard software packages, desktop environments, applications and libraries";

        if (name === "multilib")
            return "32-bit package compatibility for x86_64 systems (Steam, Wine, legacy apps)";

        return "Custom user-defined repository configuration";
    }

    Component.onCompleted: {
        refreshStatus();
    }

    // --- Models ---
    ListModel {
        id: standardReposModel
    }

    ListModel {
        id: customReposModel
    }

    // --- Processes & Operations ---
    // 1. Status Reader Process
    Process {
        id: statusReader

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_pacman.py", "get"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    standardReposModel.clear();
                    customReposModel.clear();
                    if (res.pacman_repos) {
                        for (let i = 0; i < res.pacman_repos.length; i++) {
                            let repo = res.pacman_repos[i];
                            if (repo.type === "standard")
                                standardReposModel.append({
                                    "name": repo.name,
                                    "enabled": repo.enabled,
                                    "server": repo.server
                                });
                            else
                                customReposModel.append({
                                    "name": repo.name,
                                    "enabled": repo.enabled,
                                    "server": repo.server
                                });
                        }
                    }
                    if (res.aur) {
                        root.aurHelper = res.aur.helper;
                        root.aurCleanBuild = res.aur.clean_build;
                        root.aurSearchProvider = res.aur.search_provider;
                    }
                } catch (e) {
                    console.log("Error parsing update_pacman.py output:", e);
                }
                root.loading = false;
            }
        }

    }

    // 2. Toggle Repository Process
    Process {
        id: repoToggler

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                refreshStatus();
            }
        }

    }

    // 3. Add Custom Repository Process
    Process {
        id: customRepoAdder

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                refreshStatus();
            }
        }

    }

    // 4. Remove Custom Repository Process
    Process {
        id: customRepoRemover

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                refreshStatus();
            }
        }

    }

    // 5. Configure AUR Process
    Process {
        id: aurConfigurator

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                refreshStatus();
            }
        }

    }

    // 6. Upgrade AUR & System Process
    Process {
        id: aurUpgradeProc

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                refreshStatus();
            }
        }

    }

    // 7. Reflector Mirror Optimizer Process
    Process {
        id: mirrorOptimizer

        command: ["pkexec", "reflector", "--latest", "20", "--protocol", "https", "--sort", "rate", "--save", "/etc/pacman.d/mirrorlist"]
        running: false
        onRunningChanged: {
            if (!running) {
                root.mirrorOptimizing = false;
                refreshStatus();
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

            // Header Row
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Software Repositories & Package Sources"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Manage pacman package sources, configure AUR helpers, optimize mirror speed, and add custom repos."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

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
                        font.pixelSize: 11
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

            }

            // Mirror Speed Optimizer Card (Reflector)
            Rectangle {
                Layout.fillWidth: true
                height: 80
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 44
                        height: 44
                        radius: 22
                        color: Theme.redBg

                        Text {
                            anchors.centerIn: parent
                            text: "󰚔"
                            font.pixelSize: 20
                            color: Theme.red
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Optimize Official Mirrors"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Speed up package downloads. Tests mirrors and saves the 20 fastest HTTPS servers to your mirrorlist."
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                    }

                    // Optimize Button
                    Rectangle {
                        width: 130
                        height: 32
                        radius: 6
                        color: optHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Optimize Mirrors"
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: optHover
                        }

                        TapHandler {
                            onTapped: root.runMirrorOptimization()
                        }

                    }

                }

            }

            // Section 1: Standard Arch Linux Repositories
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Official Package Repositories"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Repeater {
                    model: standardReposModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 64
                        radius: 10
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 16

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.name.toUpperCase()
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Rectangle {
                                        implicitWidth: statusText.implicitWidth + 10
                                        height: 16
                                        radius: 8
                                        color: model.enabled ? "#1a3b1a" : "#2d2d2d"
                                        border.color: model.enabled ? Theme.green : Theme.fgDark
                                        border.width: 1

                                        Text {
                                            id: statusText

                                            anchors.centerIn: parent
                                            text: model.enabled ? "Active" : "Disabled"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: model.enabled ? Theme.green : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                Text {
                                    text: root.getRepoDescription(model.name)
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                            }

                            // Switch Toggle (Premium Custom Slider)
                            Rectangle {
                                id: switchToggle

                                width: 44
                                height: 24
                                radius: 12
                                color: model.enabled ? Theme.red : Theme.bgTertiary
                                border.color: model.enabled ? Theme.red : Theme.border
                                border.width: 1

                                Rectangle {
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: Theme.fg
                                    x: model.enabled ? (switchToggle.width - width - 3) : 3
                                    anchors.verticalCenter: parent.verticalCenter

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: 200
                                            easing.type: Easing.OutQuad
                                        }

                                    }

                                }

                                HoverHandler {
                                    id: switchHover
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: "transparent"
                                    border.color: Theme.red
                                    border.width: 2
                                    opacity: switchHover.hovered ? 0.3 : 0

                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 150
                                        }

                                    }

                                }

                                TapHandler {
                                    onTapped: root.toggleRepo(model.name, !model.enabled)
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 200
                                    }

                                }

                                Behavior on border.color {
                                    ColorAnimation {
                                        duration: 200
                                    }

                                }

                            }

                        }

                    }

                }

            }

            // Section 2: Arch User Repository (AUR)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Arch User Repository (AUR) Settings"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    implicitHeight: aurLayout.implicitHeight + 28

                    ColumnLayout {
                        id: aurLayout

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 16

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                width: 32
                                height: 32
                                radius: 6
                                color: root.aurHelper !== "none" ? "#1a2433" : Theme.bgTertiary

                                Text {
                                    anchors.centerIn: parent
                                    text: "AUR"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: root.aurHelper !== "none" ? "#38bdf8" : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: root.aurHelper !== "none" ? (root.aurHelper.toUpperCase() + " Helper Detected") : "No AUR Helper Detected"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.aurHelper !== "none" ? "Configure build and search options for AUR package installations." : "Install yay or paru to enable community package management."
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            // Upgrade AUR Button
                            Rectangle {
                                visible: root.aurHelper !== "none"
                                width: 130
                                height: 30
                                radius: 6
                                color: upgradeHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                                border.color: Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6

                                    Text {
                                        text: "󰚑"
                                        font.pixelSize: 12
                                        color: Theme.fgMuted
                                    }

                                    Text {
                                        text: "Upgrade Packages"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                }

                                HoverHandler {
                                    id: upgradeHover
                                }

                                TapHandler {
                                    onTapped: root.upgradeAur()
                                }

                            }

                        }

                        // AUR configuration details (if helper found)
                        ColumnLayout {
                            visible: root.aurHelper !== "none"
                            Layout.fillWidth: true
                            spacing: 12

                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: Theme.border
                            }

                            // Clean Build Option
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: "Clean Build Confirmations"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "Prompt to clean build directories before installing community packages."
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Switch Toggle for Clean Build
                                Rectangle {
                                    id: cleanToggle

                                    width: 40
                                    height: 22
                                    radius: 11
                                    color: root.aurCleanBuild ? Theme.red : Theme.bgTertiary
                                    border.color: root.aurCleanBuild ? Theme.red : Theme.border
                                    border.width: 1

                                    Rectangle {
                                        width: 16
                                        height: 16
                                        radius: 8
                                        color: Theme.fg
                                        x: root.aurCleanBuild ? (cleanToggle.width - width - 3) : 3
                                        anchors.verticalCenter: parent.verticalCenter

                                        Behavior on x {
                                            NumberAnimation {
                                                duration: 200
                                                easing.type: Easing.OutQuad
                                            }

                                        }

                                    }

                                    HoverHandler {
                                        id: cleanHover
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 11
                                        color: "transparent"
                                        border.color: Theme.red
                                        border.width: 2
                                        opacity: cleanHover.hovered ? 0.3 : 0

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: 150
                                            }

                                        }

                                    }

                                    TapHandler {
                                        onTapped: root.configureAur("clean_build", (!root.aurCleanBuild).toString())
                                    }

                                    Behavior on color {
                                        ColorAnimation {
                                            duration: 200
                                        }

                                    }

                                    Behavior on border.color {
                                        ColorAnimation {
                                            duration: 200
                                        }

                                    }

                                }

                            }

                            // Search Provider Option
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: "Default Search Provider"
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "Define package properties to perform matching queries against."
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Search Provider Pill Buttons Selector
                                RowLayout {
                                    spacing: 8

                                    Repeater {
                                        model: [{
                                            "label": "Name Only",
                                            "value": "name"
                                        }, {
                                            "label": "Name & Desc",
                                            "value": "name-desc"
                                        }, {
                                            "label": "Maintainer",
                                            "value": "maintainer"
                                        }]

                                        delegate: Rectangle {
                                            height: 26
                                            implicitWidth: pillText.implicitWidth + 16
                                            radius: 13
                                            color: root.aurSearchProvider === modelData.value ? Theme.redBg : Theme.bgTertiary
                                            border.color: root.aurSearchProvider === modelData.value ? Theme.red : Theme.border
                                            border.width: 1

                                            Text {
                                                id: pillText

                                                anchors.centerIn: parent
                                                text: modelData.label
                                                font.pixelSize: 9
                                                font.bold: true
                                                color: root.aurSearchProvider === modelData.value ? Theme.fg : Theme.fgMuted
                                                font.family: Theme.fontFamily
                                            }

                                            HoverHandler {
                                                id: pillHover
                                            }

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 13
                                                color: Qt.rgba(1, 1, 1, pillHover.hovered ? 0.05 : 0)
                                            }

                                            TapHandler {
                                                onTapped: root.configureAur("search_provider", modelData.value)
                                            }

                                        }

                                    }

                                }

                            }

                        }

                    }

                }

            }

            // Section 3: Custom & Private Package Repositories
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Custom & Private package sources"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                // Custom Repos List / Empty State
                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    implicitHeight: Math.max(80, customCol.implicitHeight + 28)

                    ColumnLayout {
                        id: customCol

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        // Empty State if no custom repos
                        ColumnLayout {
                            visible: customReposModel.count === 0
                            Layout.fillWidth: true
                            spacing: 4
                            Layout.margins: 12

                            Text {
                                text: "No custom repositories configured."
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "Add external servers or local directories containing packages below."
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }

                        }

                        // List of Custom Repos
                        Repeater {
                            model: customReposModel

                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 48
                                radius: 8
                                color: Theme.bgTertiary
                                border.color: Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: model.name
                                            font.pixelSize: 11
                                            font.bold: true
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                        }

                                        Text {
                                            text: model.server
                                            font.pixelSize: 9
                                            color: Theme.fgMuted
                                            font.family: Theme.fontFamily
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                    }

                                    // Remove Button
                                    Rectangle {
                                        width: 70
                                        height: 24
                                        radius: 4
                                        color: delHover.hovered ? Theme.red : Theme.redBg
                                        border.color: Theme.red
                                        border.width: 1

                                        Text {
                                            anchors.centerIn: parent
                                            text: "Remove"
                                            font.pixelSize: 9
                                            font.bold: true
                                            color: delHover.hovered ? Theme.fg : Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                        HoverHandler {
                                            id: delHover
                                        }

                                        TapHandler {
                                            onTapped: root.removeCustomRepo(model.name)
                                        }

                                    }

                                }

                            }

                        }

                    }

                }

                // Sleek Form Input to Add Custom Repositories
                Rectangle {
                    Layout.fillWidth: true
                    radius: 12
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1
                    implicitHeight: addCol.implicitHeight + 28

                    ColumnLayout {
                        id: addCol

                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 12

                        Text {
                            text: "Add Custom Repository"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            // Repository Name
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                spacing: 4

                                Text {
                                    text: "Repository Name"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 32
                                    radius: 6
                                    color: Theme.bgTertiary
                                    border.color: nameInput.activeFocus ? Theme.red : Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: nameInput

                                        anchors.fill: parent
                                        anchors.margins: 8
                                        font.pixelSize: 11
                                        font.family: Theme.fontFamily
                                        color: Theme.fg
                                        clip: true
                                        text: root.customRepoName
                                        onTextChanged: root.customRepoName = text

                                        Text {
                                            text: "e.g., archzfs"
                                            font.pixelSize: 11
                                            font.family: Theme.fontFamily
                                            color: Theme.fgDark
                                            visible: parent.text === ""
                                            anchors.fill: parent
                                            verticalAlignment: TextInput.AlignVCenter
                                        }

                                    }

                                }

                            }

                            // Server URL
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: parent.width * 0.6
                                spacing: 4

                                Text {
                                    text: "Server URL / Mirror Path"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 32
                                    radius: 6
                                    color: Theme.bgTertiary
                                    border.color: urlInput.activeFocus ? Theme.red : Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: urlInput

                                        anchors.fill: parent
                                        anchors.margins: 8
                                        font.pixelSize: 11
                                        font.family: Theme.fontFamily
                                        color: Theme.fg
                                        clip: true
                                        text: root.customRepoUrl
                                        onTextChanged: root.customRepoUrl = text

                                        Text {
                                            text: "e.g., http://archzfs.com/$repo/x86_64"
                                            font.pixelSize: 11
                                            font.family: Theme.fontFamily
                                            color: Theme.fgDark
                                            visible: parent.text === ""
                                            anchors.fill: parent
                                            verticalAlignment: TextInput.AlignVCenter
                                        }

                                    }

                                }

                            }

                        }

                        // Add Button
                        Rectangle {
                            Layout.alignment: Qt.AlignRight
                            width: 140
                            height: 30
                            radius: 6
                            color: (root.customRepoName !== "" && root.customRepoUrl !== "") ? (addBtnHover.hovered ? Theme.red : Theme.redBg) : Theme.bgSecondary
                            border.color: (root.customRepoName !== "" && root.customRepoUrl !== "") ? Theme.red : Theme.border
                            border.width: 1
                            opacity: (root.customRepoName !== "" && root.customRepoUrl !== "") ? 1 : 0.5

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                Text {
                                    text: "+"
                                    font.pixelSize: 14
                                    font.bold: true
                                    color: Theme.fg
                                }

                                Text {
                                    text: "Add Repository"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                            }

                            HoverHandler {
                                id: addBtnHover
                            }

                            TapHandler {
                                enabled: root.customRepoName !== "" && root.customRepoUrl !== ""
                                onTapped: {
                                    root.addCustomRepo(root.customRepoName, root.customRepoUrl);
                                    root.customRepoName = "";
                                    root.customRepoUrl = "";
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

    // --- Glassmorphic Spinner Overlay for Mirror Optimization ---
    Rectangle {
        id: spinnerOverlay

        anchors.fill: parent
        color: Qt.rgba(0.05, 0.05, 0.05, 0.85) // Stunning dark glassmorphism background
        visible: root.mirrorOptimizing || root.loading
        z: 100

        // Block all pointer events from passing through
        TapHandler {
        }

        HoverHandler {
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 20

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 60
                height: 60
                radius: 30
                color: "transparent"
                border.color: Theme.red
                border.width: 3

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: -4
                    width: 8
                    height: 8
                    radius: 4
                    color: Theme.fg
                }

                // Premium rotating animation spinner
                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 1000
                    loops: Animation.Infinite
                    running: root.mirrorOptimizing || root.loading
                }

            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.mirrorOptimizing ? "Optimizing Mirrorlist..." : "Processing Command..."
                font.pixelSize: 16
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: root.mirrorOptimizing ? "Reflector is testing speed & ranking the latest 20 HTTPS servers..." : "Writing configuration changes safely to system..."
                font.pixelSize: 11
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

        }

    }

    // --- Smooth Scrollbar Integration ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
