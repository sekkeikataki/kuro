import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    id: root

    // --- State Properties ---
    property string searchQuery: ""
    property string flushStatus: "" // "", "loading", "success", "error"
    // Modal Form State
    property bool showModal: false
    property bool isEditing: false
    property string editOriginalIp: ""
    property string editOriginalDomains: ""
    property string formIp: ""
    property string formDomains: ""
    property string formComment: ""

    // --- Helpers ---
    function resetForm() {
        root.formIp = "";
        root.formDomains = "";
        root.formComment = "";
        root.editOriginalIp = "";
        root.editOriginalDomains = "";
        root.isEditing = false;
    }

    function refreshHosts() {
        readHostsProcess.running = false;
        readHostsProcess.running = true;
    }

    function saveNewEntry() {
        hostsActionProcess.running = false;
        hostsActionProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/hosts_manager.py", "add", "--ip", root.formIp, "--domains", root.formDomains, "--comment", root.formComment];
        hostsActionProcess.running = true;
    }

    function saveEditEntry() {
        hostsActionProcess.running = false;
        hostsActionProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/hosts_manager.py", "edit", "--old-ip", root.editOriginalIp, "--old-domains", root.editOriginalDomains, "--new-ip", root.formIp, "--new-domains", root.formDomains, "--comment", root.formComment];
        hostsActionProcess.running = true;
    }

    function deleteEntry(ip, domains) {
        hostsActionProcess.running = false;
        hostsActionProcess.command = ["pkexec", "python3", "/home/sekkei/.config/quickshell/Settings/scripts/hosts_manager.py", "delete", "--ip", ip, "--domains", domains];
        hostsActionProcess.running = true;
    }

    function flushDNSCache() {
        root.flushStatus = "loading";
        flushProcess.running = false;
        flushProcess.running = true;
    }

    function filterHosts(ip, domains, comment) {
        if (root.searchQuery.trim() === "")
            return true;

        let q = root.searchQuery.toLowerCase();
        return ip.toLowerCase().includes(q) || domains.toLowerCase().includes(q) || comment.toLowerCase().includes(q);
    }

    Component.onCompleted: {
        refreshHosts();
    }

    // --- Models ---
    ListModel {
        id: hostsModel
    }

    // --- Processes ---
    // 1. Read hosts file
    Process {
        id: readHostsProcess

        command: ["python3", "/home/sekkei/.config/quickshell/Settings/scripts/hosts_manager.py", "read"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                hostsModel.clear();
                try {
                    let list = JSON.parse(text.trim());
                    if (list && list.error) {
                        console.log("Error reading hosts: " + list.error);
                        return ;
                    }
                    list.forEach((item) => {
                        hostsModel.append(item);
                    });
                } catch (e) {
                    console.log("Error parsing hosts JSON: " + e);
                }
            }
        }

    }

    // 2. Add/Edit/Delete action executor
    Process {
        id: hostsActionProcess

        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.refreshHosts();
                root.showModal = false;
                root.resetForm();
            }
        }

    }

    // 3. DNS Cache Flusher Process
    Process {
        id: flushProcess

        command: ["resolvectl", "flush-caches"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                root.flushStatus = "success";
                flushTimer.start();
            }
        }

    }

    Timer {
        id: flushTimer

        interval: 3000
        onTriggered: root.flushStatus = ""
    }

    // --- Main Layout ---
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

            width: parent.width - 24
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 24

            // Header Section
            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: "Local DNS & Hosts Mapper"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "Map custom domains to local or custom IP addresses, clear resolve caches, and manage hostnames."
                        font.pixelSize: 10
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                }

                // Refresh Button
                Rectangle {
                    width: 80
                    height: 28
                    radius: 4
                    color: refreshHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "Refresh"
                        font.pixelSize: 11
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    HoverHandler {
                        id: refreshHover
                    }

                    TapHandler {
                        onTapped: root.refreshHosts()
                    }

                }

            }

            // DNS Cache Flush and Resolver Control Card
            Rectangle {
                Layout.fillWidth: true
                height: 72
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 16

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 8
                        color: Theme.redBg

                        Text {
                            anchors.centerIn: parent
                            text: ""
                            font.pixelSize: 18
                            color: Theme.red
                        }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "DNS Resolver Cache"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Flush active system caches to force hostname mapping updates immediately."
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                    // Flush Button & Badge Layout
                    RowLayout {
                        spacing: 12

                        // Live status badge
                        Rectangle {
                            height: 22
                            radius: 4
                            color: root.flushStatus === "success" ? "#1a3b1a" : (root.flushStatus === "error" ? "#3b1a1a" : "transparent")
                            border.color: root.flushStatus === "success" ? Theme.green : (root.flushStatus === "error" ? Theme.red : "transparent")
                            border.width: root.flushStatus === "" ? 0 : 1
                            visible: root.flushStatus !== ""
                            implicitWidth: flushStatusText.implicitWidth + 16

                            Text {
                                id: flushStatusText

                                anchors.centerIn: parent
                                text: root.flushStatus === "success" ? "Caches Cleared" : (root.flushStatus === "error" ? "Flush Failed" : "Flushing...")
                                font.pixelSize: 8
                                font.bold: true
                                color: root.flushStatus === "success" ? Theme.green : Theme.red
                                font.family: Theme.fontFamily
                            }

                        }

                        Rectangle {
                            width: 110
                            height: 32
                            radius: 6
                            color: flushHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                            border.color: Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: root.flushStatus === "loading" ? "Flushing..." : "Flush Cache"
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: flushHover
                            }

                            TapHandler {
                                enabled: root.flushStatus !== "loading"
                                onTapped: root.flushDNSCache()
                            }

                        }

                    }

                }

            }

            // Search Bar & Filter Options
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 6
                    color: Theme.bgTertiary
                    border.color: searchField.activeFocus ? Theme.red : Theme.border
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: "🔍"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                        }

                        TextInput {
                            id: searchField

                            Layout.fillWidth: true
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            onTextChanged: root.searchQuery = text

                            Text {
                                text: "Search mappings by IP, hostnames, or comments..."
                                font.pixelSize: 11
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
                            font.family: Theme.fontFamily
                            color: Theme.fgMuted
                            visible: searchField.text !== ""

                            TapHandler {
                                onTapped: searchField.text = ""
                            }

                        }

                    }

                }

                // Add Override Button
                Rectangle {
                    width: 140
                    height: 32
                    radius: 6
                    color: addHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: Theme.red
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "+ Add Override"
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    HoverHandler {
                        id: addHover
                    }

                    TapHandler {
                        onTapped: {
                            root.isEditing = false;
                            root.showModal = true;
                        }
                    }

                }

            }

            // Section: DNS Mapping Roster Table
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 8
                    Layout.rightMargin: 8
                    spacing: 12

                    Text {
                        text: "IP ADDRESS"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 130
                    }

                    Text {
                        text: "HOSTNAMES / DOMAINS"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.fillWidth: true
                    }

                    Text {
                        text: "COMMENT"
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.preferredWidth: 200
                    }

                    Item {
                        Layout.preferredWidth: 120
                    }

                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                Repeater {
                    model: hostsModel

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: visible ? 38 : 0
                        color: index % 2 === 0 ? Theme.bgTertiary : "transparent"
                        radius: 4
                        visible: root.filterHosts(model.ip, model.domains, model.comment)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 12

                            Text {
                                text: model.ip
                                font.pixelSize: 10
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 130
                                elide: Text.ElideRight
                            }

                            Text {
                                text: model.domains
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: model.comment !== "" ? model.comment : "—"
                                font.pixelSize: 10
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                                Layout.preferredWidth: 200
                                elide: Text.ElideRight
                            }

                            // Actions Layout
                            RowLayout {
                                spacing: 6
                                Layout.preferredWidth: 120

                                // Edit Button
                                Rectangle {
                                    width: 54
                                    height: 22
                                    radius: 4
                                    color: editBtnHover.hovered ? Theme.bgTertiary : Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Edit"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: editBtnHover
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.isEditing = true;
                                            root.editOriginalIp = model.ip;
                                            root.editOriginalDomains = model.domains;
                                            root.formIp = model.ip;
                                            root.formDomains = model.domains;
                                            root.formComment = model.comment;
                                            root.showModal = true;
                                        }
                                    }

                                }

                                // Delete Button
                                Rectangle {
                                    width: 60
                                    height: 22
                                    radius: 4
                                    color: deleteBtnHover.hovered ? Theme.red : Theme.redBg
                                    border.color: Theme.red
                                    border.width: 1

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Delete"
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: deleteBtnHover.hovered ? Theme.fg : Theme.red
                                        font.family: Theme.fontFamily
                                    }

                                    HoverHandler {
                                        id: deleteBtnHover
                                    }

                                    TapHandler {
                                        onTapped: root.deleteEntry(model.ip, model.domains)
                                    }

                                }

                            }

                        }

                    }

                }

            }

            Item {
                height: 20
            }

        }

    }

    // --- Glassmorphic Modal Dialog Overlay ---
    Rectangle {
        id: modalOverlay

        anchors.fill: parent
        color: "#d0000000" // Glassmorphic background blend
        visible: root.showModal
        z: 100

        // Prevent click/tap propagation to layers behind
        TapHandler {
        }

        Rectangle {
            id: modalContainer

            anchors.centerIn: parent
            width: Math.min(480, parent.width - 40)
            height: 330
            radius: 12
            color: Theme.bgSecondary
            border.color: Theme.border
            border.width: 1

            // Colorful premium indicator border at the top
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: 3
                radius: 1.5
                color: Theme.red
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 16

                ColumnLayout {
                    spacing: 4
                    Layout.fillWidth: true

                    Text {
                        text: root.isEditing ? "Edit DNS Mapping Override" : "Create DNS Mapping Override"
                        font.pixelSize: 13
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }

                    Text {
                        text: "🔒 Administrator authentication is required to write changes to system hosts file."
                        font.pixelSize: 8
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                }

                // IP Address Input Field
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "IP Address"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.bgTertiary
                        border.color: ipInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: ipInput

                            anchors.fill: parent
                            anchors.margins: 8
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            text: root.formIp
                            onTextChanged: root.formIp = text
                        }

                    }

                }

                // Domain Names Input Field
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Domain Names / Hostnames (space-separated)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.bgTertiary
                        border.color: domainsInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: domainsInput

                            anchors.fill: parent
                            anchors.margins: 8
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            text: root.formDomains
                            onTextChanged: root.formDomains = text
                        }

                    }

                }

                // Comment Input Field
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Text {
                        text: "Comment / Note (Optional)"
                        font.pixelSize: 9
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 30
                        radius: 5
                        color: Theme.bgTertiary
                        border.color: commentInput.activeFocus ? Theme.red : Theme.border
                        border.width: 1

                        TextInput {
                            id: commentInput

                            anchors.fill: parent
                            anchors.margins: 8
                            font.pixelSize: 10
                            font.family: Theme.fontFamily
                            color: Theme.fg
                            clip: true
                            text: root.formComment
                            onTextChanged: root.formComment = text
                        }

                    }

                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 12

                    // Cancel Button
                    Rectangle {
                        width: 80
                        height: 28
                        radius: 5
                        color: cancelHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: cancelHover
                        }

                        TapHandler {
                            onTapped: {
                                root.showModal = false;
                                root.resetForm();
                            }
                        }

                    }

                    // Save / Apply Button
                    Rectangle {
                        width: 80
                        height: 28
                        radius: 5
                        color: (root.formIp !== "" && root.formDomains !== "") ? (saveHover.hovered ? Theme.red : Theme.redBg) : Theme.bgSecondary
                        border.color: (root.formIp !== "" && root.formDomains !== "") ? Theme.red : Theme.border
                        border.width: 1
                        opacity: (root.formIp !== "" && root.formDomains !== "") ? 1 : 0.4

                        Text {
                            anchors.centerIn: parent
                            text: "Save"
                            font.pixelSize: 10
                            font.bold: true
                            color: (root.formIp !== "" && root.formDomains !== "" && saveHover.hovered) ? Theme.fg : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                        HoverHandler {
                            id: saveHover
                        }

                        TapHandler {
                            enabled: root.formIp !== "" && root.formDomains !== ""
                            onTapped: {
                                if (root.isEditing)
                                    root.saveEditEntry();
                                else
                                    root.saveNewEntry();
                            }
                        }

                    }

                }

            }

        }

    }

    // --- Smooth Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
