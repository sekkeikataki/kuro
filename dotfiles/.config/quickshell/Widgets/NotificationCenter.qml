import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../Modules"
import "../Services"

PanelWindow {
    id: ncWindow

    readonly property bool isBottom: Theme.barPosition === "bottom"
    readonly property int barOffset: Theme.barHeight + (Theme.barStyle === "floating" ? Theme.barMargin * 2 : 0) + 8

    anchors {
        right: true
        top: !isBottom
        bottom: isBottom
    }
    margins {
        top: !isBottom ? barOffset : 0
        bottom: isBottom ? barOffset : 0
        right: 10
    }
    implicitWidth: 370
    implicitHeight: 540

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-notif"

    visible: ShellState.notificationCenterVisible
    color: "transparent"

    onVisibleChanged: {
        if (visible) {
            ShellState.controlCenterVisible = false
            ShellState.systemMonitorVisible = false
        }
    }

    readonly property var notifList: (NotificationService.server && NotificationService.server.trackedNotifications && NotificationService.server.trackedNotifications.values)
        ? NotificationService.server.trackedNotifications.values
        : []

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius + 2
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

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
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "NOTIFICATIONS"
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1.4
                    font.family: Theme.fontFamily
                    color: Theme.red
                }

                Rectangle {
                    implicitHeight: 20
                    implicitWidth: cLbl.implicitWidth + 12
                    radius: 5
                    color: Theme.redBg
                    Text {
                        id: cLbl
                        anchors.centerIn: parent
                        text: ncWindow.notifList.length.toString()
                        font.pixelSize: 10
                        font.bold: true
                        font.family: Theme.monoFont
                        color: Theme.red
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitHeight: 26
                    implicitWidth: dndLbl.implicitWidth + 16
                    radius: 6
                    color: ShellState.dndEnabled ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                    border.color: ShellState.dndEnabled ? Theme.red : Theme.glassBorder
                    Text {
                        id: dndLbl
                        anchors.centerIn: parent
                        text: ShellState.dndEnabled ? "󰂛 DND" : "󰂚 DND"
                        font.pixelSize: 10
                        font.bold: ShellState.dndEnabled
                        font.family: Theme.fontFamily
                        color: ShellState.dndEnabled ? Theme.red : Theme.fgMuted
                    }
                    TapHandler { onTapped: ShellState.dndEnabled = !ShellState.dndEnabled }
                }

                Rectangle {
                    visible: ncWindow.notifList.length > 0
                    implicitHeight: 26
                    implicitWidth: clrLbl.implicitWidth + 16
                    radius: 6
                    color: clrHover.hovered ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                    border.color: clrHover.hovered ? Theme.red : Theme.glassBorder
                    Text {
                        id: clrLbl
                        anchors.centerIn: parent
                        text: "Clear"
                        font.pixelSize: 10
                        font.family: Theme.fontFamily
                        color: clrHover.hovered ? Theme.red : Theme.fgMuted
                    }
                    HoverHandler { id: clrHover }
                    TapHandler {
                        onTapped: {
                            var copy = ncWindow.notifList.slice()
                            for (var i = 0; i < copy.length; i++) copy[i].dismiss()
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.glassBorder }

            // List
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: ncWindow.notifList
                spacing: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    width: ListView.view.width
                    implicitHeight: cardCol.implicitHeight + 20
                    height: implicitHeight
                    radius: Theme.radiusSmall
                    color: Theme.alpha(Theme.fg, 0.04)
                    border.color: Theme.glassBorder
                    border.width: 1

                    ColumnLayout {
                        id: cardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                width: 26; height: 26; radius: 6
                                color: Theme.redBg
                                Image {
                                    id: ico
                                    anchors.centerIn: parent
                                    width: 16; height: 16
                                    source: modelData.appIcon ? Quickshell.iconPath(modelData.appIcon, true) : ""
                                    visible: source !== "" && status === Image.Ready
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: !ico.visible
                                    text: "󰂚"
                                    font.pixelSize: 13
                                    font.family: Theme.monoFont
                                    color: Theme.red
                                }
                            }

                            Text {
                                text: modelData.appName || "App"
                                font.pixelSize: 10
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: Theme.red
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: "󰅖"
                                font.pixelSize: 12
                                font.family: Theme.monoFont
                                color: Theme.fgMuted
                                TapHandler { onTapped: modelData.dismiss() }
                            }
                        }

                        Text {
                            text: modelData.summary || ""
                            font.pixelSize: 12
                            font.bold: true
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: (modelData.body || "") !== ""
                            text: modelData.body || ""
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // Empty State
            ColumnLayout {
                visible: ncWindow.notifList.length === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6
                Item { Layout.fillHeight: true }
                Text { Layout.alignment: Qt.AlignHCenter; text: "󰂚"; font.pixelSize: 32; font.family: Theme.monoFont; color: Theme.fgDark }
                Text { Layout.alignment: Qt.AlignHCenter; text: "All caught up"; font.pixelSize: 13; font.bold: true; font.family: Theme.fontFamily; color: Theme.fgMuted }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
