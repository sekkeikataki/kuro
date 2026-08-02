import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../../Services"
import "../../Modules"

PanelWindow {
    id: detailsWindow
    
    property var targetScreen: {
        for (var i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === "HDMI-A-1") return Quickshell.screens[i];
        }
        return Quickshell.screens[Quickshell.screens.length > 0 ? Quickshell.screens.length - 1 : 0];
    }
    
    screen: targetScreen
    visible: ShellState.aiDetailsVisible && ShellState.aiSidebarVisible

    anchors { top: true; bottom: true; right: true }
    
    // Position it to the left of the main sidebar (now 500 width + 8 margin + 8 gap)
    margins { top: 8; bottom: 8; right: 516 }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-ai-details"

    implicitWidth: 650
    color: "transparent"

    Rectangle {
        id: container
        anchors.fill: parent
        color: Theme.bg
        radius: 12
        border.color: Theme.border
        border.width: 1
        clip: true

        opacity: detailsWindow.visible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 200 } }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Header
            Rectangle {
                Layout.fillWidth: true; Layout.preferredHeight: 40; color: Theme.bgSecondary
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 8
                    Text { text: "AGENT EXECUTION LOG"; font.pixelSize: 10; font.bold: true; font.family: "Outfit"; font.letterSpacing: 1.2; color: Theme.fgMuted }
                    Item { Layout.fillWidth: true }
                    Text { text: ShellState.activeAiModel; font.pixelSize: 9; font.family: "Outfit"; color: Theme.fgDark }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }
            }

            // Log View
            ListView {
                id: logList
                Layout.fillWidth: true; Layout.fillHeight: true; model: ShellState.agentEvents; clip: true; spacing: 6
                topMargin: 10; bottomMargin: 10; leftMargin: 12; rightMargin: 12

                delegate: ColumnLayout {
                    width: logList.width - 24
                    spacing: 4

                    // Header Tag
                    RowLayout {
                        spacing: 6
                        Rectangle {
                            width: 70; height: 18; radius: 4
                            color: {
                                if (modelData.type === "tool_call") return Theme.redBg;
                                if (modelData.type === "tool_result") return "#0a2d0a";
                                if (modelData.type === "raw_log") return "#1a1a2e";
                                return Theme.bgTertiary;
                            }
                            border.color: {
                                if (modelData.type === "tool_call") return Theme.red;
                                if (modelData.type === "tool_result") return "#22ff22";
                                if (modelData.type === "raw_log") return "#4e4e9e";
                                return Theme.border;
                            }
                            Text {
                                anchors.centerIn: parent
                                text: {
                                    if (modelData.type === "raw_log" && modelData.data) return modelData.data.type.toUpperCase();
                                    return modelData.type.toUpperCase().replace("_", " ");
                                }
                                font.pixelSize: 8; font.bold: true; color: parent.border.color
                            }
                        }
                        
                        Text {
                            text: {
                                if (modelData.type === "tool_call") return modelData.name;
                                if (modelData.type === "tool_result") return "ID: " + modelData.id.substring(0, 8) + "... [" + modelData.status + "]";
                                if (modelData.type === "raw_log" && modelData.data && modelData.data.role) return "@" + modelData.data.role;
                                return "";
                            }
                            font.pixelSize: 9; font.family: "JetBrains Mono"; color: Theme.fg
                        }
                    }

                    // Content
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: contentText.implicitHeight + 12
                        color: "#050505"
                        radius: 6
                        border.color: "#111"

                        Text {
                            id: contentText
                            anchors.fill: parent
                            anchors.margins: 8
                            text: {
                                if (modelData.type === "text") return modelData.content;
                                if (modelData.type === "tool_call") return JSON.stringify(modelData.params, null, 2);
                                if (modelData.type === "tool_result") return (modelData.output || "Success").toString();
                                if (modelData.type === "raw_log") return JSON.stringify(modelData.data, null, 2);
                                return "";
                            }
                            font.pixelSize: 9; font.family: "JetBrains Mono"; color: Theme.fgMuted; wrapMode: Text.Wrap
                        }
                    }
                }
                
                onCountChanged: Qt.callLater(scrollTimer.restart)
            }
        }
    }

    Timer { id: scrollTimer; interval: 50; onTriggered: logList.positionViewAtEnd() }
}
