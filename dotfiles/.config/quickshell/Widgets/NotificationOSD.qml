import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../Modules"
import "../Services"

PanelWindow {
    id: osdWindow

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
    implicitWidth: 360
    implicitHeight: 540

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-osd"

    color: "transparent"
    visible: toastsModel.count > 0

    ListModel { id: toastsModel }

    Connections {
        target: NotificationService
        function onNewNotification(notification) {
            if (ShellState.dndEnabled) return
            var sum = (notification.summary || "").toLowerCase()
            if (sum.includes("volume") || sum.includes("brightness") || sum.includes("mute")) return

            if (toastsModel.count >= 4) toastsModel.remove(toastsModel.count - 1)
            toastsModel.insert(0, {
                "notifId": notification.id,
                "appName": notification.appName || "Notification",
                "summary": notification.summary || "",
                "body": notification.body || "",
                "appIcon": notification.appIcon || "",
                "timeout": 4500
            })
        }
    }

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: !osdWindow.isBottom ? parent.top : undefined
        anchors.bottom: osdWindow.isBottom ? parent.bottom : undefined
        spacing: 8

        Repeater {
            model: toastsModel
            delegate: Rectangle {
                id: toastCard
                width: osdWindow.implicitWidth
                implicitHeight: toastCol.implicitHeight + 24
                height: implicitHeight
                radius: Theme.radius
                color: Theme.surfaceBg
                border.color: Theme.accentGlow
                border.width: Theme.borderWidth
                clip: true

                property real progress: 1.0

                NumberAnimation on progress {
                    from: 1.0; to: 0.0
                    duration: model.timeout || 4500
                    running: !toastHover.hovered
                    onFinished: {
                        for (var i = 0; i < toastsModel.count; i++) {
                            if (toastsModel.get(i).notifId === model.notifId) {
                                toastsModel.remove(i)
                                break
                            }
                        }
                    }
                }

                ColumnLayout {
                    id: toastCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            width: 30; height: 30; radius: 7
                            color: Theme.redBg
                            border.color: Theme.accentGlow

                            Image {
                                id: nImg
                                anchors.centerIn: parent
                                width: 18; height: 18
                                source: model.appIcon ? Quickshell.iconPath(model.appIcon, true) : ""
                                visible: source !== "" && status === Image.Ready
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !nImg.visible
                                text: "󰂚"
                                font.pixelSize: 14
                                font.family: Theme.monoFont
                                color: Theme.red
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: model.appName
                                font.pixelSize: 10
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: Theme.red
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: model.summary
                                font.pixelSize: 12
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: Theme.fg
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Text {
                            text: "󰅖"
                            font.pixelSize: 12
                            font.family: Theme.monoFont
                            color: Theme.fgMuted
                        }
                    }

                    Text {
                        visible: model.body !== ""
                        text: model.body
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        color: Theme.fgMuted
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.leftMargin: 40
                    }
                }

                // Timeout progress line at bottom
                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: 2
                    width: parent.width * toastCard.progress
                    color: Theme.red
                    opacity: 0.8
                }

                HoverHandler { id: toastHover }
                TapHandler {
                    onTapped: {
                        for (var i = 0; i < toastsModel.count; i++) {
                            if (toastsModel.get(i).notifId === model.notifId) {
                                toastsModel.remove(i)
                                break
                            }
                        }
                    }
                }
            }
        }
    }
}
