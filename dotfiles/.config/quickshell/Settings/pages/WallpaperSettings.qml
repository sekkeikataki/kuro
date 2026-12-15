import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string currentWallpaper: ""
    property string wallpaperDir: ""
    property bool useAwww: false
    property string selectedMode: "crop"
    property bool syncThemeOnApply: false
    property string statusMessage: ""
    property bool statusIsError: false

    ListModel { id: wallpaperModel }

    Process {
        id: backendDetector
        command: ["bash", "-c", "command -v awww"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.useAwww = text.trim().length > 0
                activeWpGetter.running = true
            }
        }
    }

    Process {
        id: activeWpGetter
        command: ["bash", "-c", "awww query 2>/dev/null | grep -oP 'image: \\K.*' | head -n 1 || cat ~/.cache/hypr/last_wallpaper 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.currentWallpaper = text.trim()
                dirScanner.running = true
            }
        }
    }

    Process {
        id: dirScanner
        command: ["bash", "-c", "if [ -d ~/Pictures/Wallpapers ]; then echo ~/Pictures/Wallpapers; elif [ -d ~/wallpapers ]; then echo ~/wallpapers; else echo ''; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wallpaperDir = text.trim()
                if (root.wallpaperDir.length > 0) fileScanner.running = true
            }
        }
    }

    Process {
        id: fileScanner
        command: ["bash", "-c", "cd '" + root.wallpaperDir + "' 2>/dev/null && shopt -s nullglob && for f in *.jpg *.jpeg *.png *.webp *.bmp *.gif *.avif; do stat --printf='%n\\t%s\\n' \"$f\"; done 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                wallpaperModel.clear()
                let lines = text.trim().split("\n")
                for (let i = 0; i < lines.length; i++) {
                    let parts = lines[i].split("\t")
                    if (parts.length >= 2 && parts[0].trim().length > 0) {
                        let fname = parts[0].trim()
                        let bytes = parseInt(parts[1].trim())
                        let sizeStr = bytes >= 1048576 ? (bytes / 1048576).toFixed(1) + " MB"
                                    : bytes >= 1024 ? (bytes / 1024).toFixed(0) + " KB"
                                    : bytes + " B"
                        let fullPath = root.wallpaperDir + "/" + fname
                        wallpaperModel.append({
                            fileName: fname,
                            fileSize: sizeStr,
                            fullPath: fullPath,
                            isActive: fullPath === root.currentWallpaper
                        })
                    }
                }
            }
        }
    }

    Process {
        id: applyProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim()
                if (out.toLowerCase().indexOf("error") >= 0) {
                    root.statusMessage = "Failed: " + out
                    root.statusIsError = true
                } else {
                    root.statusMessage = root.syncThemeOnApply
                        ? "Wallpaper applied & desktop palette synced"
                        : "Wallpaper applied to all displays"
                    root.statusIsError = false
                }
            }
        }
    }

    function applyWallpaper(path) {
        root.statusMessage = "Applying wallpaper..."
        root.statusIsError = false

        let safePath = path.replace(/'/g, "'\\''")
        let cmd = "~/.config/hypr/scripts/wallpaper.sh apply '" + safePath + "' '" + root.selectedMode + "'"
        if (root.syncThemeOnApply) {
            cmd += " && python3 ~/.config/quickshell/scripts/apply_theme.py --from-wallust '" + safePath + "'"
        }
        applyProcess.running = false
        applyProcess.command = ["bash", "-c", cmd]
        applyProcess.running = true

        root.currentWallpaper = path
        for (let i = 0; i < wallpaperModel.count; i++) {
            wallpaperModel.setProperty(i, "isActive", wallpaperModel.get(i).fullPath === path)
        }
    }

    Flickable {
        id: pageFlickable
        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 60
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol
            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: 20
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: Theme.radiusSmall
                    color: Theme.bgTertiary
                    border.color: root.useAwww ? Theme.green : Theme.red
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.useAwww ? "󰸉  Backend: awww-daemon (multi-monitor)" : "󰀦  awww not found"
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        color: root.useAwww ? Theme.green : Theme.red
                    }
                }

                Rectangle {
                    height: 36
                    implicitWidth: syncLabel.implicitWidth + 24
                    radius: Theme.radiusSmall
                    color: root.syncThemeOnApply ? Theme.redBg : Theme.bgTertiary
                    border.color: root.syncThemeOnApply ? Theme.red : Theme.border
                    border.width: 1

                    Text {
                        id: syncLabel
                        anchors.centerIn: parent
                        text: root.syncThemeOnApply ? "󰏘  Auto-Sync Wallust: ON" : "󰏘  Auto-Sync Wallust: OFF"
                        font.pixelSize: 11
                        font.bold: root.syncThemeOnApply
                        font.family: Theme.fontFamily
                        color: root.syncThemeOnApply ? Theme.red : Theme.fgMuted
                    }

                    TapHandler { onTapped: root.syncThemeOnApply = !root.syncThemeOnApply }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: Theme.radiusSmall
                color: root.statusIsError ? Theme.redBg : "#0f2318"
                border.color: root.statusIsError ? Theme.red : Theme.green
                border.width: 1
                visible: root.statusMessage.length > 0

                Text {
                    anchors.centerIn: parent
                    text: root.statusMessage
                    font.pixelSize: 11
                    font.family: Theme.fontFamily
                    color: root.statusIsError ? Theme.red : Theme.green
                }
            }

            // Current wallpaper preview banner
            Rectangle {
                Layout.fillWidth: true
                height: 84
                radius: Theme.radius
                color: Theme.bgTertiary
                border.color: Theme.red
                border.width: 1
                clip: true

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 14

                    Rectangle {
                        width: 106
                        height: 60
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: root.currentWallpaper ? "file://" + root.currentWallpaper : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 240
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: root.currentWallpaper ? root.currentWallpaper.split("/").pop() : "No wallpaper detected"
                            font.pixelSize: 13
                            font.bold: true
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                        Text {
                            text: root.currentWallpaper || "Select a wallpaper below"
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // Resize mode selector
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: ["crop", "fit", "stretch", "no"]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: Theme.radiusSmall
                        color: root.selectedMode === modelData ? Theme.redBg : Theme.bgTertiary
                        border.color: root.selectedMode === modelData ? Theme.red : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.toUpperCase()
                            font.pixelSize: 11
                            font.bold: root.selectedMode === modelData
                            font.family: Theme.fontFamily
                            color: root.selectedMode === modelData ? Theme.red : Theme.fgMuted
                        }
                        TapHandler { onTapped: root.selectedMode = modelData }
                    }
                }
            }

            // Custom path input
            Rectangle {
                Layout.fillWidth: true
                height: 44
                radius: Theme.radius
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: Theme.border

                        TextInput {
                            id: customInput
                            anchors.fill: parent
                            anchors.margins: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            font.pixelSize: 12
                            font.family: Theme.fontFamily
                            clip: true
                            selectByMouse: true

                            Text {
                                anchors.fill: parent
                                text: "/path/to/wallpaper.jpg"
                                font.pixelSize: 12
                                font.family: Theme.fontFamily
                                color: Theme.fgDark
                                visible: !customInput.text && !customInput.activeFocus
                                verticalAlignment: Text.AlignVCenter
                            }

                            onAccepted: {
                                if (text.trim().length > 0) root.applyWallpaper(text.trim())
                            }
                        }
                    }

                    Rectangle {
                        width: 72
                        Layout.fillHeight: true
                        radius: 6
                        color: customInput.text.trim().length > 0 ? Theme.redBg : Theme.bgSecondary
                        border.color: customInput.text.trim().length > 0 ? Theme.red : Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Apply"
                            font.pixelSize: 12
                            font.bold: true
                            font.family: Theme.fontFamily
                            color: customInput.text.trim().length > 0 ? Theme.red : Theme.fgDark
                        }

                        TapHandler {
                            onTapped: {
                                if (customInput.text.trim().length > 0) {
                                    root.applyWallpaper(customInput.text.trim())
                                    customInput.text = ""
                                }
                            }
                        }
                    }
                }
            }

            // Thumbnail Gallery Grid
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 12
                rowSpacing: 12
                visible: wallpaperModel.count > 0

                Repeater {
                    model: wallpaperModel
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: (pageCol.width - 24) / 3
                        height: 150
                        radius: Theme.radius
                        color: Theme.bgTertiary
                        border.color: model.isActive ? Theme.red : (wpHover.containsMouse ? Theme.fgMuted : Theme.border)
                        border.width: model.isActive ? 2 : 1
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 2
                            source: "file://" + model.fullPath
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 400
                        }

                        // Dark gradient scrim at bottom
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 44
                            color: Qt.rgba(0, 0, 0, 0.72)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 1

                                Text {
                                    text: model.fileName
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.family: Theme.fontFamily
                                    color: model.isActive ? Theme.red : "#ffffff"
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: model.fileSize
                                    font.pixelSize: 9
                                    font.family: Theme.fontFamily
                                    color: "#bbbbbb"
                                }
                            }
                        }

                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: 8
                            implicitWidth: activeLbl.implicitWidth + 12
                            height: 18
                            radius: 4
                            color: Theme.red
                            visible: model.isActive

                            Text {
                                id: activeLbl
                                anchors.centerIn: parent
                                text: "ACTIVE"
                                font.pixelSize: 9
                                font.bold: true
                                font.family: Theme.fontFamily
                                color: Theme.bg
                            }
                        }

                        MouseArea {
                            id: wpHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyWallpaper(model.fullPath)
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: Theme.radiusSmall
                color: refreshHover.containsMouse ? Theme.bgTertiary : Theme.bgSecondary
                border.color: Theme.border

                Text {
                    anchors.centerIn: parent
                    text: "󰑐  Refresh Gallery"
                    font.pixelSize: 12
                    font.family: Theme.fontFamily
                    color: Theme.fgMuted
                }
                MouseArea {
                    id: refreshHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wallpaperModel.clear()
                        activeWpGetter.running = false
                        activeWpGetter.running = true
                    }
                }
            }

            Item { height: 20 }
        }
    }

    Scrollbar {
        target: pageFlickable
        topMargin: 20
    }
}
