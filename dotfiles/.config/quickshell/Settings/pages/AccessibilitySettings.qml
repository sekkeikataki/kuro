import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property bool animationsEnabled: true
    property bool blurEnabled: true
    property int cursorSize: 24
    property real textScaling: 1.0
    property bool highContrast: false
    property int borderSize: 2

    // ── Action process (fire-and-forget commands) ──
    Process {
        id: accessAction
        stdout: StdioCollector {
            onStreamFinished: {
                refreshTimer.running = true
            }
        }
    }

    function runAction(cmd) {
        accessAction.running = false
        accessAction.command = cmd
        accessAction.running = true
    }

    // ── Debounced refresh after actions ──
    Timer {
        id: refreshTimer
        interval: 150
        running: false
        repeat: false
        onTriggered: queryProcess.start()
    }

    // ── Query all state at startup ──
    Process {
        id: queryProcess
        command: ["sh", "-c", "hyprctl getoption animations:enabled -j && echo '---' && hyprctl getoption decoration:blur:enabled -j && echo '---' && gsettings get org.gnome.desktop.interface cursor-size && echo '---' && gsettings get org.gnome.desktop.interface text-scaling-factor && echo '---' && gsettings get org.gnome.desktop.interface gtk-theme && echo '---' && hyprctl getoption general:border_size -j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parts = text.split("---")
                    if (parts.length < 6) return

                    // 1. Animations enabled
                    let animObj = JSON.parse(parts[0].trim())
                    root.animationsEnabled = animObj.int === 1

                    // 2. Blur enabled
                    let blurObj = JSON.parse(parts[1].trim())
                    root.blurEnabled = blurObj.int === 1

                    // 3. Cursor size
                    let cSize = parseInt(parts[2].trim())
                    if (!isNaN(cSize)) root.cursorSize = cSize

                    // 4. Text scaling factor
                    let tScale = parseFloat(parts[3].trim())
                    if (!isNaN(tScale)) root.textScaling = tScale

                    // 5. GTK theme → high contrast detection
                    let themeName = parts[4].trim().replace(/'/g, "")
                    root.highContrast = themeName.toLowerCase().includes("highcontrast")

                    // 6. Border size
                    let borderObj = JSON.parse(parts[5].trim())
                    root.borderSize = borderObj.int

                } catch (e) {
                    console.log("AccessibilitySettings: error parsing state: " + e)
                }
            }
        }
    }

    // ── Cursor size action (dual command) ──
    Process {
        id: cursorAction
        stdout: StdioCollector {}
    }

    function applyCursorSize(size) {
        cursorAction.running = false
        cursorAction.command = ["sh", "-c", "gsettings set org.gnome.desktop.interface cursor-size " + size + " && hyprctl setcursor '' " + size]
        cursorAction.running = true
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
                text: "Accessibility Settings"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: Theme.fontFamily
            }

            // ════════════════════════════════════════════
            // SECTION: Visual & Motion
            // ════════════════════════════════════════════
            Text {
                text: "Visual & Motion"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // ── Animations Toggle ──
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: root.animationsEnabled ? Theme.redBg : Theme.bgSecondary
                        Text {
                            anchors.centerIn: parent
                            text: "󰸳"
                            font.pixelSize: 18
                            color: root.animationsEnabled ? Theme.red : Theme.fgMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Hyprland Animations"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.animationsEnabled ? "Animations are enabled" : "Animations are disabled"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 40; height: 20; radius: 10
                        color: root.animationsEnabled ? Theme.redBg : Theme.bgSecondary
                        border.color: root.animationsEnabled ? Theme.red : Theme.border
                        border.width: 1
                        Rectangle {
                            x: root.animationsEnabled ? 22 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16; radius: 8
                            color: root.animationsEnabled ? Theme.red : Theme.fgDark
                            Behavior on x { NumberAnimation { duration: 150 } }
                        }
                        TapHandler {
                            onTapped: {
                                root.animationsEnabled = !root.animationsEnabled
                                root.runAction(["hyprctl", "eval", 'hl.config({ animations = { enabled = ' + (root.animationsEnabled ? "true" : "false") + ' } })'])
                            }
                        }
                    }
                }
            }

            // ── Window Blur Toggle ──
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: root.blurEnabled ? Theme.redBg : Theme.bgSecondary
                        Text {
                            anchors.centerIn: parent
                            text: "󰂵"
                            font.pixelSize: 18
                            color: root.blurEnabled ? Theme.red : Theme.fgMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Window Blur"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.blurEnabled ? "Background blur is active" : "Background blur is off"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 40; height: 20; radius: 10
                        color: root.blurEnabled ? Theme.redBg : Theme.bgSecondary
                        border.color: root.blurEnabled ? Theme.red : Theme.border
                        border.width: 1
                        Rectangle {
                            x: root.blurEnabled ? 22 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16; radius: 8
                            color: root.blurEnabled ? Theme.red : Theme.fgDark
                            Behavior on x { NumberAnimation { duration: 150 } }
                        }
                        TapHandler {
                            onTapped: {
                                root.blurEnabled = !root.blurEnabled
                                root.runAction(["hyprctl", "eval", 'hl.config({ decoration = { blur = { enabled = ' + (root.blurEnabled ? "true" : "false") + ' } } })'])
                            }
                        }
                    }
                }
            }

            // ── High Contrast Mode Toggle ──
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: root.highContrast ? Theme.redBg : Theme.bgSecondary
                        Text {
                            anchors.centerIn: parent
                            text: "󰌁"
                            font.pixelSize: 18
                            color: root.highContrast ? Theme.red : Theme.fgMuted
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "High Contrast Mode"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.highContrast ? "HighContrast GTK theme active" : "Using default GTK theme"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 40; height: 20; radius: 10
                        color: root.highContrast ? Theme.redBg : Theme.bgSecondary
                        border.color: root.highContrast ? Theme.red : Theme.border
                        border.width: 1
                        Rectangle {
                            x: root.highContrast ? 22 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16; height: 16; radius: 8
                            color: root.highContrast ? Theme.red : Theme.fgDark
                            Behavior on x { NumberAnimation { duration: 150 } }
                        }
                        TapHandler {
                            onTapped: {
                                root.highContrast = !root.highContrast
                                root.runAction(["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme", root.highContrast ? "HighContrast" : "Adwaita-dark"])
                            }
                        }
                    }
                }
            }

            // ── Reduce Motion Info Card ──
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: infoCol.implicitHeight + 32
                radius: 10
                color: Theme.bgTertiary
                border.color: root.animationsEnabled ? Theme.yellow : Theme.green
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 14

                    Rectangle {
                        width: 36; height: 36; radius: 18
                        color: root.animationsEnabled ? "#422006" : "#052e16"
                        Text {
                            anchors.centerIn: parent
                            text: root.animationsEnabled ? "󰀦" : "󰄬"
                            font.pixelSize: 18
                            color: root.animationsEnabled ? Theme.yellow : Theme.green
                        }
                    }

                    ColumnLayout {
                        id: infoCol
                        Layout.fillWidth: true
                        spacing: 4
                        Text {
                            text: "Reduce Motion"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }
                        Text {
                            text: "Disabling animations can help users with motion sensitivity, vestibular disorders, or those who prefer a snappier desktop experience. Use the Hyprland Animations toggle above to turn off all window and workspace transitions."
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.animationsEnabled ? "⚠ Animations are currently enabled" : "✓ Reduced motion is active"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.animationsEnabled ? Theme.yellow : Theme.green
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // ════════════════════════════════════════════
            // SECTION: Display & Sizing
            // ════════════════════════════════════════════
            Text {
                text: "Display & Sizing"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // ── Cursor Size Slider ──
            Rectangle {
                Layout.fillWidth: true
                height: 80
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Cursor Size"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Item { Layout.fillWidth: true }
                        Text { text: root.cursorSize + " px"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                    }

                    Slider {
                        Layout.fillWidth: true
                        from: 16
                        to: 64
                        value: root.cursorSize
                        onMoved: (val) => {
                            let rounded = Math.round(val)
                            root.cursorSize = rounded
                            root.applyCursorSize(rounded)
                        }
                    }
                }
            }

            // ── Text Scaling Factor Slider ──
            Rectangle {
                Layout.fillWidth: true
                height: 80
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Text Scaling Factor"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Item { Layout.fillWidth: true }
                        Text { text: root.textScaling.toFixed(2) + "×"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                    }

                    Slider {
                        Layout.fillWidth: true
                        from: 0.5
                        to: 3.0
                        value: root.textScaling
                        onMoved: (val) => {
                            let rounded = Math.round(val * 100) / 100
                            root.textScaling = rounded
                            root.runAction(["gsettings", "set", "org.gnome.desktop.interface", "text-scaling-factor", rounded.toFixed(2)])
                        }
                    }
                }
            }

            // ════════════════════════════════════════════
            // SECTION: Window Decoration
            // ════════════════════════════════════════════
            Text {
                text: "Window Decoration"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // ── Border Size Slider ──
            Rectangle {
                Layout.fillWidth: true
                height: 80
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Window Border Size"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Item { Layout.fillWidth: true }
                        Text { text: root.borderSize + " px"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                    }

                    Slider {
                        Layout.fillWidth: true
                        from: 0
                        to: 6
                        value: root.borderSize
                        onMoved: (val) => {
                            let rounded = Math.round(val)
                            root.borderSize = rounded
                            root.runAction(["hyprctl", "eval", 'hl.config({ general = { border_size = ' + rounded + ' } })'])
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
