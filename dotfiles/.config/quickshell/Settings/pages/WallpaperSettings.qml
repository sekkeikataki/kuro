import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // --- State ---
    property string currentWallpaper: ""
    property string wallpaperDir: ""
    property bool useSwww: false
    property string selectedMode: "fill"
    property string customPath: ""
    property string statusMessage: ""
    property bool statusIsError: false
    property string selectedWallpaper: ""

    ListModel { id: wallpaperModel }

    // --- Detect swww ---
    Process {
        id: swwwDetector
        command: ["bash", "-c", "command -v swww"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.useSwww = text.trim().length > 0
                activeWpGetter.running = true
            }
        }
    }

    // --- Detect current wallpaper ---
    Process {
        id: activeWpGetter
        command: ["bash", "-c", "hyprctl hyprpaper listactive -j 2>/dev/null || cat ~/.config/hypr/hyprpaper.conf 2>/dev/null | grep 'wallpaper' | head -1 | sed 's/.*= *//;s/^,//'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = text.trim()
                try {
                    let parsed = JSON.parse(raw)
                    let keys = Object.keys(parsed)
                    if (keys.length > 0) raw = parsed[keys[0]]
                } catch (e) {}
                root.currentWallpaper = raw.replace(/^,/, "")
                dirScanner.running = true
            }
        }
    }

    // --- Scan wallpaper directory ---
    Process {
        id: dirScanner
        command: ["bash", "-c", "if [ -d ~/Pictures/Wallpapers ]; then echo ~/Pictures/Wallpapers; elif [ -d ~/wallpapers ]; then echo ~/wallpapers; else echo ''; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wallpaperDir = text.trim()
                if (root.wallpaperDir.length > 0) {
                    fileScanner.running = true
                }
            }
        }
    }

    Process {
        id: fileScanner
        command: ["bash", "-c", "cd '" + root.wallpaperDir + "' 2>/dev/null && for f in *.{jpg,jpeg,png,webp,bmp,gif,svg,avif}; do [ -f \"$f\" ] && stat --printf='%n\\t%s\\n' \"$f\"; done 2>/dev/null || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                wallpaperModel.clear()
                let lines = text.trim().split("\n")
                for (let i = 0; i < lines.length; i++) {
                    let parts = lines[i].split("\t")
                    if (parts.length >= 2 && parts[0].trim().length > 0) {
                        let fname = parts[0].trim()
                        let bytes = parseInt(parts[1].trim())
                        let sizeStr
                        if (bytes >= 1048576) sizeStr = (bytes / 1048576).toFixed(1) + " MB"
                        else if (bytes >= 1024) sizeStr = (bytes / 1024).toFixed(0) + " KB"
                        else sizeStr = bytes + " B"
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

    // --- Apply wallpaper ---
    Process {
        id: applyProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim()
                if (out.indexOf("error") >= 0 || out.indexOf("Error") >= 0) {
                    root.statusMessage = "Failed to apply wallpaper"
                    root.statusIsError = true
                } else {
                    root.statusMessage = "Wallpaper applied successfully"
                    root.statusIsError = false
                    // Refresh active wallpaper
                    activeWpGetter.running = false
                    activeWpGetter.running = true
                }
            }
        }
    }

    // --- Write hyprpaper config ---
    Process {
        id: configWriter
        stdout: StdioCollector { onStreamFinished: {} }
    }

    function applyWallpaper(path) {
        root.selectedWallpaper = path
        root.statusMessage = "Applying..."
        root.statusIsError = false

        if (root.useSwww) {
            applyProcess.running = false
            applyProcess.command = ["bash", "-c",
                "swww img '" + path + "' --resize-algorithm " + root.selectedMode +
                " --transition-type fade --transition-duration 1"
            ]
            applyProcess.running = true
        } else {
            applyProcess.running = false
            applyProcess.command = ["bash", "-c",
                "hyprctl hyprpaper preload '" + path + "' && hyprctl hyprpaper wallpaper ','" + path + "'"
            ]
            applyProcess.running = true

            // Update hyprpaper.conf
            configWriter.running = false
            configWriter.command = ["bash", "-c",
                "mkdir -p ~/.config/hypr && printf 'preload = " + path + "\\nwallpaper = ," + path + "\\n' > ~/.config/hypr/hyprpaper.conf"
            ]
            configWriter.running = true
        }

        // Update active indicator in model
        root.currentWallpaper = path
        for (let i = 0; i < wallpaperModel.count; i++) {
            wallpaperModel.setProperty(i, "isActive", wallpaperModel.get(i).fullPath === path)
        }
    }

    // --- UI ---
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
            anchors.topMargin: 40
            anchors.top: parent.top
            spacing: 20

            // --- Title ---
            Text {
                text: "Wallpaper"
                font.pixelSize: 14
                font.bold: true
                color: Theme.fg
                font.family: "Outfit"
            }

            // --- Backend badge ---
            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: 8
                color: root.useSwww ? "#1a2332" : Theme.bgSecondary
                border.color: root.useSwww ? "#2563eb" : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: root.useSwww ? "󰏘  Using swww backend" : "󰏘  Using hyprpaper backend"
                    font.pixelSize: 11
                    color: root.useSwww ? "#60a5fa" : Theme.fgMuted
                    font.family: "Outfit"
                }
            }

            // --- Status message ---
            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: 8
                color: root.statusIsError ? Theme.redBg : "#0f2318"
                border.color: root.statusIsError ? Theme.red : Theme.green
                border.width: 1
                visible: root.statusMessage.length > 0

                Text {
                    anchors.centerIn: parent
                    text: root.statusMessage
                    font.pixelSize: 11
                    color: root.statusIsError ? Theme.red : Theme.green
                    font.family: "Outfit"
                }
            }

            // --- Current Wallpaper Card ---
            Text {
                text: "CURRENT WALLPAPER"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: "Outfit"
            }

            Rectangle {
                Layout.fillWidth: true
                height: 64
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.red
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    Rectangle {
                        width: 36
                        height: 36
                        radius: 8
                        color: Theme.redBg

                        Text {
                            anchors.centerIn: parent
                            text: "󰸉"
                            font.pixelSize: 20
                            color: Theme.red
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: root.currentWallpaper.length > 0
                                ? root.currentWallpaper.split("/").pop()
                                : "No wallpaper detected"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: "Outfit"
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }

                        Text {
                            text: root.currentWallpaper.length > 0
                                ? root.currentWallpaper
                                : "Could not detect active wallpaper"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: "Outfit"
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            // --- Mode selector ---
            Text {
                text: "WALLPAPER MODE"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: "Outfit"
            }

            Rectangle {
                Layout.fillWidth: true
                height: 48
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 6
                    spacing: 6

                    Repeater {
                        model: ["fill", "stretch", "contain"]

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 8
                            color: root.selectedMode === modelData ? Theme.redBg : "transparent"
                            border.color: root.selectedMode === modelData ? Theme.red : "transparent"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                font.pixelSize: 12
                                font.bold: root.selectedMode === modelData
                                color: root.selectedMode === modelData ? Theme.red : Theme.fgMuted
                                font.family: "Outfit"
                            }

                            TapHandler {
                                onTapped: root.selectedMode = modelData
                            }

                            Behavior on color { ColorAnimation { duration: 150 } }
                        }
                    }
                }
            }

            // --- Custom Path Input ---
            Text {
                text: "CUSTOM WALLPAPER PATH"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: "Outfit"
            }

            Rectangle {
                Layout.fillWidth: true
                height: 48
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 8

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        TextInput {
                            id: customInput
                            anchors.fill: parent
                            anchors.margins: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.fg
                            font.pixelSize: 12
                            font.family: "Outfit"
                            clip: true
                            selectByMouse: true

                            Text {
                                anchors.fill: parent
                                anchors.verticalCenter: parent.verticalCenter
                                text: "/path/to/wallpaper.png"
                                font.pixelSize: 12
                                font.family: "Outfit"
                                color: Theme.fgDark
                                visible: !customInput.text && !customInput.activeFocus
                                verticalAlignment: Text.AlignVCenter
                            }

                            onAccepted: {
                                if (text.trim().length > 0) {
                                    root.applyWallpaper(text.trim())
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 70
                        Layout.fillHeight: true
                        radius: 6
                        color: customInput.text.trim().length > 0 ? Theme.redBg : Theme.bgSecondary
                        border.color: customInput.text.trim().length > 0 ? Theme.red : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Apply"
                            font.pixelSize: 12
                            font.bold: true
                            color: customInput.text.trim().length > 0 ? Theme.red : Theme.fgDark
                            font.family: "Outfit"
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

            // --- Wallpaper Gallery ---
            Text {
                text: "WALLPAPER GALLERY"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: "Outfit"
            }

            // Directory label
            Rectangle {
                Layout.fillWidth: true
                height: 28
                radius: 6
                color: "transparent"
                visible: root.wallpaperDir.length > 0

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "📁 " + root.wallpaperDir
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: "Outfit"
                }
            }

            // --- Empty state ---
            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.wallpaperDir.length === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "󰋩"
                        font.pixelSize: 32
                        color: Theme.fgDark
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: "No wallpaper directory found"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: "Outfit"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: "Create ~/Pictures/Wallpapers or ~/wallpapers to browse images"
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: "Outfit"
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            // --- Grid of wallpapers ---
            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 10
                rowSpacing: 10
                visible: wallpaperModel.count > 0

                Repeater {
                    model: wallpaperModel

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredWidth: (pageCol.width - 20) / 3
                        height: 100
                        radius: 10
                        color: model.isActive ? Theme.redBg : Theme.bgTertiary
                        border.color: model.isActive ? Theme.red : wpHover.containsMouse ? Theme.fgDark : Theme.border
                        border.width: model.isActive ? 2 : 1

                        Behavior on border.color { ColorAnimation { duration: 150 } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            // Active indicator dot + filename
                            RowLayout {
                                spacing: 6
                                Layout.fillWidth: true

                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: Theme.green
                                    visible: model.isActive

                                    SequentialAnimation on opacity {
                                        running: model.isActive
                                        loops: Animation.Infinite
                                        NumberAnimation { to: 0.3; duration: 1000 }
                                        NumberAnimation { to: 1.0; duration: 1000 }
                                    }
                                }

                                Text {
                                    text: model.fileName
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: model.isActive ? Theme.red : Theme.fg
                                    font.family: "Outfit"
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                            }

                            // Extension badge
                            Rectangle {
                                width: extText.implicitWidth + 12
                                height: 18
                                radius: 4
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                Text {
                                    id: extText
                                    anchors.centerIn: parent
                                    text: {
                                        let parts = model.fileName.split(".")
                                        return parts.length > 1 ? parts[parts.length - 1].toUpperCase() : "IMG"
                                    }
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: "Outfit"
                                }
                            }

                            Item { Layout.fillHeight: true }

                            // File size
                            Text {
                                text: model.fileSize
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: "Outfit"
                            }
                        }

                        // Active label overlay
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 6
                            anchors.rightMargin: 6
                            width: activeLabel.implicitWidth + 10
                            height: 16
                            radius: 4
                            color: Theme.red
                            visible: model.isActive

                            Text {
                                id: activeLabel
                                anchors.centerIn: parent
                                text: "ACTIVE"
                                font.pixelSize: 8
                                font.bold: true
                                color: "#ffffff"
                                font.family: "Outfit"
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

            // No images found state (dir exists but empty)
            Rectangle {
                Layout.fillWidth: true
                height: 80
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.wallpaperDir.length > 0 && wallpaperModel.count === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: "No images found"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: "Outfit"
                        Layout.alignment: Qt.AlignHCenter
                    }

                    Text {
                        text: "Add .jpg, .png, .webp or other images to " + root.wallpaperDir
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: "Outfit"
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            // --- Refresh button ---
            Rectangle {
                Layout.fillWidth: true
                height: 40
                radius: 10
                color: refreshHover.containsMouse ? Theme.bgTertiary : Theme.bgSecondary
                border.color: Theme.border
                border.width: 1

                Behavior on color { ColorAnimation { duration: 150 } }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "󰑐"
                        font.pixelSize: 16
                        color: Theme.fgMuted
                    }

                    Text {
                        text: "Refresh Gallery"
                        font.pixelSize: 12
                        color: Theme.fgMuted
                        font.family: "Outfit"
                    }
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

    // Smooth Scrollbar with coordinate-mapping drag physics


    Scrollbar {


        target: pageFlickable


        topMargin: 80


    }
}
