import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string runningTask: ""
    
    // Form properties for adding custom app
    property bool showAddForm: false
    property string newAppName: ""
    property string newAppCmd: ""
    property string newAppComment: "Custom Startup Program"

    ListModel { id: autostartModel }

    Process {
        id: autostartAction
        stdout: StdioCollector {
            onStreamFinished: {
                root.runningTask = ""
                // Hide form on success
                root.showAddForm = false
                root.newAppName = ""
                root.newAppCmd = ""
                
                // Refresh list
                queryAutostarts.running = false
                queryAutostarts.running = true
            }
        }
    }

    function runAction(task, cmd) {
        root.runningTask = task
        autostartAction.running = false
        autostartAction.command = cmd
        autostartAction.running = true
    }

    // Dynamic query of autostart programs via Python parser
    Process {
        id: queryAutostarts
        command: ["python3", "-c", "import os, glob, json\nautostarts = []\nos.makedirs(os.path.expanduser('~/.config/autostart'), exist_ok=True)\nfor path in glob.glob(os.path.expanduser('~/.config/autostart/*.desktop')):\n    name = os.path.basename(path)\n    content = {}\n    enabled = True\n    with open(path, 'r') as f:\n        for line in f:\n            if '=' in line:\n                parts = line.strip().split('=', 1)\n                if len(parts) == 2:\n                    content[parts[0].strip()] = parts[1].strip()\n    if content.get('X-GNOME-Autostart-enabled') == 'false' or content.get('Hidden') == 'true' or content.get('NoDisplay') == 'true':\n        enabled = False\n    autostarts.append({\n        'filename': name,\n        'name': content.get('Name', name.replace('.desktop', '')),\n        'comment': content.get('Comment', 'No description'),\n        'exec': content.get('Exec', ''),\n        'enabled': enabled\n    })\nprint(json.dumps(autostarts))"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                autostartModel.clear()
                try {
                    let list = JSON.parse(text.trim())
                    list.forEach(item => {
                        autostartModel.append(item)
                    })
                } catch (e) {
                    console.log("Error parsing autostart files: " + e)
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

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "Startup Applications Manager"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }
                Item { Layout.fillWidth: true }
                
                // Add Custom App Button
                Rectangle {
                    height: 28; width: 120; radius: 6
                    color: root.showAddForm ? Theme.redBg : Theme.bgTertiary
                    border.color: root.showAddForm ? Theme.red : Theme.border
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: root.showAddForm ? "Cancel Form" : "+ Add Program"
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                    TapHandler {
                        onTapped: root.showAddForm = !root.showAddForm
                    }
                }
            }

            // ADD STARTUP PROGRAM FORM (Glassmorphism inspired overlay)
            Rectangle {
                Layout.fillWidth: true
                height: 180
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.red
                border.width: 1
                visible: root.showAddForm

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    Text { text: "Register New Startup App"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }

                    RowLayout {
                        spacing: 12
                        Layout.fillWidth: true
                        
                        // Name Input
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text { text: "Name"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Rectangle {
                                Layout.fillWidth: true; height: 30; radius: 5; color: Theme.bgSecondary; border.color: nameInput.activeFocus ? Theme.red : Theme.border; border.width: 1
                                TextInput {
                                    id: nameInput; anchors.fill: parent; anchors.margins: 8; font.pixelSize: 10; font.family: Theme.fontFamily; color: Theme.fg; clip: true
                                    onTextChanged: root.newAppName = text
                                }
                            }
                        }

                        // Command Input
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text { text: "Command / Binary"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            Rectangle {
                                Layout.fillWidth: true; height: 30; radius: 5; color: Theme.bgSecondary; border.color: cmdInput.activeFocus ? Theme.red : Theme.border; border.width: 1
                                TextInput {
                                    id: cmdInput; anchors.fill: parent; anchors.margins: 8; font.pixelSize: 10; font.family: Theme.fontFamily; color: Theme.fg; clip: true
                                    onTextChanged: root.newAppCmd = text
                                }
                            }
                        }
                    }

                    // Comment Description
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Text { text: "Description (Optional)"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        Rectangle {
                            Layout.fillWidth: true; height: 30; radius: 5; color: Theme.bgSecondary; border.color: descInput.activeFocus ? Theme.red : Theme.border; border.width: 1
                            TextInput {
                                id: descInput; anchors.fill: parent; anchors.margins: 8; font.pixelSize: 10; font.family: Theme.fontFamily; color: Theme.fg; clip: true; text: "Custom Startup Program"
                                onTextChanged: root.newAppComment = text
                            }
                        }
                    }

                    // Save Button
                    Rectangle {
                        Layout.alignment: Qt.AlignRight
                        height: 28; width: 100; radius: 5
                        color: (root.newAppName && root.newAppCmd) ? Theme.redBg : Theme.bgSecondary
                        border.color: (root.newAppName && root.newAppCmd) ? Theme.red : Theme.border
                        border.width: 1
                        opacity: (root.newAppName && root.newAppCmd) ? 1.0 : 0.4

                        Text {
                            anchors.centerIn: parent; text: "Save Entry"; font.pixelSize: 10; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily
                        }

                        TapHandler {
                            enabled: root.newAppName !== "" && root.newAppCmd !== ""
                            onTapped: {
                                let fName = root.newAppName.toLowerCase().replace(/\s+/g, "_") + ".desktop"
                                let pyCmd = "import os\npath = os.path.expanduser('~/.config/autostart/" + fName + "')\nwith open(path, 'w') as f:\n    f.write('[Desktop Entry]\\nType=Application\\nName=" + root.newAppName + "\\nExec=" + root.newAppCmd + "\\nComment=" + root.newAppComment + "\\nTerminal=false\\n')"
                                root.runAction("add", ["python3", "-c", pyCmd])
                            }
                        }
                    }
                }
            }

            // LIST OF CURRENT APPLICATIONS
            Text {
                text: "Startup Apps (" + autostartModel.count + " Registered)"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            ListView {
                id: appsList
                Layout.fillWidth: true
                height: Math.max(200, autostartModel.count * 64)
                spacing: 10
                clip: true
                model: autostartModel
                boundsBehavior: Flickable.StopAtBounds
                
                delegate: Rectangle {
                    width: appsList.width
                    height: 56
                    radius: 8
                    color: Theme.bgTertiary
                    border.color: model.enabled ? Theme.red : Theme.border
                    border.width: 1
                    opacity: model.enabled ? 1.0 : 0.6

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 12

                        // Icon
                        Rectangle {
                            width: 32; height: 32; radius: 6
                            color: model.enabled ? Theme.redBg : Theme.bgSecondary
                            Text {
                                anchors.centerIn: parent
                                text: "󰛓"
                                font.pixelSize: 16
                                color: model.enabled ? Theme.red : Theme.fgMuted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text { text: model.name; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: model.comment; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { text: "Exec: " + model.exec; font.pixelSize: 8; color: Theme.fgDark; font.family: Theme.fontFamily; elide: Text.ElideRight; Layout.fillWidth: true }
                        }

                        // Rule Delete Button
                        Text {
                            text: "✕"
                            font.pixelSize: 12
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            Layout.rightMargin: 6
                            
                            TapHandler {
                                onTapped: {
                                    root.runAction("delete", ["rm", "-f", "/home/sekkei/.config/autostart/" + model.filename])
                                }
                            }
                        }

                        // Toggle Switch
                        Rectangle {
                            width: 36; height: 18; radius: 9
                            color: model.enabled ? Theme.redBg : Theme.bgSecondary
                            border.color: model.enabled ? Theme.red : Theme.border
                            border.width: 1

                            Rectangle {
                                x: model.enabled ? 20 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14; height: 14; radius: 7
                                color: model.enabled ? Theme.red : Theme.fgDark
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            
                            TapHandler {
                                onTapped: {
                                    let nextState = !model.enabled
                                    let pyCode = "import sys, os\npath = os.path.expanduser('~/.config/autostart/" + model.filename + "')\nlines = []\nwith open(path, 'r') as f:\n    lines = f.readlines()\nnew_lines = []\nhas_key = False\nfor line in lines:\n    if line.startswith('X-GNOME-Autostart-enabled'):\n        new_lines.append('X-GNOME-Autostart-enabled=" + (nextState ? "true" : "false") + "\\n')\n        has_key = True\n    elif line.startswith('Hidden') or line.startswith('NoDisplay'):\n        continue\n    else:\n        new_lines.append(line)\nif not has_key:\n    new_lines.append('X-GNOME-Autostart-enabled=" + (nextState ? "true" : "false") + "\\n')\nwith open(path, 'w') as f:\n    f.writelines(new_lines)"
                                    root.runAction("toggle", ["python3", "-c", pyCode])
                                }
                            }
                        }
                    }
                }
            }

            Item { height: 20 }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics


    Scrollbar {


        target: pageFlickable


        topMargin: 80


    }
}
