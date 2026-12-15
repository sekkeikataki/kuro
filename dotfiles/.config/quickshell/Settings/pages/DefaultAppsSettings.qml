import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Model: array of {label, icon, mime, current, input, applying}
    property var categories: [
        { label: "Web Browser",   icon: "󰖟", mime: "text/html",                  current: "...", input: "", applying: false },
        { label: "File Manager",  icon: "󰉋", mime: "inode/directory",             current: "...", input: "", applying: false },
        { label: "Text Editor",   icon: "󰧮", mime: "text/plain",                 current: "...", input: "", applying: false },
        { label: "Word Processor",icon: "󰏆", mime: "application/vnd.openxmlformats-officedocument.wordprocessingml.document", current: "...", input: "", applying: false },
        { label: "Spreadsheet",   icon: "󰓫", mime: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", current: "...", input: "", applying: false },
        { label: "PDF Viewer",    icon: "󰈦", mime: "application/pdf",             current: "...", input: "", applying: false },
        { label: "Image Viewer",  icon: "󰋩", mime: "image/png",                  current: "...", input: "", applying: false },
        { label: "Video Player",  icon: "󰕧", mime: "video/mp4",                  current: "...", input: "", applying: false },
        { label: "Email Client",  icon: "󰇮", mime: "x-scheme-handler/mailto",    current: "...", input: "", applying: false }
    ]

    // Format a .desktop filename into a readable name
    function prettifyDesktop(raw) {
        var s = raw.trim();
        if (s === "" || s === "unknown" || s.indexOf("No default") !== -1) return "Not set";
        s = s.replace(/\.desktop$/i, "");
        // Split by hyphens/underscores and capitalize each word
        var parts = s.split(/[-_]/);
        var result = [];
        for (var i = 0; i < parts.length; i++) {
            var w = parts[i];
            if (w.length > 0) result.push(w.charAt(0).toUpperCase() + w.substring(1));
        }
        return result.join(" ");
    }

    // Query all defaults at once on startup
    Process {
        id: queryAllProcess
        command: [
            "sh", "-c",
            "echo '{'; " +
            "echo '\"text/html\":\"'$(xdg-mime query default text/html)'\",'; " +
            "echo '\"inode/directory\":\"'$(xdg-mime query default inode/directory)'\",'; " +
            "echo '\"text/plain\":\"'$(xdg-mime query default text/plain)'\",'; " +
            "echo '\"application/vnd.openxmlformats-officedocument.wordprocessingml.document\":\"'$(xdg-mime query default application/vnd.openxmlformats-officedocument.wordprocessingml.document)'\",'; " +
            "echo '\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet\":\"'$(xdg-mime query default application/vnd.openxmlformats-officedocument.spreadsheetml.sheet)'\",'; " +
            "echo '\"application/pdf\":\"'$(xdg-mime query default application/pdf)'\",'; " +
            "echo '\"image/png\":\"'$(xdg-mime query default image/png)'\",'; " +
            "echo '\"video/mp4\":\"'$(xdg-mime query default video/mp4)'\",'; " +
            "echo '\"x-scheme-handler/mailto\":\"'$(xdg-mime query default x-scheme-handler/mailto)'\"'; " +
            "echo '}'"
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text);
                    var updated = [];
                    for (var i = 0; i < root.categories.length; i++) {
                        var cat = root.categories[i];
                        var raw = parsed[cat.mime] || "";
                        updated.push({
                            label: cat.label,
                            icon: cat.icon,
                            mime: cat.mime,
                            current: raw.trim() !== "" ? raw.trim() : "Not set",
                            input: "",
                            applying: false
                        });
                    }
                    root.categories = updated;
                } catch(e) {
                    console.log("DefaultApps: failed to parse defaults JSON: " + e);
                }
            }
        }
    }

    // Apply process — reused for each apply action
    Process {
        id: applyProcess
        property int applyIndex: -1
        stdout: StdioCollector {
            onStreamFinished: {
                // Refresh after apply
                queryAllProcess.running = false;
                queryAllProcess.running = true;
                if (applyProcess.applyIndex >= 0 && applyProcess.applyIndex < root.categories.length) {
                    var updated = root.categories.slice();
                    updated[applyProcess.applyIndex].applying = false;
                    updated[applyProcess.applyIndex].input = "";
                    root.categories = updated;
                }
                applyProcess.applyIndex = -1;
            }
        }
    }

    function applyDefault(index) {
        var cat = root.categories[index];
        var desktopName = cat.input.trim();
        if (desktopName === "") return;
        // Ensure .desktop suffix
        if (!desktopName.endsWith(".desktop")) desktopName += ".desktop";

        var updated = root.categories.slice();
        updated[index].applying = true;
        root.categories = updated;

        applyProcess.applyIndex = index;
        applyProcess.running = false;

        // For web browser, also set via xdg-settings
        if (cat.mime === "text/html") {
            applyProcess.command = [
                "sh", "-c",
                "xdg-mime default " + desktopName + " " + cat.mime + " && xdg-settings set default-web-browser " + desktopName
            ];
        } else {
            applyProcess.command = [
                "sh", "-c",
                "xdg-mime default " + desktopName + " " + cat.mime
            ];
        }
        applyProcess.running = true;
    }

    Flickable {
        id: pageFlickable
        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 40
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol
            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 20

            // Page Title
            Text {
                text: "Default Applications"
                font.pixelSize: 14; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily
            }

            // Section header
            Text {
                text: "MIME Type Associations"
                font.pixelSize: 12; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily
            }

            // Category cards via Repeater
            Repeater {
                model: root.categories.length

                delegate: Rectangle {
                    id: catCard
                    Layout.fillWidth: true
                    height: 110
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: catHover.hovered ? Theme.red : Theme.border
                    border.width: 1

                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    HoverHandler { id: catHover }

                    property var catData: root.categories[index]

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 10

                        // Top row: icon, label, current default
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            // Category icon
                            Rectangle {
                                width: 36; height: 36; radius: 10
                                color: Theme.redBg

                                Text {
                                    anchors.centerIn: parent
                                    text: catData.icon
                                    font.pixelSize: 18
                                    color: Theme.red
                                }
                            }

                            // Label and current
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: catData.label
                                    font.pixelSize: 13; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.prettifyDesktop(catData.current)
                                    font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // MIME badge
                            Rectangle {
                                height: 22; radius: 4
                                implicitWidth: mimeLabel.implicitWidth + 14
                                color: Theme.bgSecondary
                                border.color: Theme.border; border.width: 1

                                Text {
                                    id: mimeLabel
                                    anchors.centerIn: parent
                                    text: catData.mime
                                    font.pixelSize: 9; color: Theme.fgDark; font.family: Theme.fontFamily
                                }
                            }
                        }

                        // Bottom row: text input + apply button
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            // Input field
                            Rectangle {
                                Layout.fillWidth: true
                                height: 32; radius: 6
                                color: Theme.bgSecondary
                                border.color: catInput.activeFocus ? Theme.red : Theme.border
                                border.width: 1

                                Behavior on border.color { ColorAnimation { duration: 120 } }

                                TextInput {
                                    id: catInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 10; anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.fg
                                    font.pixelSize: 12; font.family: Theme.fontFamily
                                    selectByMouse: true
                                    text: catData.input

                                    onTextChanged: {
                                        if (index >= 0 && index < root.categories.length) {
                                            var updated = root.categories.slice();
                                            updated[index].input = text;
                                            root.categories = updated;
                                        }
                                    }

                                    Keys.onReturnPressed: root.applyDefault(index)

                                    // Ghost placeholder
                                    Text {
                                        text: catData.current !== "Not set" ? catData.current : "application.desktop"
                                        color: Theme.fgDark
                                        font.pixelSize: 12; font.family: Theme.fontFamily
                                        visible: catInput.text === ""
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }

                            // Apply button
                            Rectangle {
                                width: catData.applying ? 90 : 70
                                height: 32; radius: 6
                                color: catData.applying ? Theme.bgSecondary
                                     : applyHover.hovered ? Theme.red : Theme.redBg
                                border.color: catData.applying ? Theme.border : Theme.red
                                border.width: 1

                                Behavior on color { ColorAnimation { duration: 120 } }
                                Behavior on width { NumberAnimation { duration: 100 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: catData.applying ? "Applying..." : "Apply"
                                    font.pixelSize: 11; font.bold: true; font.family: Theme.fontFamily
                                    color: catData.applying ? Theme.fgDark
                                         : applyHover.hovered ? Theme.bg : Theme.red
                                }

                                HoverHandler { id: applyHover; enabled: !catData.applying }

                                TapHandler {
                                    enabled: !catData.applying
                                    onTapped: root.applyDefault(index)
                                }
                            }
                        }
                    }
                }
            }

            // Refresh button
            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: 160; height: 36; radius: 8
                color: refreshHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                border.color: Theme.border; border.width: 1

                Behavior on color { ColorAnimation { duration: 120 } }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "󰑐"
                        font.pixelSize: 14; color: Theme.fg
                    }
                    Text {
                        text: "Refresh Defaults"
                        font.pixelSize: 11; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily
                    }
                }

                HoverHandler { id: refreshHover }
                TapHandler {
                    onTapped: {
                        queryAllProcess.running = false;
                        queryAllProcess.running = true;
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
