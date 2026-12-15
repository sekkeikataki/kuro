import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property string loadingPackage: ""
    property int loadingIndex: -1
    property string uninstallingPackage: ""
    property int uninstallingIndex: -1

    ListModel {
        id: appsModel
    }

    // Process to scan explicitly installed packages
    Process {
        id: packageScanner
        command: ["pacman", "-Qe"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                appsModel.clear()
                let lines = text.split("\n");
                lines.forEach(line => {
                    let parts = line.trim().split(/\s+/);
                    if (parts.length >= 2) {
                        let name = parts[0];
                        let version = parts[1];
                        appsModel.append({
                            name: name,
                            version: version,
                            expanded: false,
                            description: "Click to load details...",
                            installedSize: "",
                            url: "",
                            loading: false,
                            loaded: false
                        });
                    }
                });
            }
        }
    }

    // Process to fetch specific package details asynchronously
    Process {
        id: detailLoader
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.loadingIndex >= 0 && root.loadingIndex < appsModel.count) {
                    let desc = "No description available";
                    let size = "Unknown";
                    let urlStr = "Unknown";
                    let lines = text.split("\n");
                    lines.forEach(line => {
                        let lowerLine = line.toLowerCase();
                        if (lowerLine.startsWith("description")) {
                            desc = line.substring(line.indexOf(":") + 1).trim();
                        } else if (lowerLine.startsWith("installed size")) {
                            size = line.substring(line.indexOf(":") + 1).trim();
                        } else if (lowerLine.startsWith("url")) {
                            urlStr = line.substring(line.indexOf(":") + 1).trim();
                        }
                    });
                    appsModel.setProperty(root.loadingIndex, "description", desc);
                    appsModel.setProperty(root.loadingIndex, "installedSize", size);
                    appsModel.setProperty(root.loadingIndex, "url", urlStr);
                    appsModel.setProperty(root.loadingIndex, "loaded", true);
                    appsModel.setProperty(root.loadingIndex, "loading", false);
                }
                root.loadingPackage = "";
                root.loadingIndex = -1;
            }
        }
    }

    // Process to uninstall package secure via pkexec
    Process {
        id: uninstaller
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.uninstallingIndex >= 0 && root.uninstallingIndex < appsModel.count) {
                    appsModel.remove(root.uninstallingIndex);
                }
                root.uninstallingPackage = "";
                root.uninstallingIndex = -1;
                
                // Refresh list to make sure we are accurate
                packageScanner.running = false;
                packageScanner.running = true;
            }
        }
    }

    function fetchDetails(name, index) {
        if (root.loadingPackage !== "") return;
        root.loadingPackage = name;
        root.loadingIndex = index;
        appsModel.setProperty(index, "loading", true);
        detailLoader.running = false;
        detailLoader.command = ["pacman", "-Qi", name];
        detailLoader.running = true;
    }

    function uninstallPackage(name, index) {
        if (root.uninstallingPackage !== "") return;
        root.uninstallingPackage = name;
        root.uninstallingIndex = index;
        uninstaller.running = false;
        uninstaller.command = ["pkexec", "pacman", "-Rns", "--noconfirm", name];
        uninstaller.running = true;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 8
        spacing: 16

        // Search Bar Area
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                height: 40
                radius: 8
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: "󰍉"
                        font.pixelSize: 16
                        color: Theme.fgMuted
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.fg
                        font.pixelSize: 13
                        font.family: Theme.fontFamily
                        selectByMouse: true
                        
                        // Custom ghost placeholder text
                        Text {
                            text: "Search installed packages..."
                            color: Theme.fgDark
                            font.pixelSize: 13
                            font.family: Theme.fontFamily
                            visible: searchInput.text === ""
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    // Clear button
                    Text {
                        text: "󰅖"
                        font.pixelSize: 16
                        color: Theme.fgMuted
                        visible: searchInput.text !== ""
                        
                        TapHandler {
                            onTapped: searchInput.text = ""
                        }
                    }
                }
            }

            // Refresh list button
            Rectangle {
                width: 40
                height: 40
                radius: 8
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "󰑐"
                    font.pixelSize: 16
                    color: Theme.fg
                }

                TapHandler {
                    onTapped: {
                        packageScanner.running = false;
                        packageScanner.running = true;
                    }
                }
            }
        }

        // Package List View
        ListView {
            id: appsList
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: appsModel
            spacing: 8
            clip: true
            flickDeceleration: 4000
            maximumFlickVelocity: 6000

            delegate: Rectangle {
                id: card
                width: parent.width
                
                // Filtering based on search query
                property bool matchesSearch: searchInput.text === "" || model.name.toLowerCase().includes(searchInput.text.toLowerCase())
                
                visible: matchesSearch
                height: matchesSearch ? (model.expanded ? 180 : 54) : 0
                Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.InOutQuad } }

                radius: 8
                color: Theme.bgTertiary
                border.color: model.expanded ? Theme.red : Theme.border
                border.width: 1
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    // Header Row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        // Expander Chevron
                        Text {
                            text: model.expanded ? "󰅀" : "󰅂"
                            font.pixelSize: 14
                            color: model.expanded ? Theme.red : Theme.fgMuted
                            
                            TapHandler {
                                onTapped: {
                                    let nextState = !model.expanded;
                                    model.expanded = nextState;
                                    if (nextState && !model.loaded) {
                                        root.fetchDetails(model.name, index);
                                    }
                                }
                            }
                        }

                        // App/Pkg Icon
                        Text {
                            text: "󰏖"
                            font.pixelSize: 18
                            color: Theme.red
                        }

                        // App Name and Version
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            
                            Text {
                                text: model.name
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                elide: Text.ElideRight
                            }

                            Text {
                                text: model.version
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }
                        }

                        // Uninstall Button
                        Rectangle {
                            width: root.uninstallingPackage === model.name ? 110 : 80
                            height: 30
                            radius: 6
                            color: root.uninstallingPackage === model.name ? Theme.bgSecondary : Theme.redBg
                            border.color: root.uninstallingPackage === model.name ? Theme.border : Theme.red
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.uninstallingPackage === model.name ? "Uninstalling..." : "Uninstall"
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                onTapped: {
                                    root.uninstallPackage(model.name, index);
                                }
                            }
                        }
                    }

                    // Expanded Details Section
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        color: Theme.bgSecondary
                        radius: 6
                        visible: model.expanded
                        opacity: model.expanded ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 6

                            // Loading state
                            RowLayout {
                                visible: model.loading
                                spacing: 8
                                Text {
                                    text: "󱑎"
                                    font.pixelSize: 14
                                    color: Theme.red
                                }
                                Text {
                                    text: "Loading metadata..."
                                    font.pixelSize: 11
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }
                            }

                            // Loaded content
                            ColumnLayout {
                                visible: !model.loading
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: model.description
                                    font.pixelSize: 11
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }

                                RowLayout {
                                    spacing: 16
                                    Layout.topMargin: 4

                                    Text {
                                        text: "Size: " + (model.installedSize ? model.installedSize : "Calculating...")
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Text {
                                        text: "Project: " + (model.url ? model.url : "Unknown")
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics


    Scrollbar {


        target: appsList


        topMargin: 80


    }
}
