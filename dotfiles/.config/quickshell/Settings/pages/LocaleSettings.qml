import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Locale properties
    property string langValue: "..."
    property string lcNumeric: "..."
    property string lcTime: "..."
    property string lcMonetary: "..."
    property string lcMessages: "..."

    // Keyboard layout properties
    property string activeKeymap: "..."
    property var configuredLayouts: []
    property string currentKbLayout: "..."

    // Timezone properties
    property string timezone: "..."
    property string ntpStatus: "..."
    property string rtcInLocalTz: "..."
    property string timeUTC: "..."
    property bool ntpActive: false
    property bool ntpSynced: false

    // Format preview properties
    property string previewNumber: "..."
    property string previewDate: "..."
    property string previewCurrency: "..."

    // ── Action process for layout switching ──
    Process {
        id: localeAction
        stdout: StdioCollector {
            onStreamFinished: {
                refreshTimer.running = true
            }
        }
    }

    function runAction(cmd) {
        localeAction.running = false
        localeAction.command = cmd
        localeAction.running = true
    }

    Timer {
        id: refreshTimer
        interval: 300
        running: false
        repeat: false
        onTriggered: queryAll()
    }

    function queryAll() {
        queryLocale.running = false; queryLocale.running = true
        queryKeymap.running = false; queryKeymap.running = true
        queryKbLayout.running = false; queryKbLayout.running = true
        queryTimezone.running = false; queryTimezone.running = true
        queryFormats.running = false; queryFormats.running = true
    }

    // ── 1. Current Locale Query ──
    Process {
        id: queryLocale
        command: ["sh", "-c", "locale | head -10"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n")
                    lines.forEach(line => {
                        let parts = line.split("=")
                        if (parts.length < 2) return
                        let key = parts[0].trim()
                        let val = parts.slice(1).join("=").replace(/"/g, "").trim()
                        if (key === "LANG") root.langValue = val
                        else if (key === "LC_NUMERIC") root.lcNumeric = val || root.langValue
                        else if (key === "LC_TIME") root.lcTime = val || root.langValue
                        else if (key === "LC_MONETARY") root.lcMonetary = val || root.langValue
                        else if (key === "LC_MESSAGES") root.lcMessages = val || root.langValue
                    })
                    // Fill empty values with LANG fallback
                    if (root.lcNumeric === "..." || root.lcNumeric === "") root.lcNumeric = root.langValue
                    if (root.lcTime === "..." || root.lcTime === "") root.lcTime = root.langValue
                    if (root.lcMonetary === "..." || root.lcMonetary === "") root.lcMonetary = root.langValue
                    if (root.lcMessages === "..." || root.lcMessages === "") root.lcMessages = root.langValue
                } catch (e) {}
            }
        }
    }

    // ── 2. Active Keyboard Keymap Query ──
    Process {
        id: queryKeymap
        command: ["sh", "-c", "hyprctl devices -j | python3 -c \"import json,sys; d=json.load(sys.stdin); [print(k.get('active_keymap','')) for k in d.get('keyboards',[])]\" 2>/dev/null"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n").filter(l => l.trim() !== "")
                    if (lines.length > 0) {
                        // Deduplicate and take the first unique keymap
                        let unique = []
                        lines.forEach(l => {
                            let val = l.trim()
                            if (val && unique.indexOf(val) === -1) unique.push(val)
                        })
                        root.activeKeymap = unique.join(", ")
                    }
                } catch (e) {}
            }
        }
    }

    // ── 3. Configured Keyboard Layouts Query ──
    Process {
        id: queryKbLayout
        command: ["sh", "-c", "hyprctl getoption input:kb_layout -j"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(text.trim())
                    let layoutStr = obj.str || ""
                    if (layoutStr === "[[EMPTY]]") layoutStr = "us"
                    root.currentKbLayout = layoutStr
                    // Split comma-separated layouts
                    let layouts = layoutStr.split(",").map(s => s.trim()).filter(s => s !== "")
                    root.configuredLayouts = layouts
                } catch (e) {}
            }
        }
    }

    // ── 4. Timezone Info Query ──
    Process {
        id: queryTimezone
        command: ["sh", "-c", "timedatectl show --no-pager"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n")
                    lines.forEach(line => {
                        let eq = line.indexOf("=")
                        if (eq < 0) return
                        let key = line.substring(0, eq).trim()
                        let val = line.substring(eq + 1).trim()
                        if (key === "Timezone") root.timezone = val
                        else if (key === "NTP") {
                            root.ntpStatus = val
                            root.ntpActive = (val === "yes")
                        }
                        else if (key === "NTPSynchronized") root.ntpSynced = (val === "yes")
                        else if (key === "LocalRTC") root.rtcInLocalTz = val === "yes" ? "Yes" : "No"
                        else if (key === "TimeUSec") root.timeUTC = val
                    })
                } catch (e) {}
            }
        }
    }

    // ── 5. Number/Date/Currency Format Preview ──
    Process {
        id: queryFormats
        command: ["sh", "-c", "python3 -c \"\nimport locale, datetime\ntry:\n    locale.setlocale(locale.LC_ALL, '')\nexcept:\n    pass\nprint(locale.format_string('%.2f', 1234.56, grouping=True))\nprint(datetime.datetime.now().strftime('%x %X'))\ntry:\n    sym = locale.localeconv().get('currency_symbol', '')\n    if not sym:\n        sym = locale.localeconv().get('int_curr_symbol', '?')\n    print(sym.strip())\nexcept:\n    print('?')\n\" 2>/dev/null"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let lines = text.trim().split("\n")
                    if (lines.length >= 1) root.previewNumber = lines[0].trim()
                    if (lines.length >= 2) root.previewDate = lines[1].trim()
                    if (lines.length >= 3) root.previewCurrency = lines[2].trim()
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
                text: "Locale & Language"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // ═══════════════════════════════════════════
            // SYSTEM LANGUAGE HERO CARD
            // ═══════════════════════════════════════════
            Rectangle {
                Layout.fillWidth: true
                height: 110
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
                            text: "󰗊"
                            font.pixelSize: 26
                            color: Theme.red
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text {
                            text: "System Language"
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: root.langValue
                            font.pixelSize: 16
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Active LANG environment variable"
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }

                    Rectangle {
                        height: 26; width: 80; radius: 5
                        color: "#153315"
                        border.color: "#22ff22"
                        border.width: 1
                        Layout.rightMargin: 4

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4
                            Text { text: "󰗊"; font.pixelSize: 10; color: "#22ff22" }
                            Text { text: "Active"; font.pixelSize: 9; color: Theme.fg; font.family: Theme.fontFamily }
                        }
                    }
                }
            }

            // ═══════════════════════════════════════════
            // CURRENT LOCALE VARIABLES CARD
            // ═══════════════════════════════════════════
            Text {
                text: "Locale Variables"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: localeGrid.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                GridLayout {
                    id: localeGrid
                    anchors.fill: parent
                    anchors.margins: 16
                    columns: 2
                    rowSpacing: 12
                    columnSpacing: 20

                    // LANG
                    RowLayout {
                        spacing: 8
                        Text { text: "󰗊"; font.pixelSize: 14; color: Theme.red }
                        Text { text: "LANG"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    }
                    Text { text: root.langValue; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily; Layout.fillWidth: true }

                    // LC_NUMERIC
                    RowLayout {
                        spacing: 8
                        Text { text: "󰎠"; font.pixelSize: 14; color: Theme.yellow }
                        Text { text: "LC_NUMERIC"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    }
                    Text { text: root.lcNumeric; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily; Layout.fillWidth: true }

                    // LC_TIME
                    RowLayout {
                        spacing: 8
                        Text { text: "󰥔"; font.pixelSize: 14; color: Theme.green }
                        Text { text: "LC_TIME"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    }
                    Text { text: root.lcTime; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily; Layout.fillWidth: true }

                    // LC_MONETARY
                    RowLayout {
                        spacing: 8
                        Text { text: "󰸶"; font.pixelSize: 14; color: Theme.yellow }
                        Text { text: "LC_MONETARY"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    }
                    Text { text: root.lcMonetary; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily; Layout.fillWidth: true }

                    // LC_MESSAGES
                    RowLayout {
                        spacing: 8
                        Text { text: "󰍡"; font.pixelSize: 14; color: Theme.red }
                        Text { text: "LC_MESSAGES"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    }
                    Text { text: root.lcMessages; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily; Layout.fillWidth: true }
                }
            }

            // ═══════════════════════════════════════════
            // KEYBOARD LAYOUT CARD
            // ═══════════════════════════════════════════
            Text {
                text: "Keyboard Layout"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                height: 90
                radius: 10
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
                        radius: 10
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "󰌌"
                            font.pixelSize: 22
                            color: Theme.red
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Active Keymap"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: root.activeKeymap
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: "Configured: " + root.currentKbLayout
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // ═══════════════════════════════════════════
            // AVAILABLE KEYBOARD LAYOUTS SWITCHER
            // ═══════════════════════════════════════════
            Text {
                text: "Available Keyboard Layouts"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: kbLayoutCol.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: kbLayoutCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8

                    Text {
                        text: "Tap a layout to switch"
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                    Repeater {
                        model: root.configuredLayouts

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 38
                            radius: 8
                            property bool isCurrent: root.currentKbLayout.split(",")[0].trim() === modelData
                            color: isCurrent ? Theme.redBg : Theme.bgSecondary
                            border.color: isCurrent ? Theme.red : Theme.border
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                Text {
                                    text: "󰌌"
                                    font.pixelSize: 14
                                    color: isCurrent ? Theme.red : Theme.fgMuted
                                }

                                Text {
                                    text: modelData.toUpperCase()
                                    font.pixelSize: 11
                                    font.bold: isCurrent
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: isCurrent ? "Active" : "Switch"
                                    font.pixelSize: 9
                                    font.bold: isCurrent
                                    color: isCurrent ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }
                            }

                            TapHandler {
                                onTapped: {
                                    root.runAction(["hyprctl", "eval", 'hl.config({ input = { kb_layout = "' + modelData + '" } }})'])
                                }
                            }
                        }
                    }

                    // Empty state when no layouts configured
                    Text {
                        visible: root.configuredLayouts.length === 0
                        text: "No keyboard layouts detected"
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }
                }
            }

            // ═══════════════════════════════════════════
            // TIMEZONE INFO CARD
            // ═══════════════════════════════════════════
            Text {
                text: "Timezone & Clock Sync"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: tzLayout.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: tzLayout
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    // Timezone hero row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        Rectangle {
                            width: 40
                            height: 40
                            radius: 10
                            color: Theme.bgSecondary
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "󰖭"
                                font.pixelSize: 20
                                color: Theme.green
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: root.timezone
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "System Timezone"
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }
                        }

                        // NTP badge
                        Rectangle {
                            height: 24; width: 90; radius: 5
                            color: root.ntpSynced ? "#153315" : "#3b1a1a"
                            border.color: root.ntpSynced ? "#22ff22" : "#ff3333"
                            border.width: 1

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                Text { text: root.ntpSynced ? "󰄲" : "󰂭"; font.pixelSize: 10; color: root.ntpSynced ? "#22ff22" : "#ff3333" }
                                Text { text: root.ntpSynced ? "NTP Sync" : "No Sync"; font.pixelSize: 9; color: Theme.fg; font.family: Theme.fontFamily }
                            }
                        }
                    }

                    // Details grid
                    GridLayout {
                        id: tzInfoGrid
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 20

                        Text { text: "NTP Service"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.ntpActive ? "Active" : "Inactive"; font.pixelSize: 11; color: root.ntpActive ? Theme.green : Theme.fgMuted; font.family: Theme.fontFamily }

                        Text { text: "NTP Synchronized"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.ntpSynced ? "Yes" : "No"; font.pixelSize: 11; color: root.ntpSynced ? Theme.green : Theme.fgMuted; font.family: Theme.fontFamily }

                        Text { text: "RTC in Local TZ"; font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.rtcInLocalTz; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }
                    }
                }
            }

            // ═══════════════════════════════════════════
            // NUMBER / DATE / CURRENCY FORMAT PREVIEW
            // ═══════════════════════════════════════════
            Text {
                text: "Format Preview"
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

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 0

                    // Number Format
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰎠"
                                font.pixelSize: 22
                                color: Theme.yellow
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: root.previewNumber
                                font.pixelSize: 14
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "Number"
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }

                    // Separator
                    Rectangle {
                        width: 1
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 8
                        color: Theme.border
                    }

                    // Date Format
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰃶"
                                font.pixelSize: 22
                                color: Theme.green
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: root.previewDate
                                font.pixelSize: 14
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "Date & Time"
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }

                    // Separator
                    Rectangle {
                        width: 1
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 8
                        color: Theme.border
                    }

                    // Currency Symbol
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰸶"
                                font.pixelSize: 22
                                color: Theme.red
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: root.previewCurrency
                                font.pixelSize: 14
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
                            }

                            Text {
                                text: "Currency"
                                font.pixelSize: 9
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                                Layout.alignment: Qt.AlignHCenter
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

    Component.onCompleted: {
        queryAll()
    }
}
