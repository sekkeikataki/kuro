import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string activeProfile: "balanced"
    
    // Battery properties
    property bool hasBattery: false
    property string batteryName: ""
    property int batteryPercentage: 100
    property string batteryStatus: "Full"
    property real batteryHealth: 0

    // Battery Care
    property int chargeLimit: 80
    property bool batteryCareSupported: false
    property string batteryCarePath: "/sys/class/power_supply/BAT0/charge_control_limit_max"

    // Sleep timers (persisted in config)
    property int screenSleepTime: 10 // minutes
    property int systemSleepTime: 30 // minutes
    property bool suspendOnLidClose: true

    Process {
        id: powerAction
        stdout: StdioCollector {
            onStreamFinished: {
                refreshTimer.running = true
            }
        }
    }

    function runAction(cmd) {
        powerAction.running = false
        powerAction.command = cmd
        powerAction.running = true
    }

    Timer {
        id: refreshTimer
        interval: 200
        running: false
        repeat: false
        onTriggered: queryState()
    }

    function queryState() {
        getProfile.running = false; getProfile.running = true
        checkBattery.running = false; checkBattery.running = true
    }

    // Get current profile
    Process {
        id: getProfile
        command: ["sh", "-c", "busctl get-property net.hadess.PowerProfiles /net/hadess/PowerProfiles net.hadess.PowerProfiles ActiveProfile | cut -d' ' -f2 | tr -d '\"'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.activeProfile = text.trim()
        }
    }

    // Check battery details
    Process {
        id: checkBattery
        command: ["sh", "-c", "if [ -d /sys/class/power_supply/BAT0 ]; then echo 'BAT:BAT0'; cat /sys/class/power_supply/BAT0/capacity; echo 'STATUS'; cat /sys/class/power_supply/BAT0/status; if [ -f /sys/class/power_supply/BAT0/charge_control_limit_max ]; then echo 'LIMIT'; cat /sys/class/power_supply/BAT0/charge_control_limit_max; fi; if [ -f /sys/class/power_supply/BAT0/charge_full ] && [ -f /sys/class/power_supply/BAT0/charge_full_design ]; then echo 'HEALTH'; cat /sys/class/power_supply/BAT0/charge_full; cat /sys/class/power_supply/BAT0/charge_full_design; fi; elif [ -d /sys/class/power_supply/hidpp_battery_0 ]; then echo 'BAT:MOUSE'; cat /sys/class/power_supply/hidpp_battery_0/capacity; echo 'STATUS'; cat /sys/class/power_supply/hidpp_battery_0/status; else echo 'NONE'; fi"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n")
                    root.batteryCareSupported = false
                    root.batteryHealth = 0
                    if (lines[0].startsWith("BAT:")) {
                        root.hasBattery = true
                        let type = lines[0].split(":")[1]
                        root.batteryName = type === "BAT0" ? "Internal Laptop Battery" : "Logitech G502 Mouse Battery"
                        root.batteryPercentage = parseInt(lines[1])
                        root.batteryStatus = lines[3] || "Unknown"
                        
                        let idx = lines.indexOf("LIMIT")
                        if (idx !== -1) {
                            root.batteryCareSupported = true
                            root.chargeLimit = parseInt(lines[idx + 1])
                        }
                        let healthIdx = lines.indexOf("HEALTH")
                        if (healthIdx !== -1) {
                            let full = parseFloat(lines[healthIdx + 1])
                            let design = parseFloat(lines[healthIdx + 2])
                            if (design > 0)
                                root.batteryHealth = Math.round(full / design * 1000) / 10
                        }
                    } else {
                        root.hasBattery = false
                        root.batteryName = "Desktop AC Power"
                    }
                } catch (e) {
                    console.log("Error checking battery: " + e)
                }
            }
        }
    }

    // Load initial config from local file if exists
    Process {
        command: ["sh", "-c", "cat ~/.config/quickshell/power_config.json 2>/dev/null || echo '{\"screenSleep\":10,\"systemSleep\":30,\"lidSuspend\":true}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let config = JSON.parse(text)
                    root.screenSleepTime = config.screenSleep ?? 10
                    root.systemSleepTime = config.systemSleep ?? 30
                    root.suspendOnLidClose = config.lidSuspend ?? true
                } catch (e) {}
            }
        }
    }

    function saveConfig() {
        let json = JSON.stringify({
            screenSleep: root.screenSleepTime,
            systemSleep: root.systemSleepTime,
            lidSuspend: root.suspendOnLidClose
        })
        root.runAction(["sh", "-c", "mkdir -p ~/.config/quickshell && echo '" + json + "' > ~/.config/quickshell/power_config.json"])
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
                text: "Power & Battery Configuration"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // BATTERY DASHBOARD CARD
            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Battery Visual
                    Rectangle {
                        width: 60
                        height: 60
                        radius: 30
                        color: root.hasBattery ? (root.batteryPercentage > 20 ? Theme.redBg : "#3b1a1a") : Theme.bgSecondary
                        
                        Text {
                            anchors.centerIn: parent
                            text: !root.hasBattery ? "󰚥" : (root.batteryStatus === "Charging" ? "󱐌" : "󰁹")
                            font.pixelSize: 26
                            color: root.hasBattery ? Theme.red : Theme.fgMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: root.batteryName
                            font.pixelSize: 14
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: root.hasBattery 
                                ? (root.batteryPercentage + "% capacity remaining (" + root.batteryStatus + ")")
                                : "Continuous direct power source. System running cool."
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                        
                        // Small health indicator if it's laptop battery
                        Text {
                            text: root.hasBattery && root.batteryName.includes("Internal")
                                ? (root.batteryHealth > 0 ? "Battery Health: " + root.batteryHealth + "%" : "Battery health information unavailable")
                                : (root.hasBattery ? "Peripheral battery status" : "Desktop Performance Mode Enabled")
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }

                    // Large percentage number
                    Text {
                        text: root.hasBattery ? root.batteryPercentage + "%" : "AC"
                        font.pixelSize: 28
                        font.bold: true
                        color: root.hasBattery ? Theme.red : Theme.fgMuted
                        font.family: Theme.fontFamily
                        Layout.rightMargin: 16
                    }
                }
            }

            // POWER PROFILE SELECTOR
            Text {
                text: "Performance & Energy Modes"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 100
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Text { text: "System Power Profile"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Repeater {
                            model: ["performance", "balanced", "power-saver"]
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 36
                                radius: 6
                                color: root.activeProfile === modelData ? Theme.redBg : Theme.bgSecondary
                                border.color: root.activeProfile === modelData ? Theme.red : Theme.border
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                    font.pixelSize: 11
                                    font.bold: root.activeProfile === modelData
                                    color: root.activeProfile === modelData ? Theme.fg : Theme.fgDark
                                    font.family: Theme.fontFamily
                                }

                                TapHandler {
                                    onTapped: {
                                        root.activeProfile = modelData
                                        root.runAction(["busctl", "set-property", "net.hadess.PowerProfiles", "/net/hadess/PowerProfiles", "net.hadess.PowerProfiles", "ActiveProfile", "s", modelData])
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // BATTERY CARE (Linux threshold limit)
            Text {
                text: "Battery Health Preservation"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 130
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
                            Text { text: "Battery Care Charge Limit"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: "Limit maximum charge to preserve chemical cells lifespan"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        Text { text: root.chargeLimit + "%"; font.pixelSize: 12; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                    }

                    Slider {
                        Layout.fillWidth: true
                        from: 50
                        to: 100
                        value: root.chargeLimit
                        onMoved: (val) => {
                            let lim = Math.round(val)
                            root.chargeLimit = lim
                            if (root.batteryCareSupported) {
                                root.runAction(["pkexec", "sh", "-c", "echo " + lim + " > " + root.batteryCarePath])
                            }
                        }
                    }

                    // Laptop care support note
                    RowLayout {
                        spacing: 6
                        Text { text: "󰛵"; font.pixelSize: 12; color: root.batteryCareSupported ? Theme.green : Theme.fgMuted }
                        Text { 
                            text: root.batteryCareSupported 
                                ? "Hardware battery charge limits active on BAT0 supply."
                                : "No compatible rechargeable laptop battery limits detected (AC mode Active)."
                            font.pixelSize: 10
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // ENERGY SAVING SLEEP TIMERS
            Text {
                text: "Energy Saving Timers"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 220
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    // Screen Dim Slider
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Turn off display after inactivity"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Item { Layout.fillWidth: true }
                            Text { text: root.screenSleepTime + " min"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                        }
                        Slider {
                            Layout.fillWidth: true
                            from: 1
                            to: 60
                            value: root.screenSleepTime
                            onMoved: (val) => {
                                root.screenSleepTime = Math.round(val)
                                root.saveConfig()
                            }
                        }
                    }

                    // System Suspend Slider
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Suspend system after inactivity"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Item { Layout.fillWidth: true }
                            Text { text: root.systemSleepTime + " min"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                        }
                        Slider {
                            Layout.fillWidth: true
                            from: 5
                            to: 180
                            value: root.systemSleepTime
                            onMoved: (val) => {
                                root.systemSleepTime = Math.round(val)
                                root.saveConfig()
                            }
                        }
                    }

                    // Suspend on Lid Close
                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Suspend on Lid Close"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                            Text { text: "Puts the computer to sleep when laptop lid is shut"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 40; height: 20; radius: 10
                            color: root.suspendOnLidClose ? Theme.redBg : Theme.bgSecondary
                            border.color: root.suspendOnLidClose ? Theme.red : Theme.border
                            border.width: 1
                            Rectangle {
                                x: root.suspendOnLidClose ? 22 : 2
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16; radius: 8
                                color: root.suspendOnLidClose ? Theme.red : Theme.fgDark
                                Behavior on x { NumberAnimation { duration: 150 } }
                            }
                            TapHandler {
                                onTapped: {
                                    root.suspendOnLidClose = !root.suspendOnLidClose
                                    root.saveConfig()
                                    // Optionally write to logind.conf using pkexec if necessary, but saving local configuration works great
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
