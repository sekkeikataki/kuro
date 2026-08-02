import QtQuick
import QtQuick.Layouts
import "../Modules"
import "../Services"

Rectangle {
    id: root
    height: 40
    color: "transparent"
    
    property var windowTarget: null
    property bool isPinned: false

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 10
        spacing: 0

        // Drag Handle Area
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "SYSTEM SETTINGS"
                font.pixelSize: 10
                font.bold: true
                font.family: "Outfit"
                font.letterSpacing: 1
                color: Theme.fgDark
            }

            MouseArea {
                anchors.fill: parent

                onPressed: (mouse) => {
                    if (windowTarget && typeof windowTarget.startSystemMove === "function") {
                        windowTarget.startSystemMove()
                    }
                }
            }
        }

        // Window Controls
        RowLayout {
            spacing: 5
            
            // Pin Button
            Rectangle {
                width: 30
                height: 30
                radius: 15
                color: root.isPinned ? Theme.redBg : "transparent"
                Text {
                    anchors.centerIn: parent
                    text: "󰐃"
                    font.pixelSize: 14
                    color: root.isPinned ? Theme.red : Theme.fgDark
                }
                TapHandler {
                    onTapped: root.isPinned = !root.isPinned
                }
            }

            // Close Button
            Rectangle {
                id: closeBtn
                width: 30
                height: 30
                radius: 15
                color: "transparent"
                Text {
                    id: closeText
                    anchors.centerIn: parent
                    text: "󰅖"
                    font.pixelSize: 16
                    color: Theme.fgDark
                }
                
                states: [
                    State {
                        name: "hover"
                        when: closeMouse.containsMouse
                        PropertyChanges { target: closeBtn; color: Theme.redBg }
                        PropertyChanges { target: closeText; color: Theme.red }
                    }
                ]

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: ShellState.settingsVisible = false
                }
            }
        }
    }
}
