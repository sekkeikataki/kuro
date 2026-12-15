import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string searchQuery: ""
    property string activeKey: ""
    property string activeVal: ""
    property bool isEditMode: false
    property bool showModal: false
    property string envActionStatus: ""

    // --- Core Refresh Logic ---
    function refreshEnv() {
        envModel.clear();
        customModel.clear();
        printenvProcess.running = false;
        printenvProcess.running = true;
        customLoader.running = false;
        customLoader.running = true;
    }

    function updateCustomIndicators() {
        if (customModel.count === 0 || envModel.count === 0)
            return ;

        // Map custom keys
        let customs = {
        };
        for (let i = 0; i < customModel.count; i++) {
            customs[customModel.get(i).key] = customModel.get(i).val;
        }
        for (let j = 0; j < envModel.count; j++) {
            let key = envModel.get(j).key;
            if (customs[key] !== undefined) {
                envModel.setProperty(j, "isCustom", true);
                envModel.setProperty(j, "val", customs[key]);
            }
        }
    }

    function runEnvAction(task, cmd) {
        root.envActionStatus = task;
        envWriter.running = false;
        envWriter.command = cmd;
        envWriter.running = true;
        statusTimer.start();
    }

    function saveEnvironmentVariable(key, val) {
        if (key.trim() === "")
            return ;

        // Python helper to safely parse environment.d file and write clean KEY="VALUE" overrides
        let script = `
import os
path = os.path.expanduser('~/.config/environment.d/99-custom-env.conf')
os.makedirs(os.path.dirname(path), exist_ok=True)
lines = []
if os.path.exists(path):
    with open(path, 'r') as f: lines = f.readlines()
new_lines = []
found = False
for line in lines:
    if line.strip().startswith('${key}='):
        new_lines.append('${key}=\"${val}\"\\n')
        found = True
    else:
        new_lines.append(line)
if not found:
    new_lines.append('${key}=\"${val}\"\\n')
with open(path, 'w') as f: f.writelines(new_lines)
`;
        runEnvAction("Saving custom variable: " + key, ["python3", "-c", script]);
        root.showModal = false;
    }

    function deleteEnvironmentVariable(key) {
        let script = `
import os
path = os.path.expanduser('~/.config/environment.d/99-custom-env.conf')
if os.path.exists(path):
    with open(path, 'r') as f: lines = f.readlines()
    new_lines = [l for l in lines if not l.strip().startswith('${key}=')]
    with open(path, 'w') as f: f.writelines(new_lines)
`;
        runEnvAction("Deleting custom variable: " + key, ["python3", "-c", script]);
        root.showModal = false;
    }

    // Helper filter function for env vars searching
    function filterEnv(key, val) {
        if (root.searchQuery.trim() === "")
            return true;

        let q = root.searchQuery.toLowerCase();
        return key.toLowerCase().includes(q) || val.toLowerCase().includes(q);
    }

    Component.onCompleted: {
        refreshEnv();
    }

    // Models
    ListModel {
        id: envModel
    }

    ListModel {
        id: customModel
    }

    // 1. Current Environment Reader
    Process {
        id: printenvProcess

        command: ["printenv"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let idx = line.indexOf("=");
                    if (idx > 0) {
                        let key = line.substring(0, idx);
                        let val = line.substring(idx + 1);
                        envModel.append({
                            "key": key,
                            "val": val,
                            "isCustom": false
                        });
                    }
                });
                updateCustomIndicators();
            }
        }

    }

    // 2. Custom environment.d file Loader
    Process {
        id: customLoader

        command: ["sh", "-c", "mkdir -p ~/.config/environment.d && touch ~/.config/environment.d/99-custom-env.conf && cat ~/.config/environment.d/99-custom-env.conf"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.trim().split("\n");
                lines.forEach((line) => {
                    let l = line.trim();
                    if (l !== "" && !l.startsWith("#")) {
                        let idx = l.indexOf("=");
                        if (idx > 0) {
                            let key = l.substring(0, idx);
                            let val = l.substring(idx + 1).replace(/^"|"$/g, ""); // Strip quotes
                            customModel.append({
                                "key": key,
                                "val": val
                            });
                        }
                    }
                });
                updateCustomIndicators();
            }
        }

    }

    // --- Persistent Override Config Writers ---
    Process {
        id: envWriter

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshEnv();
            }
        }

    }

    Timer {
        id: statusTimer

        interval: 5000
        onTriggered: root.envActionStatus = ""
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
                        text: "Environment Variables Manager"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: root.envActionStatus !== "" ? root.envActionStatus : "Inspect active environment parameters and persist Wayland/GTK custom configurations."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Add Variable Button
                Rectangle {
                    width: 140
                    height: 32
                    radius: 6
                    color: addHover.hovered ? Theme.red : Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰐖"
                            font.pixelSize: 14
                            color: Theme.red
                        }

                        Text {
                            text: "Add Variable"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                    }

                    HoverHandler {
                        id: addHover
                    }

                    TapHandler {
                        onTapped: {
                            root.activeKey = "";
                            root.activeVal = "";
                            root.isEditMode = false;
                            root.showModal = true;
                        }
                    }

                }

            }

            // Search Bar & Filter Section
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: searchField.activeFocus ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: "🔍"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                        }

                        TextInput {
                            id: searchField

                            Layout.fillWidth: true
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            onTextChanged: root.searchQuery = text

                            Text {
                                text: "Filter environment variables by Key or Value..."
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                color: Theme.fgDark
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                        Text {
                            text: "✕"
                            font.pixelSize: 9
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                            visible: searchField.text !== ""

                            TapHandler {
                                onTapped: searchField.text = ""
                            }

                        }

                    }

                }

                // Quick refresh
                Rectangle {
                    width: 32
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰚔"
                        font.pixelSize: 13
                        color: Theme.fgMuted
                    }

                    TapHandler {
                        onTapped: root.refreshEnv()
                    }

                }

            }

            // Section: Variables List Table
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    spacing: 12

                    Text {
                        text: "ENVIRONMENT VARIABLE KEY"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 200
                    }

                    Text {
                        text: "ACTIVE RESOLVED VALUE"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Item {
                        Layout.preferredWidth: 24
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: envModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                        radius: 4
                        visible: root.filterEnv(model.key, model.val)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 12

                            Text {
                                text: model.key
                                font.pixelSize: 10
                                font.bold: true
                                color: model.isCustom ? Theme.red : Theme.fg
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 200
                                elide: Text.ElideRight
                            }

                            Text {
                                text: model.val
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            // Edit Button
                            Rectangle {
                                width: 24
                                height: 24
                                radius: 5
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰏫"
                                    font.pixelSize: 11
                                    color: Theme.red
                                }

                                TapHandler {
                                    onTapped: {
                                        root.activeKey = model.key;
                                        root.activeVal = model.val;
                                        root.isEditMode = true;
                                        root.showModal = true;
                                    }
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

    // --- Glassmorphic Add/Edit Variable Modal Popup ---
    Rectangle {
        id: modalOverlay

        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: root.showModal
        z: 100

        Rectangle {
            anchors.centerIn: parent
            width: 360
            height: 220
            radius: 16
            color: Qt.rgba(Theme.bgTertiary.r, Theme.bgTertiary.g, Theme.bgTertiary.b, 0.9)
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 12

                Text {
                    text: root.isEditMode ? "Modify Environment Override" : "Add Environment Override"
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                // Key Input
                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Variable Name (Key)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        TextInput {
                            id: keyInput

                            anchors.fill: parent
                            anchors.margins: 6
                            text: root.activeKey
                            color: Theme.fg
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            enabled: !root.isEditMode
                            onTextChanged: root.activeKey = text

                            Text {
                                text: "e.g. EDITOR"
                                color: Theme.fgDark
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                    }

                }

                // Value Input
                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Variable Value"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 32
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        TextInput {
                            id: valInput

                            anchors.fill: parent
                            anchors.margins: 6
                            text: root.activeVal
                            color: Theme.fg
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            onTextChanged: root.activeVal = text

                            Text {
                                text: "e.g. nvim"
                                color: Theme.fgDark
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                visible: parent.text === ""
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                            }

                        }

                    }

                }

                // Modal Actions
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Layout.topMargin: 8

                    Rectangle {
                        width: 70
                        height: 32
                        radius: 6
                        color: "transparent"
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 10
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.showModal = false
                        }

                    }

                    // Delete button (only show in edit mode)
                    Rectangle {
                        width: 70
                        height: 32
                        radius: 6
                        color: Theme.redBg
                        border.color: Theme.red
                        border.width: 1
                        visible: root.isEditMode

                        Text {
                            anchors.centerIn: parent
                            text: "Delete"
                            font.pixelSize: 10
                            color: Theme.red
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.deleteEnvironmentVariable(root.activeKey)
                        }

                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        width: 90
                        height: 32
                        radius: 6
                        color: Theme.red
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Save Variable"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.saveEnvironmentVariable(root.activeKey, root.activeVal)
                        }

                    }

                }

            }

        }

        // Block inputs below
        TapHandler {
        }

    }

    // --- Unified Smooth Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
