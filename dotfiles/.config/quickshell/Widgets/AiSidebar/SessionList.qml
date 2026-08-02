import QtQuick
import QtQuick.Layouts
import "../../Services"
import "../../Modules"

Rectangle {
    id: sessionListRoot
    color: "transparent"
    property var sessions: []

    Connections {
        target: AiService
        function onSessionListReceived(list) { sessionListRoot.sessions = list }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12; anchors.rightMargin: 12; spacing: 0
        Flickable {
            Layout.fillWidth: true; Layout.fillHeight: true
            contentWidth: sessionRow.width; clip: true
            flickableDirection: Flickable.HorizontalFlick
            Row {
                id: sessionRow; spacing: 6; anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: sessionListRoot.sessions
                    Rectangle {
                        required property string modelData
                        width: sessionLabel.implicitWidth + 24; height: 28; radius: 6
                        color: ShellState.activeAiSession === modelData ? Theme.redBg : "transparent"
                        border.color: ShellState.activeAiSession === modelData ? Theme.red : Theme.border
                        border.width: 1
                        Text {
                            id: sessionLabel; anchors.centerIn: parent; text: modelData
                            font.pixelSize: 11; font.family: "Outfit"
                            font.bold: ShellState.activeAiSession === modelData
                            color: ShellState.activeAiSession === modelData ? Theme.red : Theme.fgMuted
                        }
                        TapHandler {
                            onTapped: {
                                ShellState.activeAiSession = modelData;
                                AiService.loadSession(modelData);
                            }
                        }
                        HoverHandler { id: tabHover }
                    }
                }
            }
        }
        Rectangle {
            width: 28; height: 28; radius: 6
            color: newSessionHover.hovered ? Theme.bgTertiary : "transparent"
            border.color: Theme.border; border.width: 1
            Text { anchors.centerIn: parent; text: "+"; font.pixelSize: 14; color: Theme.fgMuted }
            HoverHandler { id: newSessionHover }
            TapHandler {
                onTapped: {
                    var name = "session-" + (sessionListRoot.sessions.length + 1);
                    AiService.createSession(name, ShellState.activeAiModel);
                    ShellState.activeAiSession = name;
                }
            }
        }
    }
}
