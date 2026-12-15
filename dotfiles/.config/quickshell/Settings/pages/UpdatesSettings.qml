import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property bool checking: false
    property bool checkupdatesAvailable: true
    property string lastCheckTime: "Never"
    property int totalCount: 0

    readonly property string timestampFile: "~/.config/quickshell/updates_last_check"

    ListModel { id: pacmanModel }
    ListModel { id: aurModel }

    readonly property var criticalPackages: ["linux", "linux-zen", "linux-lts", "linux-hardened", "systemd", "mesa", "nvidia-dkms", "nvidia", "nvidia-open-dkms", "glibc"]

    function isCritical(name) {
        return criticalPackages.indexOf(name) >= 0
    }

    function saveTimestamp() {
        let now = new Date()
        let stamp = now.toLocaleString(Qt.locale(), "yyyy-MM-dd hh:mm:ss")
        root.lastCheckTime = stamp
        saveProc.running = false
        saveProc.command = ["sh", "-c", "echo '" + stamp + "' > " + root.timestampFile]
        saveProc.running = true
    }

    function checkForUpdates() {
        root.checking = true
        pacmanModel.clear()
        aurModel.clear()
        root.totalCount = 0
        checkPacman.running = false
        checkPacman.running = true
    }

    // Load last check timestamp on startup
    Process {
        id: loadTimestamp
        command: ["sh", "-c", "cat " + root.timestampFile + " 2>/dev/null || echo Never"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let t = text.trim()
                if (t !== "") root.lastCheckTime = t
            }
        }
    }

    // Save timestamp
    Process {
        id: saveProc
        stdout: StdioCollector { onStreamFinished: {} }
    }

    // Check if checkupdates is installed
    Process {
        id: whichCheckupdates
        command: ["sh", "-c", "command -v checkupdates >/dev/null 2>&1 && echo yes || echo no"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.checkupdatesAvailable = text.trim() === "yes"
            }
        }
    }

    // Check pacman updates
    Process {
        id: checkPacman
        command: ["sh", "-c", "checkupdates 2>/dev/null; true"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                pacmanModel.clear()
                let lines = text.trim().split("\n")
                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim()
                    if (line === "") continue
                    // Format: package oldversion -> newversion
                    let parts = line.split(/\s+/)
                    if (parts.length >= 4 && parts[parts.length - 2] === "->") {
                        let name = parts[0]
                        let oldVer = parts[1]
                        let newVer = parts[parts.length - 1]
                        pacmanModel.append({
                            name: name,
                            oldVersion: oldVer,
                            newVersion: newVer,
                            critical: root.isCritical(name)
                        })
                    }
                }
                root.totalCount = pacmanModel.count
                root.saveTimestamp()
                // Now check AUR
                checkAur.running = false
                checkAur.running = true
            }
        }
    }

    // Check AUR updates
    Process {
        id: checkAur
        command: ["sh", "-c", "yay -Qua 2>/dev/null; true"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                aurModel.clear()
                let lines = text.trim().split("\n")
                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim()
                    if (line === "") continue
                    let parts = line.split(/\s+/)
                    if (parts.length >= 4 && parts[parts.length - 2] === "->") {
                        let name = parts[0]
                        let oldVer = parts[1]
                        let newVer = parts[parts.length - 1]
                        aurModel.append({
                            name: name,
                            oldVersion: oldVer,
                            newVersion: newVer,
                            critical: false
                        })
                    }
                }
                root.totalCount = pacmanModel.count + aurModel.count
                root.checking = false
            }
        }
    }

    // Run system update in terminal
    Process {
        id: updateProc
        command: ["kitty", "-e", "bash", "-c", "yay -Syu; echo; echo Done. Press Enter to close.; read"]
        stdout: StdioCollector {
            onStreamFinished: {
                // Re-check after update finishes
                root.checkForUpdates()
            }
        }
    }

    // Auto-refresh timer (30 minutes)
    Timer {
        id: autoRefresh
        interval: 1800000
        running: root.visible
        repeat: true
        onTriggered: root.checkForUpdates()
    }

    // Initial check on load
    Component.onCompleted: {
        if (root.checkupdatesAvailable) {
            root.checkForUpdates()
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

            // Title row with badge
            RowLayout {
                spacing: 12

                Text {
                    text: "System Updates"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                // Update count badge
                Rectangle {
                    visible: root.totalCount > 0
                    implicitWidth: badgeText.implicitWidth + 14
                    height: 20
                    radius: 10
                    color: Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: root.totalCount.toString()
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }
                }

                // Checking spinner indicator
                Text {
                    visible: root.checking
                    text: "Checking..."
                    font.pixelSize: 10
                    font.italic: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }
            }

            // Last Check Card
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
                        color: Theme.bgSecondary

                        Text {
                            anchors.centerIn: parent
                            text: "󰥔"
                            font.pixelSize: 20
                            color: Theme.fgMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Last Checked"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }
                        Text {
                            text: root.lastCheckTime
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                    }

                    // Check for Updates button
                    Rectangle {
                        width: 140
                        height: 32
                        radius: 8
                        color: checkBtnMouse.pressed ? Theme.bgTertiary : Theme.bgSecondary
                        border.color: root.checking ? Theme.fgDark : Theme.border
                        border.width: 1
                        opacity: root.checking ? 0.5 : 1.0

                        Text {
                            anchors.centerIn: parent
                            text: root.checking ? "  Checking..." : "  Check Now"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        MouseArea {
                            id: checkBtnMouse
                            anchors.fill: parent
                            enabled: !root.checking
                            onClicked: {
                                if (root.checkupdatesAvailable) {
                                    root.checkForUpdates()
                                }
                            }
                        }
                    }
                }
            }

            // Fallback warning if checkupdates not installed
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 10
                color: "#2a1a00"
                border.color: Theme.yellow
                border.width: 1
                visible: !root.checkupdatesAvailable

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    Text {
                        text: "⚠"
                        font.pixelSize: 18
                        color: Theme.yellow
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text {
                            text: "checkupdates not found"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.yellow
                            font.family: Theme.fontFamily
                        }
                        Text {
                            text: "Install pacman-contrib:  sudo pacman -S pacman-contrib"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // System Update Button (prominent)
            Rectangle {
                Layout.fillWidth: true
                height: 48
                radius: 10
                color: root.totalCount > 0 ? (updateBtnMouse.pressed ? "#991b1b" : "#7f1d1d") : Theme.bgSecondary
                border.color: root.totalCount > 0 ? Theme.red : Theme.border
                border.width: 1
                visible: root.totalCount > 0

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 10

                    Text {
                        text: "󰚑"
                        font.pixelSize: 18
                        color: root.totalCount > 0 ? Theme.red : Theme.fgDark
                    }

                    Text {
                        text: "Update System (" + root.totalCount + " packages)"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                }

                MouseArea {
                    id: updateBtnMouse
                    anchors.fill: parent
                    onClicked: {
                        updateProc.running = false
                        updateProc.running = true
                    }
                }
            }

            // EMPTY STATE — system up to date
            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.green
                border.width: 1
                visible: !root.checking && root.totalCount === 0 && root.checkupdatesAvailable && root.lastCheckTime !== "Never"

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "✓"
                        font.pixelSize: 32
                        color: Theme.green
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "System is up to date"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "All packages are at their latest versions"
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                }
            }

            // PACMAN UPDATES SECTION
            Text {
                text: "Repository Updates (" + pacmanModel.count + ")"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                visible: pacmanModel.count > 0
            }

            // Pacman update list
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: pacmanModel.count > 0

                Repeater {
                    model: pacmanModel
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 56
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: model.critical ? Theme.red : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            // Critical indicator dot
                            Rectangle {
                                width: 8
                                height: 8
                                radius: 4
                                color: model.critical ? Theme.red : Theme.fgDark
                                visible: model.critical
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                RowLayout {
                                    spacing: 8

                                    Text {
                                        text: model.name
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: model.critical ? Theme.red : Theme.fg
                                        font.family: Theme.fontFamily
                                    }

                                    Rectangle {
                                        visible: model.critical
                                        implicitWidth: critLabel.implicitWidth + 8
                                        height: 14
                                        radius: 3
                                        color: Theme.redBg

                                        Text {
                                            id: critLabel
                                            anchors.centerIn: parent
                                            text: "CRITICAL"
                                            font.pixelSize: 7
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }
                                    }
                                }

                                RowLayout {
                                    spacing: 6

                                    Text {
                                        text: model.oldVersion
                                        font.pixelSize: 10
                                        color: Theme.fgDark
                                        font.family: Theme.fontFamily
                                    }
                                    Text {
                                        text: "→"
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }
                                    Text {
                                        text: model.newVersion
                                        font.pixelSize: 10
                                        color: Theme.green
                                        font.family: Theme.fontFamily
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // AUR UPDATES SECTION
            Text {
                text: "AUR Updates (" + aurModel.count + ")"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
                visible: aurModel.count > 0
            }

            // AUR update list
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: aurModel.count > 0

                Repeater {
                    model: aurModel
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 56
                        radius: 10
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 12

                            // AUR icon badge
                            Rectangle {
                                width: 24
                                height: 16
                                radius: 3
                                color: "#1a2433"

                                Text {
                                    anchors.centerIn: parent
                                    text: "AUR"
                                    font.pixelSize: 7
                                    font.bold: true
                                    color: "#38bdf8"
                                    font.family: Theme.fontFamily
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: model.name
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                RowLayout {
                                    spacing: 6

                                    Text {
                                        text: model.oldVersion
                                        font.pixelSize: 10
                                        color: Theme.fgDark
                                        font.family: Theme.fontFamily
                                    }
                                    Text {
                                        text: "→"
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }
                                    Text {
                                        text: model.newVersion
                                        font.pixelSize: 10
                                        color: "#38bdf8"
                                        font.family: Theme.fontFamily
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
