import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: dockWindow

    anchors { bottom: true }
    margins { bottom: Theme.barPosition === "bottom" ? (Theme.barHeight + Theme.barMargin * 2 + 6) : 6 }

    implicitWidth: Math.max(260, dockRow.implicitWidth + 32)
    implicitHeight: 62

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-bar"

    visible: Theme.dockEnabled
    color: "transparent"

    property bool revealed: !Theme.dockAutoHide || hoverZone.hovered || dockHover.hovered
    property var runningClasses: ({})

    readonly property var pinnedApps: [
        { name: "Terminal",  cls: "alacritty",     icon: "Alacritty",          cmd: "alacritty" },
        { name: "Browser",   cls: "vivaldi-stable", icon: "vivaldi",           cmd: "vivaldi-stable" },
        { name: "Files",     cls: "org.kde.dolphin", icon: "system-file-manager", cmd: "dolphin" },
        { name: "Launcher",  cls: "__launcher",    icon: "applications-other", cmd: "quickshell ipc call shell toggleLauncher" },
        { name: "Overview",  cls: "__overview",    icon: "preferences-system-windows", cmd: "quickshell ipc call shell toggleWindowOverview" },
        { name: "Settings",  cls: "__settings",    icon: "preferences-system", cmd: "quickshell ipc call shell toggleSettings" }
    ]

    Timer {
        interval: 2500
        running: dockWindow.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            clientsCheck.running = false
            clientsCheck.running = true
        }
    }

    Process {
        id: clientsCheck
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var list = JSON.parse(text)
                    var map = {}
                    for (var i = 0; i < list.length; i++) {
                        var cls = (list[i].class || "").toLowerCase()
                        if (cls && !map[cls]) map[cls] = list[i].address
                    }
                    dockWindow.runningClasses = map
                } catch (e) {}
            }
        }
    }

    Process { id: dockExec }

    function activateApp(item) {
        var addr = runningClasses[item.cls.toLowerCase()]
        dockExec.running = false
        if (addr) {
            dockExec.command = ["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + addr + '" })']
        } else if (item.cmd.startsWith("quickshell ")) {
            dockExec.command = ["bash", "-c", item.cmd]
        } else {
            dockExec.command = ["hyprctl", "dispatch", 'hl.dsp.exec_cmd("' + item.cmd + '")']
        }
        dockExec.running = true
    }

    // Thin bottom edge trigger strip when auto-hidden
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 8
        HoverHandler { id: hoverZone }
    }

    Rectangle {
        id: dockPill
        anchors.horizontalCenter: parent.horizontalCenter
        y: dockWindow.revealed ? 4 : (dockWindow.implicitHeight + 12)
        width: dockRow.implicitWidth + 24
        height: 52
        radius: Theme.radius + 4
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        opacity: dockWindow.revealed ? 1.0 : 0.0

        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }

        HoverHandler { id: dockHover }

        RowLayout {
            id: dockRow
            anchors.centerIn: parent
            spacing: 8

            Repeater {
                model: dockWindow.pinnedApps
                delegate: Rectangle {
                    readonly property bool isRunning: !!dockWindow.runningClasses[modelData.cls.toLowerCase()]
                    readonly property string ico: Quickshell.iconPath(modelData.icon, true)

                    width: 40; height: 40
                    radius: Theme.radiusSmall + 2
                    color: itemHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                    border.color: itemHover.hovered ? Theme.red : (isRunning ? Theme.accentGlow : "transparent")
                    border.width: 1
                    scale: itemHover.hovered ? 1.12 : 1.0

                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Image {
                        id: dImg
                        anchors.centerIn: parent
                        width: 24; height: 24
                        source: ico
                        visible: ico !== "" && status === Image.Ready
                        sourceSize.width: 48; sourceSize.height: 48
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: !dImg.visible
                        text: "󰀻"
                        font.pixelSize: 18; font.family: Theme.monoFont; color: Theme.red
                    }

                    // Running dot
                    Rectangle {
                        visible: isRunning
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 6; height: 3; radius: 2
                        color: Theme.red
                    }

                    HoverHandler { id: itemHover }
                    TapHandler { onTapped: dockWindow.activateApp(modelData) }
                }
            }
        }
    }
}
