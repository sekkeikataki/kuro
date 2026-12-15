import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: ovWindow

    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"

    visible: ShellState.windowOverviewVisible
    focusable: visible
    color: Qt.rgba(0, 0, 0, 0.56)

    property var workspacesData: []

    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: ovWindow.visible; onActivated: ShellState.windowOverviewVisible = false }
    Shortcut { sequence: "Meta+Q"; context: Qt.ApplicationShortcut; enabled: ovWindow.visible; onActivated: ShellState.windowOverviewVisible = false }

    onVisibleChanged: {
        if (visible) {
            refreshClients()
            ovPop.restart()
        }
    }

    function refreshClients() {
        clientsProc.running = false
        clientsProc.running = true
    }

    Process {
        id: clientsProc
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(text)
                    var byWs = {}
                    for (var i = 0; i < list.length; i++) {
                        var c = list[i]
                        if (!c.workspace || c.workspace.id < 1) continue
                        var wid = c.workspace.id
                        if (!byWs[wid]) byWs[wid] = { id: wid, name: c.workspace.name, monitor: c.monitor, windows: [] }
                        byWs[wid].windows.push(c)
                    }
                    var keys = Object.keys(byWs).map(Number).sort((a, b) => a - b)
                    ovWindow.workspacesData = keys.map(k => byWs[k])
                } catch (e) {
                    ovWindow.workspacesData = []
                }
            }
        }
    }

    Process { id: dispatchProc }
    function focusWindow(addr) {
        dispatchProc.running = false
        dispatchProc.command = ["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + addr + '" })']
        dispatchProc.running = true
        ShellState.windowOverviewVisible = false
    }
    function closeWindow(addr) {
        dispatchProc.running = false
        dispatchProc.command = ["hyprctl", "dispatch", 'hl.dsp.close_window("address:' + addr + '")']
        dispatchProc.running = true
        refreshTimer.restart()
    }
    Timer { id: refreshTimer; interval: 180; onTriggered: ovWindow.refreshClients() }

    MouseArea { anchors.fill: parent; onClicked: ShellState.windowOverviewVisible = false }

    Rectangle {
        id: ovCard
        anchors.centerIn: parent
        width: Math.min(1040, parent.width - 80)
        height: Math.min(640, parent.height - 120)
        radius: Theme.radius + 6
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

        ParallelAnimation {
            id: ovPop
            NumberAnimation { target: ovCard; property: "scale"; from: 0.95; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { target: ovCard; property: "opacity"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
        }

        MouseArea { anchors.fill: parent }

        Rectangle {
            visible: Theme.accentLine
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: Theme.radius; anchors.rightMargin: Theme.radius
            height: 2; color: Theme.red; opacity: 0.85
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "WORKSPACE OVERVIEW"
                    font.pixelSize: 11; font.bold: true; font.letterSpacing: 1.5; font.family: Theme.fontFamily; color: Theme.red
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: "Left-click Focus  ·  Middle-click Close  ·  Esc Close"
                    font.pixelSize: 10; font.family: Theme.monoFont; color: Theme.fgMuted
                }
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: wsGrid.implicitHeight
                contentWidth: width
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                GridLayout {
                    id: wsGrid
                    width: parent.width
                    columns: 3
                    columnSpacing: 12
                    rowSpacing: 12

                    Repeater {
                        model: ovWindow.workspacesData
                        delegate: Rectangle {
                            readonly property bool isCurrentWs: modelData.id === Hyprland.activeWorkspace
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            implicitHeight: wsCol.implicitHeight + 22
                            radius: Theme.radius
                            color: Theme.alpha(Theme.fg, 0.03)
                            border.color: isCurrentWs ? Theme.red : Theme.glassBorder
                            border.width: 1

                            ColumnLayout {
                                id: wsCol
                                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                                anchors.margins: 11
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    Rectangle {
                                        width: 22; height: 22; radius: 6
                                        color: isCurrentWs ? Theme.red : Theme.redBg
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.id
                                            font.pixelSize: 11; font.bold: true; font.family: Theme.monoFont
                                            color: isCurrentWs ? Theme.bg : Theme.red
                                        }
                                    }
                                    Text {
                                        text: "Workspace " + modelData.name
                                        font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily; color: Theme.fg
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: modelData.windows.length + " win"
                                        font.pixelSize: 10; font.family: Theme.monoFont; color: Theme.fgMuted
                                    }
                                }

                                Repeater {
                                    model: modelData.windows
                                    delegate: Rectangle {
                                        readonly property string icoPath: modelData.class ? Quickshell.iconPath(modelData.class.toLowerCase(), true) : ""
                                        Layout.fillWidth: true
                                        implicitHeight: 38
                                        radius: 7
                                        color: winHover.containsMouse ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                                        border.color: winHover.containsMouse ? Theme.accentGlow : "transparent"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8; anchors.rightMargin: 8
                                            spacing: 8

                                            Image {
                                                id: wImg
                                                width: 18; height: 18
                                                source: icoPath
                                                visible: icoPath !== "" && status === Image.Ready
                                            }
                                            Text {
                                                visible: !wImg.visible
                                                text: "󰖲"
                                                font.pixelSize: 14; font.family: Theme.monoFont; color: Theme.red
                                            }
                                            Text {
                                                text: modelData.title || modelData.class || "Window"
                                                font.pixelSize: 11; font.family: Theme.fontFamily; color: Theme.fg
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }

                                        MouseArea {
                                            id: winHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: (m) => {
                                                if (m.button === Qt.MiddleButton) ovWindow.closeWindow(modelData.address)
                                                else ovWindow.focusWindow(modelData.address)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
