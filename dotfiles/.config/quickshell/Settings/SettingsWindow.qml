import "../Modules"
import "../Services"
import QtQuick
import QtQuick.Layouts
import QtQuick.Window

Window {
    id: settingsWindow

    property string activePage: "Network"
    property bool isRecordingKeybind: false

    width: 1024
    height: 576
    title: "Quickshell Settings"
    flags: Qt.FramelessWindowHint | Qt.Window
    visible: ShellState.settingsVisible
    color: "transparent"
    onVisibleChanged: {
        if (visible)
            settingsWindow.requestActivate();

    }

    Shortcut {
        sequence: "Meta+Q"
        context: Qt.ApplicationShortcut
        enabled: !settingsWindow.isRecordingKeybind
        onActivated: ShellState.settingsVisible = false
    }

    Shortcut {
        sequence: "Alt+F4"
        context: Qt.ApplicationShortcut
        enabled: !settingsWindow.isRecordingKeybind
        onActivated: ShellState.settingsVisible = false
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        radius: 12
        border.color: Theme.red
        border.width: 1
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // WINDOW HEADER (Titlebar / Drag Handle)
            SettingsHeader {
                Layout.fillWidth: true
                windowTarget: settingsWindow
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // SIDEBAR
                SettingsSidebar {
                    Layout.fillHeight: true
                    width: 200
                }

                // MAIN CONTENT
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.bgSecondary

                    // Header in content area
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 60
                        color: "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 24
                            anchors.verticalCenter: parent.verticalCenter
                            text: settingsWindow.activePage.toUpperCase()
                            font.pixelSize: 18
                            font.bold: true
                            font.family: "Outfit"
                            color: Theme.fg
                        }

                    }

                    // Content Loader
                    Loader {
                        id: pageLoader

                        anchors.fill: parent
                        anchors.margins: 24
                        anchors.topMargin: 60
                        source: "pages/" + settingsWindow.activePage.replace(/\s+/g, "") + "Settings.qml"
                    }

                }

            }

        }

    }

}
