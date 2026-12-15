import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../Modules"
import "../Services"

Rectangle {
    id: root
    height: 46
    color: Theme.alpha(Theme.bg, 0.35)

    property var windowTarget: null

    Process {
        id: presetCycler
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 12
        spacing: 8

        // Back / Forward Navigation
        RowLayout {
            spacing: 4

            Rectangle {
                readonly property bool canGo: windowTarget && windowTarget.historyIndex > 0
                width: 28; height: 28; radius: Theme.radiusSmall
                color: (canGo && backHover.hovered) ? Theme.surfaceTertiary : "transparent"
                border.color: (canGo && backHover.hovered) ? Theme.glassBorder : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "󰁍"
                    font.pixelSize: 13
                    font.family: Theme.monoFont
                    color: parent.canGo ? Theme.fg : Theme.fgDark
                }
                HoverHandler { id: backHover }
                TapHandler { onTapped: if (windowTarget) windowTarget.goBack() }
            }

            Rectangle {
                readonly property bool canGo: windowTarget && windowTarget.historyIndex < windowTarget.history.length - 1
                width: 28; height: 28; radius: Theme.radiusSmall
                color: (canGo && fwdHover.hovered) ? Theme.surfaceTertiary : "transparent"
                border.color: (canGo && fwdHover.hovered) ? Theme.glassBorder : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "󰁔"
                    font.pixelSize: 13
                    font.family: Theme.monoFont
                    color: parent.canGo ? Theme.fg : Theme.fgDark
                }
                HoverHandler { id: fwdHover }
                TapHandler { onTapped: if (windowTarget) windowTarget.goForward() }
            }
        }

        // Drag Handle + Breadcrumb
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            RowLayout {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 6
                spacing: 8

                Text {
                    text: "CONTROL CENTER"
                    font.pixelSize: 10
                    font.bold: true
                    font.family: Theme.fontFamily
                    font.letterSpacing: 1.4
                    color: Theme.red
                }

                Text {
                    text: "›"
                    font.pixelSize: 12
                    color: Theme.fgDark
                }

                Text {
                    text: windowTarget ? windowTarget.activePage : ""
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    font.family: Theme.fontFamily
                    color: Theme.fgMuted
                }
            }

            MouseArea {
                anchors.fill: parent
                onPressed: {
                    if (windowTarget && typeof windowTarget.startSystemMove === "function") {
                        windowTarget.startSystemMove()
                    }
                }
            }
        }

        // Quick Theme Preset Switcher Pill
        Rectangle {
            height: 28
            implicitWidth: presetRow.implicitWidth + 16
            radius: Theme.radiusSmall
            color: presetHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
            border.color: presetHover.hovered ? Theme.red : Theme.glassBorder
            border.width: 1

            RowLayout {
                id: presetRow
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    width: 8; height: 8; radius: 4
                    color: Theme.red
                }
                Text {
                    text: Theme.preset
                    font.pixelSize: 10
                    font.bold: true
                    font.family: Theme.monoFont
                    color: presetHover.hovered ? Theme.red : Theme.fgMuted
                }
            }

            HoverHandler { id: presetHover }
            TapHandler {
                onTapped: {
                    presetCycler.running = false
                    presetCycler.command = ["python3", "/home/sekkei/.config/quickshell/scripts/apply_theme.py", "--cycle"]
                    presetCycler.running = true
                }
            }
        }

        // Reload Shell Button
        Rectangle {
            width: 28; height: 28; radius: Theme.radiusSmall
            color: reloadHover.hovered ? Theme.surfaceTertiary : "transparent"
            border.color: reloadHover.hovered ? Theme.glassBorder : "transparent"

            Text {
                anchors.centerIn: parent
                text: "󰑐"
                font.pixelSize: 14
                font.family: Theme.monoFont
                color: reloadHover.hovered ? Theme.fg : Theme.fgMuted
            }

            HoverHandler { id: reloadHover }
            TapHandler { onTapped: Quickshell.reload(true) }
        }

        // Pin Window Always-on-Top Button
        Rectangle {
            readonly property bool pinned: windowTarget ? windowTarget.isPinned : false
            width: 28; height: 28; radius: Theme.radiusSmall
            color: pinned ? Theme.redBg : (pinHover.hovered ? Theme.surfaceTertiary : "transparent")
            border.color: pinned ? Theme.red : (pinHover.hovered ? Theme.glassBorder : "transparent")

            Text {
                anchors.centerIn: parent
                text: "󰐃"
                font.pixelSize: 13
                font.family: Theme.monoFont
                color: parent.pinned ? Theme.red : Theme.fgMuted
            }

            HoverHandler { id: pinHover }
            TapHandler {
                onTapped: if (windowTarget) windowTarget.isPinned = !windowTarget.isPinned
            }
        }

        // Close Button
        Rectangle {
            id: closeBtn
            width: 28; height: 28; radius: Theme.radiusSmall
            color: closeMouse.containsMouse ? Theme.redBg : "transparent"
            border.color: closeMouse.containsMouse ? Theme.red : "transparent"

            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: "󰅖"
                font.pixelSize: 14
                font.family: Theme.monoFont
                color: closeMouse.containsMouse ? Theme.red : Theme.fgMuted
            }

            MouseArea {
                id: closeMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: ShellState.settingsVisible = false
            }
        }
    }
}
