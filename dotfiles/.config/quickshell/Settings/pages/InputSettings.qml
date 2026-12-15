import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property real sensitivity: 0.0
    property string accelProfile: "default"
    property int repeatDelay: 600
    property int repeatRate: 25
    
    property bool touchpadDetected: false
    property string touchpadName: ""
    property bool touchpadEnabled: true
    property bool naturalScroll: false
    property bool tapToClick: true

    property string keyboardLayout: "us"
    property string keyboardKeymap: "English (US)"
    property string keyboardName: ""

    Process {
        id: inputAction
        stdout: StdioCollector {
            onStreamFinished: {
                queryTimer.running = true
            }
        }
    }

    function runAction(cmd) {
        inputAction.running = false
        inputAction.command = cmd
        inputAction.running = true
    }

    // Refresh state
    Timer {
        id: queryTimer
        interval: 100
        running: false
        repeat: false
        onTriggered: queryProcess.start()
    }

    Process {
        id: queryProcess
        command: ["sh", "-c", "hyprctl getoption input:sensitivity -j && echo '---' && hyprctl getoption input:accel_profile -j && echo '---' && hyprctl getoption input:repeat_delay -j && echo '---' && hyprctl getoption input:repeat_rate -j && echo '---' && hyprctl devices -j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parts = text.split("---")
                    if (parts.length < 5) return

                    // 1. Sensitivity
                    let sensObj = JSON.parse(parts[0].trim())
                    root.sensitivity = sensObj.float

                    // 2. Accel Profile
                    let accelObj = JSON.parse(parts[1].trim())
                    root.accelProfile = accelObj.str === "[[EMPTY]]" ? "default" : accelObj.str

                    // 3. Repeat Delay
                    let delayObj = JSON.parse(parts[2].trim())
                    root.repeatDelay = delayObj.int

                    // 4. Repeat Rate
                    let rateObj = JSON.parse(parts[3].trim())
                    root.repeatRate = rateObj.int

                    // 5. Devices list
                    let devicesObj = JSON.parse(parts[4].trim())
                    
                    // Touchpad detection
                    let touchpad = null
                    if (devicesObj.mice) {
                        devicesObj.mice.forEach(m => {
                            if (m.name.toLowerCase().includes("touchpad") || m.name.toLowerCase().includes("synaptics") || m.name.toLowerCase().includes("glidepoint")) {
                                touchpad = m
                            }
                        })
                    }
                    if (touchpad) {
                        root.touchpadDetected = true
                        root.touchpadName = touchpad.name
                    } else {
                        root.touchpadDetected = false
                    }

                    // Main Keyboard details
                    let mainKb = null
                    if (devicesObj.keyboards) {
                        devicesObj.keyboards.forEach(k => {
                            if (k.main) mainKb = k
                        })
                        if (!mainKb && devicesObj.keyboards.length > 0) {
                            mainKb = devicesObj.keyboards[0]
                        }
                    }
                    if (mainKb) {
                        root.keyboardLayout = mainKb.layout
                        root.keyboardKeymap = mainKb.active_keymap
                        root.keyboardName = mainKb.name
                    }
                } catch (e) {
                    console.log("Error parsing devices options: " + e)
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

            Text {
                text: "Devices & Input Settings"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // MOUSE SETTINGS SECTION
            Text {
                text: "Mouse Customization"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 160
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Sensitivity Slider
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Pointer Speed (Sensitivity)"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Item { Layout.fillWidth: true }
                            Text { text: root.sensitivity.toFixed(2); font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                        }
                        Slider {
                            Layout.fillWidth: true
                            from: -1.0
                            to: 1.0
                            value: root.sensitivity
                            onMoved: (val) => {
                                root.sensitivity = val
                                root.runAction(["hyprctl", "eval", 'hl.config({ input = { sensitivity = ' + val.toFixed(2) + ' } })'])
                            }
                        }
                    }

                    // Accel Profile
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text { text: "Acceleration Profile"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        RowLayout {
                            spacing: 8
                            Repeater {
                                model: ["default", "flat", "adaptive"]
                                delegate: Rectangle {
                                    width: 100
                                    height: 30
                                    radius: 6
                                    color: root.accelProfile === modelData ? Theme.redBg : Theme.bgSecondary
                                    border.color: root.accelProfile === modelData ? Theme.red : Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.toUpperCase()
                                        font.pixelSize: 10
                                        font.bold: root.accelProfile === modelData
                                        color: root.accelProfile === modelData ? Theme.fg : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.accelProfile = modelData
                                            let profile = modelData === "default" ? "[[EMPTY]]" : modelData
                                            root.runAction(["hyprctl", "eval", 'hl.config({ input = { accel_profile = "' + profile + '" } }})'])
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // TOUCHPAD SECTION
            Text {
                text: "Touchpad & Gestures"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: root.touchpadDetected ? 180 : 80
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14
                    visible: root.touchpadDetected

                    // Touchpad Toggle
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Touchpad Status"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: "Enable or disable your built-in pointer device"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 40; height: 20; radius: 10
                            color: root.touchpadEnabled ? Theme.redBg : Theme.bgSecondary
                            border.color: root.touchpadEnabled ? Theme.red : Theme.border
                            border.width: 1
                            Rectangle {
                                x: root.touchpadEnabled ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: root.touchpadEnabled ? Theme.red : Theme.fgDark
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            TapHandler {
                                onTapped: {
                                    root.touchpadEnabled = !root.touchpadEnabled
                                    root.runAction(["hyprctl", "eval", 'hl.device({ name = "' + root.touchpadName + '", enabled = ' + (root.touchpadEnabled ? "true" : "false") + ' })'])
                                }
                            }
                        }
                    }

                    // Natural Scroll Toggle
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Natural Scrolling"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: "Reverse direction to pull content up or down"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 40; height: 20; radius: 10
                            color: root.naturalScroll ? Theme.redBg : Theme.bgSecondary
                            border.color: root.naturalScroll ? Theme.red : Theme.border
                            border.width: 1
                            Rectangle {
                                x: root.naturalScroll ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: root.naturalScroll ? Theme.red : Theme.fgDark
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            TapHandler {
                                onTapped: {
                                    root.naturalScroll = !root.naturalScroll
                                    root.runAction(["hyprctl", "eval", 'hl.config({ input = { touchpad = { natural_scroll = ' + (root.naturalScroll ? "true" : "false") + ' } } })'])
                                }
                            }
                        }
                    }

                    // Tap to Click
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Tap to Click"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: "Tap on touchpad surface to trigger clicks"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 40; height: 20; radius: 10
                            color: root.tapToClick ? Theme.redBg : Theme.bgSecondary
                            border.color: root.tapToClick ? Theme.red : Theme.border
                            border.width: 1
                            Rectangle {
                                x: root.tapToClick ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: root.tapToClick ? Theme.red : Theme.fgDark
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            TapHandler {
                                onTapped: {
                                    root.tapToClick = !root.tapToClick
                                    root.runAction(["hyprctl", "eval", 'hl.config({ input = { touchpad = { tap_to_click = ' + (root.tapToClick ? "true" : "false") + ' } } })'])
                                }
                            }
                        }
                    }
                }

                // Touchpad Not Detected Message
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 12
                    visible: !root.touchpadDetected
                    Text { text: "󰍽"; font.pixelSize: 22; color: Theme.fgMuted }
                    ColumnLayout {
                        spacing: 2
                        Text { text: "No Touchpad Detected"; font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        Text { text: "Touchpad settings are unavailable on this hardware."; font.pixelSize: 10; color: Theme.fgDark; font.family: Theme.fontFamily }
                    }
                }
            }

            // KEYBOARD SECTION
            Text {
                text: "Keyboard Options"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 180
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Repeat Delay
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Repeat Delay (ms)"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Item { Layout.fillWidth: true }
                            Text { text: root.repeatDelay + " ms"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                        }
                        Slider {
                            Layout.fillWidth: true
                            from: 100
                            to: 1000
                            value: root.repeatDelay
                            onMoved: (val) => {
                                let rounded = Math.round(val)
                                root.repeatDelay = rounded
                                root.runAction(["hyprctl", "eval", 'hl.config({ input = { repeat_delay = ' + rounded + ' } })'])
                            }
                        }
                    }

                    // Repeat Rate
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Repeat Rate (Hz)"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Item { Layout.fillWidth: true }
                            Text { text: root.repeatRate + " Hz"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                        }
                        Slider {
                            Layout.fillWidth: true
                            from: 10
                            to: 100
                            value: root.repeatRate
                            onMoved: (val) => {
                                let rounded = Math.round(val)
                                root.repeatRate = rounded
                                root.runAction(["hyprctl", "eval", 'hl.config({ input = { repeat_rate = ' + rounded + ' } })'])
                            }
                        }
                    }

                    // Keyboard layout switcher / details
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Keyboard Layout"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: root.keyboardName ? "Device: " + root.keyboardName : "No keyboard detected"; font.pixelSize: 9; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        
                        // Active Keymap Label
                        Rectangle {
                            height: 26; width: 140; radius: 5
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: root.keyboardKeymap + " (" + root.keyboardLayout.toUpperCase() + ")"
                                font.pixelSize: 10
                                color: Theme.fg
                                font.bold: true
                                font.family: Theme.fontFamily
                            }
                            
                            TapHandler {
                                onTapped: {
                                    if (root.keyboardName) {
                                        // Cycle layout switcher
                                        root.runAction(["hyprctl", "switchxkblayout", root.keyboardName, "next"])
                                    }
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
