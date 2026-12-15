import "../Modules"
import "../Services"
import QtQuick
import QtQuick.Layouts
import QtQuick.Window

Window {
    id: settingsWindow

    property string activePage: "Theming"
    property bool isRecordingKeybind: false
    property bool isPinned: false

    // Page navigation history
    property var history: ["Theming"]
    property int historyIndex: 0
    property bool _navigatingHistory: false

    function navigateTo(pageName) {
        if (!pageName || pageName === activePage) return
        if (!_navigatingHistory) {
            var next = history.slice(0, historyIndex + 1)
            next.push(pageName)
            if (next.length > 30) next.shift()
            history = next
            historyIndex = history.length - 1
        }
        activePage = pageName
    }

    function goBack() {
        if (historyIndex > 0) {
            _navigatingHistory = true
            historyIndex -= 1
            activePage = history[historyIndex]
            _navigatingHistory = false
        }
    }

    function goForward() {
        if (historyIndex < history.length - 1) {
            _navigatingHistory = true
            historyIndex += 1
            activePage = history[historyIndex]
            _navigatingHistory = false
        }
    }

    readonly property var activePageMeta: {
        var list = sidebarPanel ? sidebarPanel.allPages : []
        for (var i = 0; i < list.length; i++) {
            if (list[i].name === activePage) return list[i]
        }
        return { name: activePage, icon: "󰒓", category: "System" }
    }

    width: 1240
    height: 790
    minimumWidth: 960
    minimumHeight: 620
    title: "Quickshell Settings"
    flags: Qt.FramelessWindowHint | Qt.Window | (isPinned ? Qt.WindowStaysOnTopHint : 0)
    visible: ShellState.settingsVisible
    color: "transparent"

    onVisibleChanged: {
        if (visible) settingsWindow.requestActivate()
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

    Shortcut {
        sequence: "Ctrl+K"
        context: Qt.ApplicationShortcut
        enabled: !settingsWindow.isRecordingKeybind
        onActivated: sidebarPanel.focusSearch()
    }

    Shortcut {
        sequence: "Alt+Left"
        context: Qt.ApplicationShortcut
        enabled: !settingsWindow.isRecordingKeybind
        onActivated: settingsWindow.goBack()
    }

    Shortcut {
        sequence: "Alt+Right"
        context: Qt.ApplicationShortcut
        enabled: !settingsWindow.isRecordingKeybind
        onActivated: settingsWindow.goForward()
    }

    // Main frosted glass shell
    Rectangle {
        anchors.fill: parent
        color: Theme.surfaceBg
        radius: Theme.radius
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

        // Subtle top accent highlight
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
            z: 10
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Upgraded Top Bar / Drag Handle / History / Quick Controls
            SettingsHeader {
                Layout.fillWidth: true
                windowTarget: settingsWindow
            }

            // Divider under header
            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.glassBorder
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Upgraded Sidebar
                SettingsSidebar {
                    id: sidebarPanel
                    Layout.fillHeight: true
                    width: 242
                }

                // Main Content Surface
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    color: Theme.surfaceSecondary

                    // Rich Page Hero Header
                    Rectangle {
                        id: contentHeader
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 68
                        color: "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 28
                            anchors.rightMargin: 28
                            spacing: 14

                            Rectangle {
                                width: 38
                                height: 38
                                radius: Theme.radiusSmall
                                color: Theme.redBg
                                border.color: Theme.accentGlow
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: settingsWindow.activePageMeta.icon || "󰒓"
                                    font.pixelSize: 18
                                    font.family: Theme.monoFont
                                    color: Theme.red
                                }
                            }

                            ColumnLayout {
                                spacing: 1
                                Layout.alignment: Qt.AlignVCenter

                                Text {
                                    text: settingsWindow.activePage
                                    font.pixelSize: 19
                                    font.bold: true
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                }

                                Text {
                                    text: (settingsWindow.activePageMeta.category || "System") + "  ·  Ctrl+K to search"
                                    font.pixelSize: 11
                                    font.family: Theme.fontFamily
                                    color: Theme.fgMuted
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.leftMargin: 28
                            anchors.rightMargin: 28
                            height: 1
                            color: Theme.glassBorder
                        }
                    }

                    // Smooth Animated Page Loader
                    Loader {
                        id: pageLoader
                        active: ShellState.settingsVisible
                        anchors.fill: parent
                        anchors.leftMargin: 28
                        anchors.rightMargin: 24
                        anchors.bottomMargin: 20
                        anchors.topMargin: 76
                        source: "pages/" + settingsWindow.activePage.replace(/\s+/g, "") + "Settings.qml"

                        onSourceChanged: {
                            opacity = 0.0
                            fadeInAnim.restart()
                        }

                        NumberAnimation {
                            id: fadeInAnim
                            target: pageLoader
                            property: "opacity"
                            from: 0.0
                            to: 1.0
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
    }
}
