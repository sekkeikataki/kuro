import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: sessionWindow

    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-session"

    visible: ShellState.sessionMenuVisible
    focusable: visible
    color: Qt.rgba(0, 0, 0, 0.58)

    property string uptimeText: ""

    readonly property var actions: [
        { key: "L", label: "Lock",      icon: "󰌾", cmd: "hyprlock" },
        { key: "S", label: "Suspend",   icon: "󰤄", cmd: "systemctl suspend" },
        { key: "H", label: "Hibernate", icon: "󰒲", cmd: "systemctl hibernate" },
        { key: "R", label: "Reboot",    icon: "󰜉", cmd: "systemctl reboot" },
        { key: "P", label: "Power Off", icon: "󰐥", cmd: "systemctl poweroff" },
        { key: "E", label: "Logout",    icon: "󰍃", cmd: "hyprctl dispatch 'hl.dsp.exit()'" }
    ]

    Process { id: runner }
    Process {
        id: uptimeProc
        command: ["uptime", "-p"]
        stdout: StdioCollector { onStreamFinished: sessionWindow.uptimeText = text.trim() }
    }

    function runAction(cmd) {
        ShellState.sessionMenuVisible = false
        runner.running = false
        runner.command = ["bash", "-c", cmd]
        runner.running = true
    }

    onVisibleChanged: {
        if (visible) {
            uptimeProc.running = false
            uptimeProc.running = true
            cardAnim.restart()
        }
    }

    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: ShellState.sessionMenuVisible = false }
    Shortcut { sequence: "Meta+Q"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: ShellState.sessionMenuVisible = false }
    Shortcut { sequence: "L"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: runAction("hyprlock") }
    Shortcut { sequence: "S"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: runAction("systemctl suspend") }
    Shortcut { sequence: "H"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: runAction("systemctl hibernate") }
    Shortcut { sequence: "R"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: runAction("systemctl reboot") }
    Shortcut { sequence: "P"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: runAction("systemctl poweroff") }
    Shortcut { sequence: "E"; context: Qt.ApplicationShortcut; enabled: sessionWindow.visible; onActivated: runAction("hyprctl dispatch 'hl.dsp.exit()'") }

    MouseArea { anchors.fill: parent; onClicked: ShellState.sessionMenuVisible = false }

    Rectangle {
        id: sessionCard
        anchors.centerIn: parent
        width: 680
        height: 230
        radius: Theme.radius + 6
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

        ParallelAnimation {
            id: cardAnim
            NumberAnimation { target: sessionCard; property: "scale"; from: 0.94; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { target: sessionCard; property: "opacity"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
        }

        MouseArea { anchors.fill: parent }

        Rectangle {
            visible: Theme.accentLine
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.radius
            anchors.rightMargin: Theme.radius
            height: 2
            color: Theme.red
            opacity: 0.85
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 22
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "POWER & SESSION"
                    font.pixelSize: 11; font.bold: true; font.letterSpacing: 1.5; font.family: Theme.fontFamily; color: Theme.red
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: sessionWindow.uptimeText
                    font.pixelSize: 11; font.family: Theme.monoFont; color: Theme.fgMuted
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                Repeater {
                    model: sessionWindow.actions
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radius
                        color: actHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                        border.color: actHover.hovered ? Theme.red : Theme.glassBorder
                        border.width: 1
                        scale: actHover.hovered ? 1.03 : 1.0

                        Behavior on color { ColorAnimation { duration: 120 } }
                        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.icon
                                font.pixelSize: 28
                                font.family: Theme.monoFont
                                color: actHover.hovered ? Theme.red : Theme.fg
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: modelData.label
                                font.pixelSize: 11
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: actHover.hovered ? Theme.fg : Theme.fgMuted
                            }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                width: 20; height: 18; radius: 4
                                color: actHover.hovered ? Theme.red : Theme.alpha(Theme.fg, 0.08)
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.key
                                    font.pixelSize: 9; font.bold: true; font.family: Theme.monoFont
                                    color: actHover.hovered ? Theme.bg : Theme.fgMuted
                                }
                            }
                        }

                        HoverHandler { id: actHover }
                        TapHandler { onTapped: sessionWindow.runAction(modelData.cmd) }
                    }
                }
            }
        }
    }
}
