import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // Selected monitor index
    property int selectedIndex: 0
    // Monitor list and bounding dimensions
    property var monitorsList: []
    property real canvasPadding: 24
    property real canvasWidth: 500
    property real canvasHeight: 160
    property real layoutMinX: 0
    property real layoutMaxX: 1920
    property real layoutMinY: 0
    property real layoutMaxY: 1080
    property real layoutWidth: Math.max(1, layoutMaxX - layoutMinX)
    property real layoutHeight: Math.max(1, layoutMaxY - layoutMinY)
    // Fit canvas scale factor
    property real scaleFactor: Math.min((canvasWidth - 2 * canvasPadding) / layoutWidth, (canvasHeight - 2 * canvasPadding) / layoutHeight)
    // Current selected monitor
    readonly property var selectedMonitor: root.monitorsList.length > root.selectedIndex ? root.monitorsList[root.selectedIndex] : ({
        "name": "",
        "make": "",
        "model": "",
        "description": "",
        "dpmsStatus": false,
        "scale": 1,
        "transform": 0,
        "availableModes": [],
        "width": 0,
        "height": 0,
        "refreshRate": 0,
        "focused": false
    })
    // Accordion state for resolution available modes
    property bool modesExpanded: false

    property var profilesList: []
    property string activePreset: "custom"
    property string statusMessage: ""


    function applyPreset(name, args) {
        let cmd = ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/display_config_manager.py", "apply_preset", name];
        if (args && args.length > 0) cmd = cmd.concat(args);
        root.runAction(cmd);
        root.statusMessage = "Preset '" + name + "' applied";
        statusTimer.restart();
    }

    function swapDisplays() {
        applyPreset("extend_swapped", []);
    }

    function saveProfile(name) {
        if (!name) return;
        root.runAction(["python3", "/home/sekkei/.config/quickshell/Settings/scripts/display_config_manager.py", "save_profile", name]);
        root.statusMessage = "Profile '" + name + "' saved";
        statusTimer.restart();
    }

    function applyProfile(name) {
        root.runAction(["python3", "/home/sekkei/.config/quickshell/Settings/scripts/display_config_manager.py", "apply_profile", name]);
        root.statusMessage = "Profile '" + name + "' applied";
        statusTimer.restart();
    }

    function deleteProfile(name) {
        root.runAction(["python3", "/home/sekkei/.config/quickshell/Settings/scripts/display_config_manager.py", "delete_profile", name]);
        root.statusMessage = "Profile '" + name + "' deleted";
        statusTimer.restart();
    }

    function runAction(cmd) {
        displayAction.running = false;
        displayAction.command = cmd;
        displayAction.running = true;
    }

    // Build a Lua hl.monitor({...}) snippet for hyprctl eval (Hyprland 0.57+)
    function monitorEvalLua(name, mode, pos, scale, transform) {
        return 'hl.monitor({ output = "' + name + '", mode = "' + mode + '", position = "' + pos + '", scale = ' + scale + ', transform = ' + transform + ' })';
    }

    // Apply scale helper
    function applyScale(newScale) {
        if (!selectedMonitor)
            return ;

        let modeStr = selectedMonitor.width + "x" + selectedMonitor.height + "@" + Math.round(selectedMonitor.refreshRate);
        let posStr = selectedMonitor.x + "x" + selectedMonitor.y;
        let scaleStr = newScale.toFixed(2);
        let transVal = selectedMonitor.transform;
        root.runAction(["hyprctl", "eval", monitorEvalLua(selectedMonitor.name, modeStr, posStr, scaleStr, transVal)]);
    }

    // Apply rotation helper
    function applyRotation(rotVal) {
        if (!selectedMonitor)
            return ;

        let modeStr = selectedMonitor.width + "x" + selectedMonitor.height + "@" + Math.round(selectedMonitor.refreshRate);
        let posStr = selectedMonitor.x + "x" + selectedMonitor.y;
        let scaleStr = selectedMonitor.scale.toFixed(2);
        root.runAction(["hyprctl", "eval", monitorEvalLua(selectedMonitor.name, modeStr, posStr, scaleStr, rotVal)]);
    }

    // Apply resolution & refresh rate mode helper
    function parseAndApplyMode(modeStr) {
        if (!selectedMonitor)
            return ;

        let cleanMode = modeStr.replace("Hz", "").trim();
        let posStr = selectedMonitor.x + "x" + selectedMonitor.y;
        let scaleStr = selectedMonitor.scale.toFixed(2);
        let transVal = selectedMonitor.transform;
        root.runAction(["hyprctl", "eval", monitorEvalLua(selectedMonitor.name, cleanMode, posStr, scaleStr, transVal)]);
    }

    // Toggle power helper (DPMS)
    function togglePower(active) {
        if (!selectedMonitor)
            return ;

        let action = active ? "on" : "off";
        root.runAction(["hyprctl", "dispatch", 'hl.dsp.dpms({ monitor = "' + selectedMonitor.name + '", action = "' + action + '" })']);
    }

    // Process to get monitors
    Process {
        id: displayGetter

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/display_config_manager.py", "list"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text);
                    let displays = data.monitors || [];
                    root.monitorsList = displays;
                    root.profilesList = data.profiles || [];
                    root.activePreset = data.active_preset || "custom";
                    // Calculate layout bounding box
                    let minX = Infinity, maxX = -Infinity;
                    let minY = Infinity, maxY = -Infinity;
                    displays.forEach((disp) => {
                        let x = disp.x;
                        let y = disp.y;
                        let w = disp.width;
                        let h = disp.height;
                        if (x < minX)
                            minX = x;

                        if (x + w > maxX)
                            maxX = x + w;

                        if (y < minY)
                            minY = y;

                        if (y + h > maxY)
                            maxY = y + h;

                    });
                    if (minX === Infinity) {
                        minX = 0;
                        maxX = 1920;
                        minY = 0;
                        maxY = 1080;
                    }
                    root.layoutMinX = minX;
                    root.layoutMaxX = maxX;
                    root.layoutMinY = minY;
                    root.layoutMaxY = maxY;
                    // If active index is out of range, set to focused monitor
                    if (root.selectedIndex >= displays.length || root.selectedIndex < 0) {
                        let focusIdx = 0;
                        for (let i = 0; i < displays.length; i++) {
                            if (displays[i].focused) {
                                focusIdx = i;
                                break;
                            }
                        }
                        root.selectedIndex = focusIdx;
                    }
                } catch (e) {
                    console.log("JSON Parse Error: " + e);
                }
            }
        }

    }

    Timer {
        id: statusTimer
        interval: 3000
        onTriggered: root.statusMessage = ""
    }

    // Process to perform monitor action
    Process {
        id: displayAction

        stdout: StdioCollector {
            onStreamFinished: {
                displayGetter.running = false;
                displayGetter.running = true;
            }
        }

    }

    Flickable {
        id: displaysFlickable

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
            ColumnLayout {
                spacing: 4

                Text {
                    text: "Display Configuration"
                    font.pixelSize: 16
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Text {
                    text: "Interactive canvas layout manager, resolution controller, custom HiDPI scaling, and orientation rotation."
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

            }

            // Visual Status Notification
            Rectangle {
                Layout.fillWidth: true
                height: root.statusMessage !== "" ? 32 : 0
                visible: root.statusMessage !== ""
                radius: 6
                color: Theme.redBg
                border.color: Theme.red
                border.width: 1
                clip: true
                Behavior on height { NumberAnimation { duration: 200 } }

                Text {
                    anchors.centerIn: parent
                    text: root.statusMessage
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.red
                    font.family: Theme.fontFamily
                }
            }

            // Presets and Profiles Row
            RowLayout {
                Layout.fillWidth: true
                spacing: 16

                // Presets Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: presetsCol.implicitHeight + 32
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: presetsCol
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "Layout Presets"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    {"label": "Extend (Dual)", "preset": "extend", "args": []},
                                    {"label": "Swap Left/Right", "action": "swap"},
                                    {"label": "Mirror", "preset": "mirror", "args": []}
                                ]
                                delegate: Rectangle {
                                    implicitWidth: presetLbl.implicitWidth + 24
                                    height: 28
                                    radius: 6
                                    color: (modelData.preset && root.activePreset === modelData.preset) ? Theme.redBg : Theme.bgSecondary
                                    border.color: (modelData.preset && root.activePreset === modelData.preset) ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        id: presetLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: (modelData.preset && root.activePreset === modelData.preset) ? Theme.red : Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (modelData.action === "swap") {
                                                root.swapDisplays();
                                            } else {
                                                root.applyPreset(modelData.preset, modelData.args);
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Per-monitor Only
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: root.monitorsList
                                delegate: Rectangle {
                                    implicitWidth: singleLbl.implicitWidth + 24
                                    height: 28
                                    radius: 6
                                    color: root.activePreset === "single_" + modelData.name ? Theme.redBg : Theme.bgSecondary
                                    border.color: root.activePreset === "single_" + modelData.name ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        id: singleLbl
                                        anchors.centerIn: parent
                                        text: modelData.name + " Only"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: root.activePreset === "single_" + modelData.name ? Theme.red : Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.applyPreset("single", [modelData.name]);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Profiles Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: profilesCol.implicitHeight + 32
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: profilesCol
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "Saved Profiles"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: root.profilesList
                                delegate: Rectangle {
                                    implicitWidth: profileRow.implicitWidth + 16
                                    height: 28
                                    radius: 6
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    RowLayout {
                                        id: profileRow
                                        anchors.centerIn: parent
                                        spacing: 8

                                        Text {
                                            text: modelData
                                            font.pixelSize: 10
                                            color: Theme.fg
                                            font.family: Theme.fontFamily
                                            TapHandler {
                                                onTapped: root.applyProfile(modelData)
                                            }
                                        }

                                        Text {
                                            text: "🗑"
                                            font.pixelSize: 10
                                            color: Theme.red
                                            TapHandler {
                                                onTapped: root.deleteProfile(modelData)
                                            }
                                        }
                                    }
                                }
                            }
                            Text {
                                visible: root.profilesList.length === 0
                                text: "No saved profiles"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            
                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 6
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1
                                TextInput {
                                    id: profileInput
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    color: Theme.fg
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    verticalAlignment: TextInput.AlignVCenter
                                    Text {
                                        visible: !parent.text
                                        text: "Profile Name..."
                                        color: Theme.fgMuted
                                        font.pixelSize: 10
                                        font.family: Theme.fontFamily
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                            }
                            
                            Rectangle {
                                width: 80
                                height: 28
                                radius: 6
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    text: "Save"
                                    font.pixelSize: 10
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }
                                TapHandler {
                                    onTapped: {
                                        if (profileInput.text) {
                                            root.saveProfile(profileInput.text);
                                            profileInput.text = "";
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Interactive Multi-Monitor Visual Canvas
            Rectangle {
                id: canvasContainer

                Layout.fillWidth: true
                height: 220
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                clip: true

                // Subtle premium technical grid
                Grid {
                    anchors.fill: parent
                    opacity: 0.04
                    rows: 6
                    columns: 10
                    spacing: 0

                    Repeater {
                        model: 60

                        Rectangle {
                            width: canvasContainer.width / 10
                            height: canvasContainer.height / 6
                            color: "transparent"
                            border.color: Theme.fg
                            border.width: 0.5
                        }

                    }

                }

                // Interactive monitor layout space
                Item {
                    id: canvasArea

                    anchors.fill: parent
                    anchors.margins: root.canvasPadding
                    onWidthChanged: root.canvasWidth = width + 2 * root.canvasPadding
                    onHeightChanged: root.canvasHeight = height + 2 * root.canvasPadding

                    Repeater {
                        model: root.monitorsList

                        delegate: Rectangle {
                            x: (modelData.x - root.layoutMinX) * root.scaleFactor
                            y: (modelData.y - root.layoutMinY) * root.scaleFactor
                            width: modelData.width * root.scaleFactor
                            height: modelData.height * root.scaleFactor
                            radius: 8
                            color: root.selectedIndex === index ? Theme.redBg : Theme.bgSecondary
                            border.color: root.selectedIndex === index ? Theme.red : (modelData.focused ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.4) : Theme.border)
                            border.width: root.selectedIndex === index ? 2 : 1
                            // Visual screen glass highlight and bounce scale
                            scale: hoverHandler.containsMouse ? 1.02 : 1

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2
                                width: parent.width - 12

                                Text {
                                    text: modelData.name
                                    font.pixelSize: Math.max(9, parent.height * 0.12)
                                    font.bold: true
                                    color: root.selectedIndex === index ? Theme.fg : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: modelData.width + "x" + modelData.height
                                    font.pixelSize: Math.max(8, parent.height * 0.09)
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: Math.round(modelData.refreshRate) + "Hz"
                                    font.pixelSize: Math.max(8, parent.height * 0.09)
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    horizontalAlignment: Text.AlignHCenter
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignHCenter
                                    spacing: 4
                                    visible: !!(modelData.focused || modelData.dpmsStatus)

                                    Text {
                                        text: modelData.focused ? "" : ""
                                        font.pixelSize: Math.max(8, parent.height * 0.08)
                                        color: Theme.red
                                    }

                                    Text {
                                        text: modelData.dpmsStatus ? "󰛹" : "󰛻"
                                        font.pixelSize: Math.max(8, parent.height * 0.08)
                                        color: modelData.dpmsStatus ? Theme.green : Theme.fgDark
                                    }

                                }

                            }

                            // Visual bezel overlay
                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: "transparent"
                                border.color: "white"
                                border.width: 1
                                opacity: hoverHandler.containsMouse ? 0.15 : 0.05
                            }

                            MouseArea {
                                id: hoverHandler

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedIndex = index;
                                }
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 120
                                }

                            }

                            Behavior on x {
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutQuad
                                }

                            }

                            Behavior on y {
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutQuad
                                }

                            }

                            Behavior on width {
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutQuad
                                }

                            }

                            Behavior on height {
                                NumberAnimation {
                                    duration: 250
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                    }

                }

                gradient: Gradient {
                    GradientStop {
                        position: 0
                        color: Theme.bgTertiary
                    }

                    GradientStop {
                        position: 1
                        color: "#060606"
                    }

                }

            }

            // Display settings panel when active
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 16
                visible: root.selectedMonitor.name !== ""

                // selected monitor profile title card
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
                            width: 48
                            height: 48
                            radius: 10
                            color: root.selectedMonitor.dpmsStatus ? Theme.redBg : Theme.bgSecondary
                            border.color: root.selectedMonitor.dpmsStatus ? Theme.red : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.selectedMonitor.name.startsWith("eDP") ? "󰌢" : "󰍹"
                                font.pixelSize: 22
                                color: root.selectedMonitor.dpmsStatus ? Theme.red : Theme.fgMuted
                            }

                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: {
                                    var mk = (root.selectedMonitor.make && root.selectedMonitor.make !== "Unknown") ? root.selectedMonitor.make : "";
                                    var md = root.selectedMonitor.model || "";
                                    var label = (mk + " " + md).trim();
                                    return label ? (label + " (" + root.selectedMonitor.name + ")") : ((root.selectedMonitor.name || "Display") + (root.selectedMonitor.description ? " · " + root.selectedMonitor.description.split(" ").slice(0, 3).join(" ") : ""));
                                }
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: root.selectedMonitor.description + " • Serial: " + (root.selectedMonitor.serial || "N/A")
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                        }

                        Rectangle {
                            visible: root.selectedMonitor.focused
                            height: 20
                            width: 60
                            radius: 4
                            color: Theme.redBg
                            border.color: Theme.red
                            border.width: 0.5

                            Text {
                                anchors.centerIn: parent
                                text: "Focused"
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.red
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

                // DPMS Power State Toggle Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 72
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        ColumnLayout {
                            spacing: 2
                            Layout.fillWidth: true

                            Text {
                                text: "Display Power (DPMS)"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Enable or disable physical output/backlight for this monitor."
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                        }

                        Rectangle {
                            width: 40
                            height: 20
                            radius: 10
                            color: root.selectedMonitor.dpmsStatus ? Theme.redBg : Theme.bgSecondary
                            border.color: root.selectedMonitor.dpmsStatus ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: root.selectedMonitor.dpmsStatus ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 16
                                radius: 8
                                color: root.selectedMonitor.dpmsStatus ? Theme.red : Theme.fgDark

                                Behavior on x {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                            }

                            TapHandler {
                                onTapped: {
                                    root.togglePower(!root.selectedMonitor.dpmsStatus);
                                }
                            }

                        }

                    }

                }

                // Resolution & Refresh Rate Selector Card
                Rectangle {
                    Layout.fillWidth: true
                    height: root.modesExpanded ? Math.min(320, modesFlowContainer.height + 68) : 60
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        // Active Mode Button/Row
                        RowLayout {
                            Layout.fillWidth: true

                            ColumnLayout {
                                spacing: 2
                                Layout.fillWidth: true

                                Text {
                                    text: "Active Resolution & Refresh Rate"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "Click to select from available hardware display modes."
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Rectangle {
                                height: 32
                                width: 180
                                radius: 6
                                color: Theme.bgSecondary
                                border.color: root.modesExpanded ? Theme.red : Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8

                                    Text {
                                        text: root.selectedMonitor.width + "x" + root.selectedMonitor.height + " @ " + Math.round(root.selectedMonitor.refreshRate) + "Hz"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.red
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: root.modesExpanded ? "" : ""
                                        font.pixelSize: 11
                                        color: Theme.fgMuted
                                    }

                                }

                                TapHandler {
                                    onTapped: {
                                        root.modesExpanded = !root.modesExpanded;
                                    }
                                }

                            }

                        }

                        // Collapsible Scrollable Flow of Modes
                        Rectangle {
                            id: modesFlowContainer

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            color: "transparent"
                            visible: root.modesExpanded

                            Flickable {
                                anchors.fill: parent
                                contentHeight: modesFlow.implicitHeight
                                contentWidth: width
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Flow {
                                    id: modesFlow

                                    width: parent.width
                                    spacing: 8

                                    Repeater {
                                        model: root.selectedMonitor.availableModes

                                        delegate: Rectangle {
                                            property bool isActiveMode: {
                                                let parts = modelData.split("@");
                                                if (parts.length < 2)
                                                    return false;

                                                let parsedRes = parts[0];
                                                let parsedRate = parseFloat(parts[1]);
                                                return parsedRes === (root.selectedMonitor.width + "x" + root.selectedMonitor.height) && Math.round(parsedRate) === Math.round(root.selectedMonitor.refreshRate);
                                            }

                                            width: (modesFlow.width - 16) / 3 // 3 beautiful columns
                                            height: 36
                                            radius: 6
                                            color: isActiveMode ? Theme.redBg : Theme.bgSecondary
                                            border.color: isActiveMode ? Theme.red : Theme.border
                                            border.width: 1

                                            ColumnLayout {
                                                anchors.centerIn: parent
                                                spacing: 1

                                                Text {
                                                    text: modelData.split("@")[0]
                                                    font.pixelSize: 10
                                                    font.bold: isActiveMode
                                                    color: isActiveMode ? Theme.fg : Theme.fgMuted
                                                    font.family: Theme.fontFamily
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                                Text {
                                                    text: Math.round(parseFloat(modelData.split("@")[1])) + "Hz"
                                                    font.pixelSize: 8
                                                    color: isActiveMode ? Theme.red : Theme.fgDark
                                                    font.family: Theme.fontFamily
                                                    Layout.alignment: Qt.AlignHCenter
                                                }

                                            }

                                            TapHandler {
                                                onTapped: {
                                                    root.parseAndApplyMode(modelData);
                                                }
                                            }

                                        }

                                    }

                                }

                            }

                        }

                    }

                    Behavior on height {
                        NumberAnimation {
                            duration: 250
                            easing.type: Easing.InOutQuad
                        }

                    }

                }

                // Premium Scaling Controller Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 124
                    radius: 10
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
                                spacing: 2

                                Text {
                                    text: "Display Scaling (HiDPI)"
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: "Scale text and UI components dynamically."
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Text {
                                text: root.selectedMonitor.scale.toFixed(2) + "x"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.red
                                font.family: Theme.fontFamily
                            }

                        }

                        Slider {
                            id: scaleSlider

                            Layout.fillWidth: true
                            from: 1
                            to: 2
                            value: root.selectedMonitor.scale
                            onMoved: (val) => {
                                // Snap to steps of 0.25
                                let snapped = Math.round(val * 4) / 4;
                                if (Math.abs(root.selectedMonitor.scale - snapped) > 0.01)
                                    root.applyScale(snapped);

                            }
                        }

                        // Scaling Quick Snapping Buttons
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [1, 1.25, 1.5, 1.75, 2]

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 6
                                    color: Math.abs(root.selectedMonitor.scale - modelData) < 0.02 ? Theme.redBg : Theme.bgSecondary
                                    border.color: Math.abs(root.selectedMonitor.scale - modelData) < 0.02 ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.toFixed(2) + "x"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Math.abs(root.selectedMonitor.scale - modelData) < 0.02 ? Theme.fg : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.applyScale(modelData);
                                        }
                                    }

                                }

                            }

                        }

                    }

                }

                // Orientation Rotation Card
                Rectangle {
                    Layout.fillWidth: true
                    height: 104
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        Text {
                            text: "Screen Orientation Rotation"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [{
                                    "label": "Normal (0°)",
                                    "val": 0,
                                    "icon": "󰸉"
                                }, {
                                    "label": "Left (90°)",
                                    "val": 1,
                                    "icon": "󰸊"
                                }, {
                                    "label": "Flipped (180°)",
                                    "val": 2,
                                    "icon": "󰸋"
                                }, {
                                    "label": "Right (270°)",
                                    "val": 3,
                                    "icon": "󰸌"
                                }]

                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: 44
                                    radius: 8
                                    color: root.selectedMonitor.transform === modelData.val ? Theme.redBg : Theme.bgSecondary
                                    border.color: root.selectedMonitor.transform === modelData.val ? Theme.red : Theme.border
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 2

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData.icon
                                            font.pixelSize: 14
                                            color: root.selectedMonitor.transform === modelData.val ? Theme.red : Theme.fgMuted
                                        }

                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData.label
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: root.selectedMonitor.transform === modelData.val ? Theme.fg : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.applyRotation(modelData.val);
                                        }
                                    }

                                }

                            }

                        }

                    }

                }

            }

            // Bounded spacers
            Item {
                height: 10
            }

        }

    }

    // Premium coordinate-mapping smooth scrollbar targeting our displays settings page Flickable
    Scrollbar {
        target: displaysFlickable
        topMargin: 80
    }

}
