import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // Core Properties
    property var installedFonts: []
    property string localSearchQuery: ""
    property string searchQuery: ""
    property bool isSearchingGoogle: false
    property string activeInstallingFamily: ""
    property string installStatusMessage: ""
    property bool isZenityRunning: false
    property bool isFlatpakSyncing: false
    property string activePreviewText: "Sphinx of black quartz, judge my vow. 1234567890"
    // Computed filtered installed fonts list
    property var filteredInstalledFonts: {
        if (localSearchQuery.trim() === "")
            return installedFonts;

        let q = localSearchQuery.toLowerCase().trim();
        return installedFonts.filter(function(f) {
            return f.name.toLowerCase().indexOf(q) !== -1;
        });
    }

    // Helper functions
    function refreshInstalledFonts() {
        installedFontsLoader.running = false;
        installedFontsLoader.running = true;
    }

    function searchGoogle(query) {
        root.isSearchingGoogle = true;
        googleSearcher.running = false;
        googleSearcher.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_fonts.py", "--google-search", query];
        googleSearcher.running = true;
    }

    function installGoogleFont(familyName) {
        root.activeInstallingFamily = familyName;
        root.installStatusMessage = "Downloading and registering Google Font: " + familyName + "...";
        googleInstaller.running = false;
        googleInstaller.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_fonts.py", "--google-download", familyName];
        googleInstaller.running = true;
    }

    function triggerZenityPicker() {
        root.isZenityRunning = true;
        root.installStatusMessage = "Waiting for custom file picker selection...";
        zenityInstaller.running = false;
        zenityInstaller.running = true;
    }

    function triggerFlatpakSync() {
        root.isFlatpakSyncing = true;
        root.installStatusMessage = "Syncing system font config to Flatpak sandboxes...";
        flatpakSyncer.running = false;
        flatpakSyncer.running = true;
    }

    // Populate Google Fonts with popular fonts on completed
    Component.onCompleted: {
        searchGoogle("");
    }

    // Google Fonts list model
    ListModel {
        id: googleFontsModel
    }

    // Load system fonts on startup
    Process {
        id: installedFontsLoader

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_fonts.py", "--list"]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text);
                    if (data && !data.error)
                        root.installedFonts = data;

                } catch (e) {
                    console.log("Error loading installed fonts:", e);
                }
            }
        }

    }

    // Search Google Fonts using helper script
    Process {
        id: googleSearcher

        stdout: StdioCollector {
            onStreamFinished: {
                googleFontsModel.clear();
                root.isSearchingGoogle = false;
                try {
                    let data = JSON.parse(text);
                    if (data && data.length > 0) {
                        for (let i = 0; i < data.length; i++) {
                            googleFontsModel.append({
                                "family": data[i].family,
                                "category": data[i].category,
                                "designers": data[i].designers.join(", "),
                                "variantsCount": data[i].variants.length
                            });
                        }
                    }
                } catch (e) {
                    console.log("Error parsing Google Fonts search results:", e);
                }
            }
        }

    }

    // Download & Install a Google Font
    Process {
        id: googleInstaller

        stdout: StdioCollector {
            onStreamFinished: {
                root.activeInstallingFamily = "";
                try {
                    let res = JSON.parse(text);
                    root.installStatusMessage = res.message;
                    if (res.status === "success")
                        root.refreshInstalledFonts();

                } catch (e) {
                    root.installStatusMessage = "Font installation failed.";
                }
            }
        }

    }

    // Custom Font File Installer via Zenity
    Process {
        id: zenityInstaller

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_fonts.py", "--install-zenity"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.isZenityRunning = false;
                try {
                    let res = JSON.parse(text);
                    root.installStatusMessage = res.message;
                    if (res.status === "success")
                        root.refreshInstalledFonts();

                } catch (e) {
                    root.installStatusMessage = "Local font installation cancelled or failed.";
                }
            }
        }

    }

    // Flatpak font sync process
    Process {
        id: flatpakSyncer

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_fonts.py", "--sync-flatpak"]

        stdout: StdioCollector {
            onStreamFinished: {
                root.isFlatpakSyncing = false;
                try {
                    let res = JSON.parse(text);
                    root.installStatusMessage = res.message;
                } catch (e) {
                    root.installStatusMessage = "Flatpak fonts synchronized successfully.";
                }
            }
        }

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

            width: parent.width - 48
            anchors.top: parent.top
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.leftMargin: 24
            spacing: 28

            // Typography Header
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "Typography & Font Orchestrator"
                    font.pixelSize: 18
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Text {
                    text: "Configure desktop and flatpak typefaces, search and download Google Fonts, or install custom font files."
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

            }

            // Floating banner for status messages
            Rectangle {
                Layout.fillWidth: true
                height: 48
                visible: root.installStatusMessage !== ""
                color: Theme.bgTertiary
                border.color: Theme.red
                border.width: 1
                radius: 8

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 12

                    Text {
                        text: "✦"
                        color: Theme.red
                        font.pixelSize: 14
                        font.bold: true
                    }

                    Text {
                        text: root.installStatusMessage
                        color: Theme.fg
                        font.pixelSize: 12
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    // Close banner
                    Text {
                        text: "✕"
                        color: Theme.fgMuted
                        font.pixelSize: 11
                        font.family: Theme.fontFamily

                        TapHandler {
                            onTapped: root.installStatusMessage = ""
                        }

                    }

                }

            }

            // Modern Control Panels Grid
            RowLayout {
                Layout.fillWidth: true
                spacing: 18

                // Zenity Installer Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    height: 120
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    radius: 10

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "📥"
                                font.pixelSize: 14
                            }

                            Text {
                                text: "Custom Font Installer"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Text {
                            text: "Register individual TTF, OTF, WOFF, or WOFF2 local font files onto your system using Zenity picker overlays."
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                        Item {
                            Layout.fillHeight: true
                        }

                        Rectangle {
                            id: zenityBtn

                            Layout.fillWidth: true
                            height: 32
                            radius: 6
                            color: zenityHover.hovered ? Theme.redBg : Theme.bgSecondary
                            border.color: zenityHover.hovered ? Theme.red : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.isZenityRunning ? "OPENING PICKER..." : "INSTALL LOCAL FONTS"
                                font.pixelSize: 10
                                font.bold: true
                                color: zenityHover.hovered ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: zenityHover
                            }

                            TapHandler {
                                onTapped: root.triggerZenityPicker()
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                        }

                    }

                }

                // Flatpak Sync Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    height: 120
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    radius: 10

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 8

                        RowLayout {
                            spacing: 8

                            Text {
                                text: "📦"
                                font.pixelSize: 14
                            }

                            Text {
                                text: "Flatpak Sandbox Sync"
                                font.pixelSize: 13
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        Text {
                            text: "Expose your custom host fonts directories to sandboxed flatpaks seamlessly, resolving fallback errors."
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            wrapMode: Text.Wrap
                            Layout.fillWidth: true
                        }

                        Item {
                            Layout.fillHeight: true
                        }

                        Rectangle {
                            id: flatpakBtn

                            Layout.fillWidth: true
                            height: 32
                            radius: 6
                            color: flatpakHover.hovered ? Theme.redBg : Theme.bgSecondary
                            border.color: flatpakHover.hovered ? Theme.red : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.isFlatpakSyncing ? "SYNCING..." : "SYNC TO FLATPAK"
                                font.pixelSize: 10
                                font.bold: true
                                color: flatpakHover.hovered ? Theme.fg : Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: flatpakHover
                            }

                            TapHandler {
                                onTapped: root.triggerFlatpakSync()
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                        }

                    }

                }

            }

            // Google Fonts Search and Explore
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "✦ Search & Register Google Fonts"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Text {
                        text: root.isSearchingGoogle ? "Querying metadata..." : ""
                        font.pixelSize: 10
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }

                }

                // Premium Search Field
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Rectangle {
                        Layout.fillWidth: true
                        height: 38
                        radius: 8
                        color: gInput.activeFocus ? Theme.bgSecondary : Theme.bgTertiary
                        border.color: gInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: "🔍"
                                font.pixelSize: 12
                                color: Theme.fgMuted
                            }

                            TextInput {
                                id: gInput

                                Layout.fillWidth: true
                                color: Theme.fg
                                font.pixelSize: 12
                                font.family: Theme.fontFamily
                                text: root.searchQuery
                                clip: true
                                onTextChanged: root.searchQuery = text

                                Text {
                                    text: "Type a Google Font family name (e.g. Poppins, Playfair Display)..."
                                    font.pixelSize: 12
                                    font.family: Theme.fontFamily
                                    color: Theme.fgDark
                                    visible: parent.text === ""
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                }

                            }

                            Text {
                                text: "✕"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                visible: gInput.text !== ""

                                TapHandler {
                                    onTapped: {
                                        gInput.text = "";
                                        root.searchGoogle("");
                                    }
                                }

                            }

                        }

                    }

                    Rectangle {
                        width: 120
                        height: 38
                        radius: 8
                        color: searchBtnHover.hovered ? Theme.redBg : Theme.bgTertiary
                        border.color: searchBtnHover.hovered ? Theme.red : Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "SEARCH ONLINE"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: searchBtnHover
                        }

                        TapHandler {
                            onTapped: root.searchGoogle(root.searchQuery)
                        }

                    }

                }

                // Google Fonts Horizontal Cards Grid
                Rectangle {
                    Layout.fillWidth: true
                    height: 155
                    color: "transparent"

                    ListView {
                        id: googleList

                        anchors.fill: parent
                        orientation: ListView.Horizontal
                        model: googleFontsModel
                        spacing: 14
                        clip: true

                        delegate: Rectangle {
                            width: 220
                            height: 145
                            radius: 10
                            color: Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: model.family
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        color: Theme.redBg
                                        radius: 4
                                        width: 50
                                        height: 18

                                        Text {
                                            anchors.centerIn: parent
                                            text: model.variantsCount + " styles"
                                            font.pixelSize: 8
                                            font.bold: true
                                            color: Theme.red
                                            font.family: Theme.fontFamily
                                        }

                                    }

                                }

                                Text {
                                    text: model.category + " • By " + model.designers
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                // Quick Preview Area
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 38
                                    color: Theme.bgSecondary
                                    radius: 6
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        width: parent.width - 16
                                        text: model.family
                                        font.pixelSize: 14
                                        color: Theme.fg
                                        font.family: model.family
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideRight
                                    }

                                }

                                Item {
                                    Layout.fillHeight: true
                                }

                                Rectangle {
                                    id: cardInstallBtn

                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 5
                                    color: root.activeInstallingFamily === model.family ? Theme.bgSecondary : (cardInstallHover.hovered ? Theme.redBg : Theme.bgSecondary)
                                    border.color: root.activeInstallingFamily === model.family ? Theme.border : (cardInstallHover.hovered ? Theme.red : Theme.border)
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.activeInstallingFamily === model.family ? "INSTALLING..." : "DOWNLOAD & REGISTER"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: cardInstallHover.hovered ? Theme.fg : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: cardInstallHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (root.activeInstallingFamily === "")
                                                root.installGoogleFont(model.family);

                                        }
                                    }

                                }

                            }

                        }

                    }

                    // Fallback for no Google Fonts
                    Text {
                        visible: googleFontsModel.count === 0
                        anchors.centerIn: parent
                        text: "No Google Fonts loaded or connection error."
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        color: Theme.fgDark
                    }

                }

            }

            // System Installed Fonts Gallery
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    Text {
                        text: "✦ Registered System Typefaces (" + root.installedFonts.length + ")"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    // Premium Filter input field
                    Rectangle {
                        width: 220
                        height: 32
                        radius: 6
                        color: filterInput.activeFocus ? Theme.bgSecondary : Theme.bgTertiary
                        border.color: filterInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: "🔍"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                            }

                            TextInput {
                                id: filterInput

                                Layout.fillWidth: true
                                color: Theme.fg
                                font.pixelSize: 10
                                font.family: Theme.fontFamily
                                text: root.localSearchQuery
                                clip: true
                                onTextChanged: root.localSearchQuery = text

                                Text {
                                    text: "Filter registered fonts..."
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    color: Theme.fgDark
                                    visible: parent.text === ""
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                }

                            }

                            Text {
                                text: "✕"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                visible: filterInput.text !== ""

                                TapHandler {
                                    onTapped: filterInput.text = ""
                                }

                            }

                        }

                    }

                }

                // Sentence Picker / Customizer Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "Preview Text:"
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 6
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        TextInput {
                            id: previewInput

                            anchors.fill: parent
                            anchors.margins: 6
                            color: Theme.fg
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            text: root.activePreviewText
                            clip: true
                            onTextChanged: root.activePreviewText = text
                        }

                    }

                }

                // Beautiful Preview Grid Column
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Repeater {
                        model: root.filteredInstalledFonts

                        delegate: Rectangle {
                            width: pageCol.width
                            height: 100
                            radius: 10
                            color: Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 8

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: modelData.name
                                        font.pixelSize: 12
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: "SYSTEM REGISTERED"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        font.bold: true
                                    }

                                }

                                // Interactive Text Preview using the specific family
                                Text {
                                    text: root.activePreviewText
                                    font.pixelSize: 18
                                    color: Theme.fg
                                    font.family: modelData.name
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    verticalAlignment: Text.AlignVCenter
                                }

                            }

                        }

                    }

                    // Empty filter fallback
                    Text {
                        visible: root.filteredInstalledFonts.length === 0
                        text: "No registered fonts match your filter criteria."
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        color: Theme.fgDark
                    }

                }

            }

            // Bottom Spacing Item
            Item {
                height: 40
            }

        }

    }

    // Modern custom unified smooth Scrollbar
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
