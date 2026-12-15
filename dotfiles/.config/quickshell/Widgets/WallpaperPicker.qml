import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: wpWindow

    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"

    visible: ShellState.wallpaperPickerVisible
    focusable: visible
    color: Qt.rgba(0, 0, 0, 0.56)

    property string activeWallpaper: ""
    property bool syncWallust: true
    property int selectedIndex: 0

    ListModel { id: wpModel }

    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: wpWindow.visible; onActivated: ShellState.wallpaperPickerVisible = false }
    Shortcut { sequence: "Meta+Q"; context: Qt.ApplicationShortcut; enabled: wpWindow.visible; onActivated: ShellState.wallpaperPickerVisible = false }
    Shortcut {
        sequence: "Left"; context: Qt.ApplicationShortcut; enabled: wpWindow.visible
        onActivated: if (wpModel.count > 0) { selectedIndex = (selectedIndex - 1 + wpModel.count) % wpModel.count; wpList.positionViewAtIndex(selectedIndex, ListView.Contain) }
    }
    Shortcut {
        sequence: "Right"; context: Qt.ApplicationShortcut; enabled: wpWindow.visible
        onActivated: if (wpModel.count > 0) { selectedIndex = (selectedIndex + 1) % wpModel.count; wpList.positionViewAtIndex(selectedIndex, ListView.Contain) }
    }
    Shortcut {
        sequence: "Return"; context: Qt.ApplicationShortcut; enabled: wpWindow.visible
        onActivated: if (wpModel.count > 0 && selectedIndex >= 0 && selectedIndex < wpModel.count) applySelected(wpModel.get(selectedIndex).fullPath)
    }

    onVisibleChanged: {
        if (visible) {
            scanProc.running = false
            scanProc.running = true
            popAnim.restart()
        }
    }

    Process {
        id: scanProc
        command: ["bash", "-c",
            "CUR=$(awww query 2>/dev/null | grep -oP 'image: \\K.*' | head -n1); " +
            "echo \"CUR:$CUR\"; " +
            "find \"$HOME/Pictures/Wallpapers\" -maxdepth 2 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' -o -iname '*.avif' \\) 2>/dev/null | sort"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                wpModel.clear()
                var lines = text.trim().split("\n")
                var cur = ""
                for (var i = 0; i < lines.length; i++) {
                    var ln = lines[i].trim()
                    if (!ln) continue
                    if (ln.startsWith("CUR:")) { cur = ln.substring(4).trim(); wpWindow.activeWallpaper = cur; continue }
                    wpModel.append({ "fullPath": ln, "name": ln.split("/").pop(), "isActive": ln === cur })
                    if (ln === cur) wpWindow.selectedIndex = wpModel.count - 1
                }
            }
        }
    }

    Process { id: applyProc }

    function applySelected(path) {
        var safe = path.replace(/'/g, "'\\''")
        var cmd = "~/.config/hypr/scripts/wallpaper.sh apply '" + safe + "' crop"
        if (syncWallust) cmd += " && python3 ~/.config/quickshell/scripts/apply_theme.py --from-wallust '" + safe + "'"
        applyProc.running = false
        applyProc.command = ["bash", "-c", cmd]
        applyProc.running = true
        ShellState.wallpaperPickerVisible = false
    }

    MouseArea { anchors.fill: parent; onClicked: ShellState.wallpaperPickerVisible = false }

    Rectangle {
        id: wpCard
        anchors.centerIn: parent
        width: Math.min(960, parent.width - 64)
        height: 310
        radius: Theme.radius + 6
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

        ParallelAnimation {
            id: popAnim
            NumberAnimation { target: wpCard; property: "scale"; from: 0.95; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { target: wpCard; property: "opacity"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
        }

        MouseArea { anchors.fill: parent }

        Rectangle {
            visible: Theme.accentLine
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: Theme.radius; anchors.rightMargin: Theme.radius
            height: 2; color: Theme.red; opacity: 0.85
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    text: "WALLPAPER CAROUSEL"
                    font.pixelSize: 11; font.bold: true; font.letterSpacing: 1.4; font.family: Theme.fontFamily; color: Theme.red
                }
                Text {
                    text: wpModel.count + " images"
                    font.pixelSize: 10; font.family: Theme.monoFont; color: Theme.fgMuted
                }
                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitHeight: 28
                    implicitWidth: syncTxt.implicitWidth + 18
                    radius: Theme.radiusSmall
                    color: wpWindow.syncWallust ? Theme.redBg : Theme.alpha(Theme.fg, 0.04)
                    border.color: wpWindow.syncWallust ? Theme.red : Theme.glassBorder
                    Text {
                        id: syncTxt
                        anchors.centerIn: parent
                        text: wpWindow.syncWallust ? "󰏘  Wallust Sync: ON" : "󰏘  Wallust Sync: OFF"
                        font.pixelSize: 10; font.bold: wpWindow.syncWallust; font.family: Theme.fontFamily
                        color: wpWindow.syncWallust ? Theme.red : Theme.fgMuted
                    }
                    TapHandler { onTapped: wpWindow.syncWallust = !wpWindow.syncWallust }
                }
            }

            ListView {
                id: wpList
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: ListView.Horizontal
                spacing: 14
                clip: true
                model: wpModel
                boundsBehavior: Flickable.StopAtBounds

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (ev) => {
                        var maxX = Math.max(0, wpList.contentWidth - wpList.width)
                        wpList.contentX = Math.max(0, Math.min(maxX, wpList.contentX - (ev.angleDelta.y / 120) * 240))
                        ev.accepted = true
                    }
                }

                delegate: Rectangle {
                    readonly property bool isSel: index === wpWindow.selectedIndex
                    width: 280
                    height: wpList.height
                    radius: Theme.radius
                    color: Theme.surfaceTertiary
                    border.color: isSel ? Theme.red : (model.isActive ? Theme.green : Theme.glassBorder)
                    border.width: isSel ? 2 : 1
                    clip: true

                    Image {
                        anchors.fill: parent
                        anchors.margins: 2
                        source: "file://" + model.fullPath
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 560
                    }

                    Rectangle {
                        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                        height: 34
                        color: Qt.rgba(0, 0, 0, 0.72)
                        Text {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            text: model.name
                            font.pixelSize: 11; font.bold: isSel; font.family: Theme.fontFamily
                            color: isSel ? Theme.red : "#ffffff"
                            elide: Text.ElideMiddle
                        }
                    }

                    Rectangle {
                        visible: model.isActive
                        anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 8
                        implicitWidth: aLbl.implicitWidth + 12; height: 18; radius: 4
                        color: Theme.green
                        Text { id: aLbl; anchors.centerIn: parent; text: "ACTIVE"; font.pixelSize: 8; font.bold: true; font.family: Theme.monoFont; color: Theme.bg }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: wpWindow.selectedIndex = index
                        onClicked: wpWindow.applySelected(model.fullPath)
                    }
                }
            }

            Text {
                text: "← → Browse   ·   ↵ Apply to all displays   ·   Esc Close"
                font.pixelSize: 10; font.family: Theme.monoFont; color: Theme.fgMuted
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }
}
