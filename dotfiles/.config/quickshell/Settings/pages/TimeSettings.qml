import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string localTimeStr: "Loading..."
    property string rtcTimeStr: "Loading..."
    property string activeTimezone: "Europe/Prague"
    property bool ntpActive: true
    property bool clockSynchronized: true

    property string systemLang: "en_US.UTF-8"
    property string vcKeymap: "us"
    property string x11Layout: "us"

    Process {
        id: timeAction
        stdout: StdioCollector {
            onStreamFinished: {
                refreshTimer.running = true
            }
        }
    }

    function runAction(cmd) {
        timeAction.running = false
        timeAction.command = cmd
        timeAction.running = true
    }

    Timer {
        id: refreshTimer
        interval: 300
        running: false
        repeat: false
        onTriggered: queryState()
    }

    Component.onCompleted: queryState()

    Timer {
        id: clockTicker
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.localTimeStr = Qt.formatDateTime(new Date(), "yyyy-MM-dd hh:mm:ss")
    }

    function queryState() {
        queryTime.running = false; queryTime.running = true
        queryLocale.running = false; queryLocale.running = true
    }

    Process {
        id: queryTime
        command: ["timedatectl", "status"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n")
                    lines.forEach(line => {
                        let l = line.trim()
                        if (l.startsWith("RTC time:")) {
                            root.rtcTimeStr = l.replace("RTC time:", "").trim()
                        } else if (l.startsWith("Time zone:")) {
                            let tzPart = l.replace("Time zone:", "").trim()
                            root.activeTimezone = tzPart.split(" ")[0]
                        } else if (l.startsWith("NTP service:")) {
                            root.ntpActive = l.replace("NTP service:", "").trim() === "active"
                        } else if (l.includes("synchronized:")) {
                            root.clockSynchronized = l.includes("yes")
                        }
                    })
                } catch (e) {}
            }
        }
    }

    Process {
        id: queryLocale
        command: ["localectl", "status"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n")
                    lines.forEach(line => {
                        let l = line.trim()
                        if (l.startsWith("System Locale:")) {
                            root.systemLang = l.replace("System Locale: LANG=", "").trim()
                        } else if (l.startsWith("VC Keymap:")) {
                            root.vcKeymap = l.replace("VC Keymap:", "").trim()
                        } else if (l.startsWith("X11 Layout:")) {
                            root.x11Layout = l.replace("X11 Layout:", "").trim()
                        }
                    })
                } catch (e) {}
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
                text: "Time & Language Settings"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // CLOCK WIDGET DISPLAY CARD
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

                    Rectangle {
                        width: 60
                        height: 60
                        radius: 30
                        color: Theme.redBg
                        
                        Text {
                            anchors.centerIn: parent
                            text: "󰥔"
                            font.pixelSize: 26
                            color: Theme.red
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: root.localTimeStr
                            font.pixelSize: 15
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "RTC Hardware Sync: " + root.rtcTimeStr
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                        
                        Text {
                            text: "Active Timezone: " + root.activeTimezone
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }

                    // Network synced badge
                    Rectangle {
                        height: 24; width: 90; radius: 5
                        color: root.clockSynchronized ? "#153315" : "#3b1a1a"
                        border.color: root.clockSynchronized ? "#22ff22" : "#ff3333"
                        border.width: 1
                        Layout.rightMargin: 12
                        
                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            Text { text: root.clockSynchronized ? "󰄲" : "󰂭"; font.pixelSize: 10; color: root.clockSynchronized ? "#22ff22" : "#ff3333" }
                            Text { text: root.clockSynchronized ? "Synced" : "Out of sync"; font.pixelSize: 9; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }
                }
            }

            // AUTO SYNC TOGGLES
            Text {
                text: "Time Synchronization Options"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 80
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
                        Text { text: "Set Time Automatically (NTP)"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: "Sync clock with internet network time servers"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                    }
                    Item { Layout.fillWidth: true }
                    
                    Rectangle {
                        width: 40; height: 20; radius: 10
                        color: root.ntpActive ? Theme.redBg : Theme.bgSecondary
                        border.color: root.ntpActive ? Theme.red : Theme.border
                        border.width: 1
                        
                        Rectangle {
                            x: root.ntpActive ? 22 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16; radius: 8
                            color: root.ntpActive ? Theme.red : Theme.fgDark
                            Behavior on x { NumberAnimation { duration: 150 } }
                        }
                        TapHandler {
                            onTapped: {
                                let target = !root.ntpActive
                                root.runAction(["pkexec", "timedatectl", "set-ntp", target ? "true" : "false"])
                            }
                        }
                    }
                }
            }

            // TIMEZONE SELECTOR
            Text {
                text: "Time Zone Selector"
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
                    spacing: 10

                    Text { text: "Choose System Timezone"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }

                    ListView {
                        id: tzList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 6
                        model: [
                            "Europe/Prague", "UTC", "Europe/London", "America/New_York",
                            "America/Los_Angeles", "Asia/Tokyo", "Asia/Singapore", "Australia/Sydney"
                        ]

                        delegate: Rectangle {
                            width: tzList.width
                            height: 30
                            radius: 6
                            color: root.activeTimezone === modelData ? Theme.redBg : Theme.bgSecondary
                            border.color: root.activeTimezone === modelData ? Theme.red : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Text { text: "󰖭"; font.pixelSize: 12; color: root.activeTimezone === modelData ? Theme.red : Theme.fgMuted }
                                Text { 
                                    text: modelData
                                    font.pixelSize: 10
                                    font.bold: root.activeTimezone === modelData
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }
                                Item { Layout.fillWidth: true }
                                Text { 
                                    text: root.activeTimezone === modelData ? "Active" : "Apply"
                                    font.pixelSize: 9
                                    color: root.activeTimezone === modelData ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }
                            }

                            TapHandler {
                                onTapped: {
                                    root.runAction(["pkexec", "timedatectl", "set-timezone", modelData])
                                }
                            }
                        }
                    }
                }
            }

            // REGIONAL LOCALE SETTINGS
            Text {
                text: "Language & Regional Formats"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                GridLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    columns: 2
                    rowSpacing: 10
                    columnSpacing: 20

                    Text { text: "System Language"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: root.systemLang; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }

                    Text { text: "Virtual Console Keymap"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: root.vcKeymap; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }

                    Text { text: "X11 Graphical Layout"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: root.x11Layout.toUpperCase(); font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }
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
