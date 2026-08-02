import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "AiSidebar"
import "../Services"
import "../Modules"

// Main AI Sidebar: contains hover trigger zone + slide-out panel
QtObject {
    id: aiSidebarRoot

    readonly property var targetScreen: {
        for (var i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === "HDMI-A-1") return Quickshell.screens[i];
        }
        return Quickshell.screens[Quickshell.screens.length > 0 ? Quickshell.screens.length - 1 : 0];
    }

    property DetailsWindow details: DetailsWindow {}

    property PanelWindow triggerZone: PanelWindow {
        id: hoverTrigger
        screen: aiSidebarRoot.targetScreen
        visible: !ShellState.aiSidebarVisible
        anchors { top: true; bottom: true; right: true }
        margins { top: 0; bottom: 0 }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        implicitWidth: 6
        color: "transparent"
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: hoverTimer.start()
            onExited: hoverTimer.stop()
        }
        Timer {
            id: hoverTimer
            interval: 300
            onTriggered: ShellState.aiSidebarVisible = true
        }
    }

    property PanelWindow sidebarPanel: PanelWindow {
        id: sidebarPanel
        screen: aiSidebarRoot.targetScreen
        visible: ShellState.aiSidebarVisible
        anchors { top: true; bottom: true; right: true }
        margins { top: 8; bottom: 8; right: 8 }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "quickshell-ai-sidebar"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        implicitWidth: 500
        color: "transparent"

        Rectangle {
            id: sidebarContainer
            anchors.fill: parent
            color: Theme.bg
            radius: 12
            border.color: Theme.border
            border.width: 1
            clip: true

            opacity: ShellState.aiSidebarVisible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Header Bar
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 40
                    color: Theme.bgSecondary

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 10
                        spacing: 8
                        Rectangle { width: 8; height: 8; radius: 4; color: Theme.red }
                        Text {
                            text: "AI SESSIONS"
                            font.pixelSize: 11; font.bold: true; font.family: "Outfit"
                            font.letterSpacing: 1.5; color: Theme.fg
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            width: 44; height: 24; radius: 4
                            color: usageHover.hovered ? Theme.bgTertiary : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: {
                                    var pct = (ShellState.sessionTotalTokens / ShellState.sessionLimit) * 100;
                                    return pct.toFixed(1) + "%";
                                }
                                font.pixelSize: 10; font.bold: true
                                color: ShellState.aiUsageVisible ? Theme.red : Theme.fgMuted
                                font.family: "Outfit"
                            }
                            HoverHandler { id: usageHover }
                            TapHandler { onTapped: ShellState.aiUsageVisible = !ShellState.aiSidebarVisible }
                        }
                        Rectangle {
                            width: 24; height: 24; radius: 4
                            color: closeHover.hovered ? Theme.bgTertiary : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: "✕"; font.pixelSize: 12
                                color: Theme.fgMuted; font.family: "Outfit"
                            }
                            HoverHandler { id: closeHover }
                            TapHandler { onTapped: ShellState.aiSidebarVisible = false }
                        }
                    }
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }
                }

                SessionList {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 45
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    Rectangle {
                        id: detailsToggle
                        Layout.fillHeight: true
                        Layout.preferredWidth: 20
                        color: detailsToggleHover.hovered ? Theme.bgSecondary : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: ShellState.aiDetailsVisible ? "›" : "‹"
                            font.pixelSize: 22; font.bold: true
                            color: detailsToggleHover.hovered ? Theme.red : Theme.redMuted
                            opacity: detailsToggleHover.hovered ? 1.0 : 0.5
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                        Rectangle {
                            anchors.right: parent.right
                            width: 1; height: parent.height
                            color: Theme.border
                            opacity: 0.3
                        }
                        HoverHandler { id: detailsToggleHover }
                        TapHandler { onTapped: ShellState.aiDetailsVisible = !ShellState.aiDetailsVisible }
                    }

                    ChatView {
                        objectName: "chatView"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                    }
                }

                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Theme.border }

                InputBar {
                    Layout.fillWidth: true
                    Layout.preferredHeight: ShellState.aiUsageVisible ? 320 : 150
                }
            }
        }
    }
}
