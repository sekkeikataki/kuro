import QtQuick
import QtQuick.Layouts
import "../../Services"
import "../../Modules"

// Scrollable list of workspaces
Rectangle {
    id: workspaceListRoot
    color: "transparent"
    
    Flickable {
        anchors.fill: parent
        contentWidth: workspaceRow.width
        clip: true
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds

        Row {
            id: workspaceRow
            spacing: 6
            padding: 10

            Repeater {
                model: ShellState.workspaces
                
                Rectangle {
                    required property string modelData
                    width: Math.max(70, wsLabel.implicitWidth + 24)
                    height: 30
                    radius: 8
                    color: ShellState.activeWorkspace === modelData ? Theme.redBg : Theme.bgSecondary
                    border.color: ShellState.activeWorkspace === modelData ? Theme.red : Theme.border
                    border.width: 1

                    Text {
                        id: wsLabel
                        anchors.centerIn: parent
                        text: modelData.toUpperCase()
                        font.pixelSize: 10
                        font.bold: true
                        font.family: "Outfit"
                        font.letterSpacing: 1.0
                        color: ShellState.activeWorkspace === modelData ? Theme.red : Theme.fgMuted
                    }

                    HoverHandler { id: wsHover }
                    TapHandler {
                        onTapped: AiService.switchWorkspace(parent.modelData)
                    }
                    
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
            }
        }
    }
}
