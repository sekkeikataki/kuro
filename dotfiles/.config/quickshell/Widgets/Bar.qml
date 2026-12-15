import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import "../Modules"
import "../Services"

PanelWindow {
    id: barWindow

    readonly property bool isFloating: Theme.barStyle === "floating"
    readonly property bool isBottom: Theme.barPosition === "bottom"
    readonly property real sf: Theme.monitorScale(screen ? screen.name : "")

    anchors {
        left: true
        right: true
        top: !isBottom
        bottom: isBottom
    }

    margins {
        top: (isFloating && !isBottom) ? Theme.barMargin : 0
        bottom: (isFloating && isBottom) ? Theme.barMargin : 0
        left: isFloating ? Theme.barMargin : 0
        right: isFloating ? Theme.barMargin : 0
    }

    implicitHeight: Math.round(Theme.barHeight * sf) + (isFloating ? Theme.barMargin : 0)

    exclusionMode: ExclusionMode.Auto
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-bar"
    visible: ShellState.barVisible
    color: "transparent"

    // Active MPRIS player
    readonly property var activePlayer: {
        var list = Mpris.players.values
        if (!list || list.length === 0) return null
        for (var i = 0; i < list.length; i++) {
            if (list[i].playbackState === MprisPlaybackState.Playing) return list[i]
        }
        return list[0]
    }
    readonly property bool isMediaPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    // Enable live CAVA visualizer only when playing & enabled in theme
    Binding {
        target: AudioVisualizer
        property: "enabled"
        value: Theme.barShowMedia && Theme.barShowVisualizer && barWindow.isMediaPlaying
    }

    // Native PipeWire default sink for quick scroll volume
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }
    readonly property var sinkAudio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null

    Rectangle {
        width: parent.width / sf
        height: Theme.barHeight
        y: (barWindow.isFloating && barWindow.isBottom) ? Theme.barMargin : 0
        scale: sf
        transformOrigin: Item.TopLeft

        radius: barWindow.isFloating ? Theme.radius : 0
        color: Theme.surfaceBg
        border.color: barWindow.isFloating ? Theme.glassBorder : Theme.border
        border.width: Theme.borderWidth
        clip: true

        // Subtle accent edge line (toggleable)
        Rectangle {
            visible: Theme.accentLine
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: barWindow.isBottom ? undefined : parent.bottom
            anchors.top: barWindow.isBottom ? parent.top : undefined
            anchors.leftMargin: barWindow.isFloating ? Theme.radius : 0
            anchors.rightMargin: barWindow.isFloating ? Theme.radius : 0
            height: 1
            color: Theme.red
            opacity: 0.75
        }

        Item {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10

            // ==========================================
            // LEFT PANEL: Launcher + Title + Live Media
            // ==========================================
            RowLayout {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: centerPanel.left
                anchors.rightMargin: 12
                spacing: 10

                // Start / Launcher Pill
                Rectangle {
                    width: 30
                    height: 30
                    radius: Theme.radiusSmall
                    color: launcherHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                    border.color: launcherHover.hovered ? Theme.red : Theme.glassBorder
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰣇"
                        font.pixelSize: 16
                        font.family: Theme.monoFont
                        color: launcherHover.hovered ? Theme.red : Theme.fg
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    HoverHandler { id: launcherHover }
                    TapHandler { onTapped: ShellState.launcherVisible = !ShellState.launcherVisible }
                }

                // Live Media Pill + CAVA Mini Visualizer
                Rectangle {
                    visible: Theme.barShowMedia && barWindow.activePlayer !== null
                    height: 30
                    implicitWidth: Math.min(260, mediaRow.implicitWidth + 18)
                    radius: Theme.radiusSmall
                    color: mediaHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                    border.color: barWindow.isMediaPlaying ? Theme.accentGlow : Theme.glassBorder
                    border.width: 1
                    clip: true

                    Behavior on color { ColorAnimation { duration: 140 } }

                    RowLayout {
                        id: mediaRow
                        anchors.centerIn: parent
                        spacing: 7

                        Text {
                            text: barWindow.isMediaPlaying ? "󰏤" : "󰐊"
                            font.pixelSize: 13
                            font.family: Theme.monoFont
                            color: Theme.red
                        }

                        // Live 8-bar CAVA centered mirrored waveform (fixed container prevents vertical jitter)
                        Item {
                            visible: Theme.barShowVisualizer && barWindow.isMediaPlaying
                            Layout.preferredWidth: 30
                            Layout.preferredHeight: 16
                            Layout.alignment: Qt.AlignVCenter

                            Repeater {
                                model: 8
                                delegate: Rectangle {
                                    x: index * 4
                                    width: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: Math.max(2, Math.round((AudioVisualizer.bars[index] || 0) * 0.16))
                                    radius: 1
                                    color: Theme.red
                                    opacity: 0.9

                                    Behavior on height { NumberAnimation { duration: 60 } }
                                }
                            }
                        }

                        Text {
                            Layout.maximumWidth: 160
                            elide: Text.ElideRight
                            text: barWindow.activePlayer ? (barWindow.activePlayer.trackTitle || barWindow.activePlayer.identity || "Media") : ""
                            font.pixelSize: 11
                            font.bold: true
                            font.family: Theme.fontFamily
                            color: Theme.fg
                        }
                    }

                    HoverHandler { id: mediaHover }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: (mouse) => {
                            if (!barWindow.activePlayer) return
                            if (mouse.button === Qt.LeftButton) barWindow.activePlayer.togglePlaying()
                            else if (mouse.button === Qt.RightButton) barWindow.activePlayer.next()
                            else if (mouse.button === Qt.MiddleButton) barWindow.activePlayer.previous()
                        }
                        onWheel: (wheel) => {
                            if (!barWindow.activePlayer) return
                            if (wheel.angleDelta.y > 0) barWindow.activePlayer.next()
                            else barWindow.activePlayer.previous()
                        }
                    }
                }

                // Active Window Title
                Text {
                    visible: Theme.barShowTitle
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Hyprland.activeTitle !== "" ? Hyprland.activeTitle : "Arch Linux · Hyprland"
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.family: Theme.fontFamily
                    color: Theme.fg
                    opacity: Hyprland.activeTitle !== "" ? 0.88 : 0.40
                    Behavior on opacity { NumberAnimation { duration: 180 } }
                }
            }

            // ==========================================
            // CENTER PANEL: Spring-Animated Workspaces
            // ==========================================
            Rectangle {
                id: centerPanel
                anchors.centerIn: parent
                height: 30
                implicitWidth: wsRow.implicitWidth + 12
                radius: Theme.radiusSmall
                color: Theme.alpha(Theme.fg, 0.03)
                border.color: Theme.glassBorder
                border.width: 1

                Row {
                    id: wsRow
                    anchors.centerIn: parent
                    spacing: 5

                    Repeater {
                        model: Hyprland.workspaces

                        delegate: Rectangle {
                            id: wsButton
                            readonly property int monitorWorkspace: Hyprland.monitorWorkspaces[barWindow.screen.name] || Hyprland.activeWorkspace
                            readonly property bool isActive: modelData === monitorWorkspace
                            readonly property bool hasWindows: Hyprland.activeWorkspacesList.indexOf(modelData) !== -1

                            width: isActive ? 34 : 22
                            height: 22
                            radius: Theme.radiusSmall > 6 ? 6 : Theme.radiusSmall

                            color: isActive ? Theme.red : (wsHover.hovered ? Theme.alpha(Theme.fg, 0.08) : "transparent")
                            border.color: isActive ? Theme.red : (hasWindows ? Theme.alpha(Theme.fg, 0.14) : "transparent")
                            border.width: 1

                            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on border.color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.pixelSize: 11
                                font.family: Theme.fontFamily
                                font.bold: isActive || hasWindows
                                color: isActive ? Theme.bg : (hasWindows ? Theme.fg : Theme.fgMuted)
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }

                            // Occupied indicator dot for inactive workspaces with windows
                            Rectangle {
                                visible: hasWindows && !isActive
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 4
                                height: 2
                                radius: 1
                                color: Theme.red
                            }

                            HoverHandler { id: wsHover }
                            TapHandler { onTapped: Hyprland.switchWorkspace(modelData, barWindow.screen.name) }
                        }
                    }
                }

                // Scroll over workspace bar to cycle workspaces
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => {
                        var cur = Hyprland.monitorWorkspaces[barWindow.screen.name] || Hyprland.activeWorkspace
                        var next = wheel.angleDelta.y > 0 ? Math.max(1, cur - 1) : Math.min(10, cur + 1)
                        if (next !== cur) Hyprland.switchWorkspace(next, barWindow.screen.name)
                    }
                }
            }

            // ==========================================
            // RIGHT PANEL: Tray, Volume, Stats, Notif, Clock, Power
            // ==========================================
            RowLayout {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                spacing: 8

                // System Tray
                RowLayout {
                    visible: Theme.barShowTray
                    spacing: 4

                    Repeater {
                        model: SystemTray.items
                        delegate: Rectangle {
                            width: 24; height: 24; radius: 6
                            color: trayHover.hovered ? Theme.surfaceSecondary : "transparent"
                            Image {
                                anchors.centerIn: parent
                                width: 16; height: 16
                                source: modelData.icon || ""
                                fillMode: Image.PreserveAspectFit
                            }
                            HoverHandler { id: trayHover }
                            TapHandler { onTapped: modelData.activate() }
                        }
                    }
                }

                // Interactive Native PipeWire Volume Pill
                Rectangle {
                    visible: barWindow.sinkAudio !== null
                    height: 30
                    implicitWidth: volRow.implicitWidth + 14
                    radius: Theme.radiusSmall
                    color: volHover.hovered ? Theme.surfaceSecondary : Theme.alpha(Theme.fg, 0.04)
                    border.color: volHover.hovered ? Theme.red : Theme.glassBorder
                    border.width: 1

                    RowLayout {
                        id: volRow
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            text: (barWindow.sinkAudio && barWindow.sinkAudio.muted) ? "󰖁" : "󰕾"
                            font.pixelSize: 13
                            font.family: Theme.monoFont
                            color: (barWindow.sinkAudio && barWindow.sinkAudio.muted) ? Theme.fgMuted : Theme.red
                        }
                        Text {
                            text: barWindow.sinkAudio ? Math.round(barWindow.sinkAudio.volume * 100) + "%" : "--"
                            font.pixelSize: 11
                            font.family: Theme.monoFont
                            color: Theme.fg
                        }
                    }

                    HoverHandler { id: volHover }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            if (barWindow.sinkAudio) barWindow.sinkAudio.muted = !barWindow.sinkAudio.muted
                        }
                        onWheel: (wheel) => {
                            if (!barWindow.sinkAudio) return
                            var delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                            barWindow.sinkAudio.volume = Math.max(0.0, Math.min(1.5, barWindow.sinkAudio.volume + delta))
                        }
                    }
                }

                // System Metrics Pill
                Rectangle {
                    visible: Theme.barShowStats
                    height: 30
                    implicitWidth: statsRow.implicitWidth + 16
                    radius: Theme.radiusSmall
                    color: statsHover.hovered ? Theme.surfaceSecondary : Theme.alpha(Theme.fg, 0.04)
                    border.color: statsHover.hovered ? Theme.red : Theme.glassBorder
                    border.width: 1

                    RowLayout {
                        id: statsRow
                        anchors.centerIn: parent
                        spacing: 9

                        Row {
                            spacing: 4
                            Text { text: "󰻠"; font.pixelSize: 13; color: Theme.red; font.family: Theme.monoFont }
                            Text { text: SystemStats.cpu + "%"; font.pixelSize: 11; font.family: Theme.monoFont; color: Theme.fg }
                        }
                        Row {
                            spacing: 4
                            Text { text: "󰍛"; font.pixelSize: 13; color: Theme.red; font.family: Theme.monoFont }
                            Text { text: SystemStats.ram + "%"; font.pixelSize: 11; font.family: Theme.monoFont; color: Theme.fg }
                        }
                        Row {
                            spacing: 4
                            Text { text: "󰏈"; font.pixelSize: 13; color: Theme.red; font.family: Theme.monoFont }
                            Text { text: SystemStats.cpuTemp + "°"; font.pixelSize: 11; font.family: Theme.monoFont; color: Theme.fg }
                        }

                        // Battery (hidden on machines without one)
                        Row {
                            spacing: 4
                            visible: SystemStats.battery > 0
                            Text {
                                text: SystemStats.batteryCharging ? "󰂄" : (SystemStats.battery <= 15 ? "󰁺" : (SystemStats.battery <= 40 ? "󰁽" : "󰁿"))
                                font.pixelSize: 14; color: Theme.red; font.family: "Outfit"
                            }
                            Text {
                                text: SystemStats.battery + "%"
                                font.pixelSize: 11; font.family: "Outfit"
                                color: SystemStats.battery <= 15 && !SystemStats.batteryCharging ? Theme.red : Theme.fg
                            }
                        }
                    }

                    HoverHandler { id: statsHover }
                    TapHandler { onTapped: ShellState.systemMonitorVisible = !ShellState.systemMonitorVisible }
                }

                // Notification Bell Pill
                Rectangle {
                    id: notificationSquare
                    readonly property int notificationCount: (NotificationService.server && NotificationService.server.trackedNotifications && NotificationService.server.trackedNotifications.values) ? NotificationService.server.trackedNotifications.values.length : 0
                    readonly property bool hasNotifications: notificationCount > 0

                    width: 30; height: 30; radius: Theme.radiusSmall
                    color: bellMouseArea.containsMouse ? Theme.surfaceSecondary : Theme.alpha(Theme.fg, 0.04)
                    border.color: bellMouseArea.containsMouse ? Theme.red : Theme.glassBorder
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: ShellState.dndEnabled ? "󰂛" : "󰂚"
                        font.pixelSize: 14
                        font.family: Theme.monoFont
                        color: ShellState.dndEnabled ? Theme.fgDark : (notificationSquare.hasNotifications ? Theme.red : Theme.fgMuted)
                    }

                    Rectangle {
                        anchors.top: parent.top; anchors.topMargin: -2
                        anchors.right: parent.right; anchors.rightMargin: -2
                        width: 14; height: 14; radius: 7
                        color: Theme.red
                        visible: notificationSquare.hasNotifications && !ShellState.dndEnabled
                        Text {
                            anchors.centerIn: parent
                            text: notificationSquare.notificationCount
                            font.pixelSize: 8; font.bold: true; font.family: Theme.fontFamily; color: Theme.bg
                        }
                    }

                    MouseArea {
                        id: bellMouseArea
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        hoverEnabled: true
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.LeftButton) ShellState.notificationCenterVisible = !ShellState.notificationCenterVisible
                            else if (mouse.button === Qt.RightButton) ShellState.dndEnabled = !ShellState.dndEnabled
                        }
                    }
                }

                // Clock / Control Center Pill
                Rectangle {
                    visible: Theme.barShowClock
                    height: 30
                    implicitWidth: clockLayout.implicitWidth + 18
                    radius: Theme.radiusSmall
                    color: clockHover.hovered ? Theme.surfaceSecondary : Theme.alpha(Theme.fg, 0.04)
                    border.color: clockHover.hovered ? Theme.red : Theme.glassBorder
                    border.width: 1

                    RowLayout {
                        id: clockLayout
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            id: timeText
                            font.pixelSize: 12
                            font.bold: true
                            font.family: Theme.monoFont
                            color: Theme.fg
                        }
                        Text {
                            id: dateText
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            color: Theme.red
                            opacity: 0.9
                        }
                    }

                    Timer {
                        interval: 1000
                        running: ShellState.barVisible
                        repeat: true
                        triggeredOnStart: true
                        onTriggered: {
                            var date = new Date()
                            timeText.text = date.toLocaleTimeString(Qt.locale(), Theme.barShowSeconds ? "hh:mm:ss" : "hh:mm")
                            dateText.text = date.toLocaleDateString(Qt.locale(), "ddd MMM dd")
                        }
                    }

                    HoverHandler { id: clockHover }
                    TapHandler { onTapped: ShellState.controlCenterVisible = !ShellState.controlCenterVisible }
                }

                // Power / Session Trigger
                Rectangle {
                    width: 30; height: 30; radius: Theme.radiusSmall
                    color: powerHover.hovered ? Theme.red : Theme.alpha(Theme.fg, 0.04)
                    border.color: powerHover.hovered ? Theme.red : Theme.glassBorder
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        font.pixelSize: 14
                        font.family: Theme.monoFont
                        color: powerHover.hovered ? Theme.bg : Theme.red
                    }

                    HoverHandler { id: powerHover }
                    TapHandler { onTapped: ShellState.sessionMenuVisible = !ShellState.sessionMenuVisible }
                }
            }
        }
    }
}
