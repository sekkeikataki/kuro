import "../../Modules"
import "../../Services"
import QtQuick
import QtQuick.Layouts
import Quickshell.Io

Item {
    // --- Processes ---

    id: root

    // --- State Properties ---
    property var vpns: []
    property bool loadingVpns: true
    property string activeTogglingUuid: ""
    property string loadingAction: ""
    // Add WireGuard Profile Form State
    property bool showAddWgModal: false
    property string activeModalTab: "import" // "import" or "manual"
    // Proxy configuration state
    property bool proxyEnabled: false
    property string proxyType: "HTTP"
    // Toast Notification State
    property bool toastVisible: false
    property string toastType: "Success"
    property string toastMessage: ""

    // --- Core Refresh Logic ---
    function refreshVpns() {
        vpnListFetcher.running = false;
        vpnListFetcher.running = true;
    }

    function refreshProxy() {
        proxyFetcher.running = false;
        proxyFetcher.running = true;
    }

    function showNotification(type, message) {
        root.toastType = type;
        root.toastMessage = message;
        root.toastVisible = true;
        toastTimer.restart();
    }

    function clearWgForm() {
        wgName.text = "";
        wgPrivateKey.text = "";
        wgAddress.text = "10.0.0.2/24";
        wgDns.text = "1.1.1.1";
        wgPublicKey.text = "";
        wgEndpoint.text = "vpn.example.com:51820";
        wgAllowedIps.text = "0.0.0.0/0";
    }

    function toggleVpn(uuid, active) {
        root.activeTogglingUuid = uuid;
        vpnToggler.running = false;
        vpnToggler.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_vpn.py", "toggle", uuid, active ? "true" : "false"];
        vpnToggler.running = true;
    }

    function importWireguardProfile(filePath) {
        root.loadingAction = "Importing WireGuard Profile...";
        wgImporter.running = false;
        wgImporter.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_vpn.py", "import", filePath];
        wgImporter.running = true;
    }

    function createWireguardProfile() {
        if (wgName.text.trim() === "" || wgAddress.text.trim() === "" || wgPrivateKey.text.trim() === "" || wgPublicKey.text.trim() === "") {
            root.showNotification("Error", "Please fill in all required fields (Name, IP, Private Key, Peer Public Key).");
            return ;
        }
        root.loadingAction = "Creating WireGuard Profile...";
        wgCreator.running = false;
        wgCreator.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_vpn.py", "create-wg", wgName.text, wgAddress.text, wgDns.text, wgPrivateKey.text, wgPublicKey.text, wgEndpoint.text, wgAllowedIps.text || "0.0.0.0/0"];
        wgCreator.running = true;
    }

    function saveProxySettings() {
        root.loadingAction = "Saving Proxy Settings...";
        proxySetter.running = false;
        proxySetter.command = ["/home/sekkei/.config/quickshell/Settings/scripts/update_vpn.py", "set-proxy", root.proxyEnabled ? "true" : "false", root.proxyType, proxyHostInput.text, proxyPortInput.text, proxyBypassInput.text];
        proxySetter.running = true;
    }

    Component.onCompleted: {
        root.refreshVpns();
        root.refreshProxy();
    }

    // 1. Fetch VPN list
    Process {
        id: vpnListFetcher

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_vpn.py", "list"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text.trim());
                    root.vpns = data;
                } catch (e) {
                    console.log("Error parsing VPN list: " + e);
                }
                root.loadingVpns = false;
            }
        }

    }

    // 2. Toggle VPN Connection State
    Process {
        id: vpnToggler

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success)
                        root.showNotification("Success", res.message || "VPN connection toggled successfully.");
                    else
                        root.showNotification("Error", res.message || "Failed to toggle VPN.");
                } catch (e) {
                    root.showNotification("Error", "Unexpected output: " + text.trim());
                }
                root.refreshVpns();
                root.activeTogglingUuid = "";
            }
        }

    }

    // 3. Zenity file selector for importing wireguard .conf
    Process {
        id: zenityFileSelector

        command: ["zenity", "--file-selection", "--title=Select WireGuard Configuration", "--file-filter=*.conf"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                let filePath = text.trim();
                if (filePath !== "")
                    root.importWireguardProfile(filePath);

            }
        }

    }

    // 4. Import WireGuard Configuration file
    Process {
        id: wgImporter

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success) {
                        root.showNotification("Success", res.message);
                        root.showAddWgModal = false;
                        root.refreshVpns();
                    } else {
                        root.showNotification("Error", res.message);
                    }
                } catch (e) {
                    root.showNotification("Error", "Import failed: " + text.trim());
                }
                root.loadingAction = "";
            }
        }

    }

    // 5. Create WireGuard profile manually
    Process {
        id: wgCreator

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success) {
                        root.showNotification("Success", res.message);
                        root.showAddWgModal = false;
                        root.clearWgForm();
                        root.refreshVpns();
                    } else {
                        root.showNotification("Error", res.message);
                    }
                } catch (e) {
                    root.showNotification("Error", "Creation failed: " + text.trim());
                }
                root.loadingAction = "";
            }
        }

    }

    // 6. Fetch global proxy settings
    Process {
        id: proxyFetcher

        command: ["/home/sekkei/.config/quickshell/Settings/scripts/update_vpn.py", "get-proxy"]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    root.proxyEnabled = res.enabled;
                    root.proxyType = res.type;
                    proxyHostInput.text = res.host;
                    proxyPortInput.text = res.port;
                    proxyPortSlider.value = parseInt(res.port) || 8080;
                    proxyBypassInput.text = res.bypass;
                } catch (e) {
                    console.log("Error parsing proxy settings: " + e);
                }
            }
        }

    }

    // 7. Save global proxy settings
    Process {
        id: proxySetter

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let res = JSON.parse(text.trim());
                    if (res.success) {
                        root.showNotification("Success", res.message);
                        root.refreshProxy();
                    } else {
                        root.showNotification("Error", res.message);
                    }
                } catch (e) {
                    root.showNotification("Error", "Failed to save proxy: " + text.trim());
                }
                root.loadingAction = "";
            }
        }

    }

    // --- Timers and Init ---
    Timer {
        id: pollTimer

        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.refreshVpns();
        }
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
            spacing: 28

            // Header Section
            ColumnLayout {
                spacing: 4
                Layout.fillWidth: true

                Text {
                    text: "Virtual Private Networks & Proxy Servers"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Text {
                    text: root.loadingAction !== "" ? root.loadingAction : "Establish secure VPN connections and route traffic through system-wide environment proxies."
                    font.pixelSize: 10
                    color: root.loadingAction !== "" ? Theme.red : Theme.fgMuted
                    font.family: Theme.fontFamily
                    elide: Text.ElideRight
                    Layout.fillWidth: true

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                        }

                    }

                }

            }

            // SECTION 1: NetworkManager VPN List Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: "Network VPN Tunnels"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // Add Profile Button
                    Rectangle {
                        width: 140
                        height: 28
                        radius: 6
                        color: addWgHover.hovered ? Theme.red : Theme.redBg
                        border.color: Theme.red
                        border.width: 1

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰦝"
                                font.pixelSize: 13
                                color: Theme.fg
                            }

                            Text {
                                text: "Add WireGuard"
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                        }

                        HoverHandler {
                            id: addWgHover
                        }

                        TapHandler {
                            onTapped: {
                                root.clearWgForm();
                                root.showAddWgModal = true;
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }

                        }

                    }

                }

                // VPN Connections List
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    visible: root.vpns.length > 0 && !root.loadingVpns

                    Repeater {
                        model: root.vpns

                        delegate: Rectangle {
                            id: vpnCard

                            Layout.fillWidth: true
                            height: 60
                            radius: 10
                            color: modelData.active ? Theme.redBg : (vpnCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                            border.color: modelData.active ? Theme.red : (vpnCardHover.hovered ? Theme.borderActive : Theme.border)
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 14

                                // Connection status dot
                                Rectangle {
                                    width: 8
                                    height: 8
                                    radius: 4
                                    color: modelData.active ? Theme.green : Theme.fgDark
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                // Connection Icon
                                Text {
                                    text: "󰦝"
                                    font.pixelSize: 22
                                    color: modelData.active ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        text: modelData.name
                                        font.pixelSize: 13
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: "Type: " + modelData.subtype + " • UUID: " + modelData.uuid.substring(0, 8) + "..."
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                }

                                // Connection toggle states / Async Loader
                                Item {
                                    width: 44
                                    height: 24

                                    // Loading Spinner
                                    Rectangle {
                                        visible: root.activeTogglingUuid === modelData.uuid
                                        anchors.centerIn: parent
                                        width: 20
                                        height: 20
                                        color: "transparent"
                                        border.color: Theme.red
                                        border.width: 2
                                        radius: 10

                                        Rectangle {
                                            width: 6
                                            height: 6
                                            radius: 3
                                            color: Theme.fg
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: -2
                                        }

                                        RotationAnimation on rotation {
                                            from: 0
                                            to: 360
                                            duration: 1000
                                            loops: Animation.Infinite
                                            running: root.activeTogglingUuid === modelData.uuid
                                        }

                                    }

                                    // Elegant Switch
                                    Rectangle {
                                        visible: root.activeTogglingUuid !== modelData.uuid
                                        anchors.fill: parent
                                        radius: 12
                                        color: modelData.active ? Theme.redBg : Theme.bgSecondary
                                        border.color: modelData.active ? Theme.red : Theme.border
                                        border.width: 1

                                        Rectangle {
                                            x: modelData.active ? 22 : 2
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 20
                                            height: 20
                                            radius: 10
                                            color: modelData.active ? Theme.red : Theme.fgDark

                                            Behavior on x {
                                                NumberAnimation {
                                                    duration: 150
                                                    easing.type: Easing.OutQuint
                                                }

                                            }

                                        }

                                        TapHandler {
                                            onTapped: {
                                                root.toggleVpn(modelData.uuid, modelData.active);
                                            }
                                        }

                                    }

                                }

                            }

                            HoverHandler {
                                id: vpnCardHover
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                        }

                    }

                }

                // Loading VPN list overlay/skeleton
                Rectangle {
                    Layout.fillWidth: true
                    height: 80
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    visible: root.loadingVpns

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 12

                        Text {
                            text: "Scanning Connection Profiles..."
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                }

                // Placeholder if no VPNs
                Rectangle {
                    Layout.fillWidth: true
                    height: 80
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1
                    visible: root.vpns.length === 0 && !root.loadingVpns

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        Text {
                            text: "󰘾"
                            font.pixelSize: 32
                            color: Theme.fgDark
                        }

                        Column {
                            Layout.fillWidth: true
                            spacing: 4

                            Text {
                                text: "No VPN Connections Configured"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Text {
                                text: "Click 'Add WireGuard' or import a config to secure your network."
                                font.pixelSize: 10
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }

                        }

                    }

                }

            }

            // SECTION 2: Global System Proxy configuration Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Global Environment Proxy Gateway"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: proxyGrid.implicitHeight + 40
                    radius: 12
                    color: Theme.bgTertiary
                    border.color: root.proxyEnabled ? Theme.redBg : Theme.border
                    border.width: 1

                    ColumnLayout {
                        id: proxyGrid

                        anchors.fill: parent
                        anchors.margins: 20
                        spacing: 18

                        // Proxy Master Enable Switch
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16

                            Text {
                                text: "󰖟"
                                font.pixelSize: 22
                                color: root.proxyEnabled ? Theme.red : Theme.fgMuted
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: "Route Network Traffic via Proxy"
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: Theme.fg
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    text: root.proxyEnabled ? "Proxy server active globally for HTTP, HTTPS, and SOCKS5." : "Direct connection. All system traffic bypasses proxy gateways."
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                            }

                            // Switch
                            Rectangle {
                                width: 44
                                height: 24
                                radius: 12
                                color: root.proxyEnabled ? Theme.redBg : Theme.bgSecondary
                                border.color: root.proxyEnabled ? Theme.red : Theme.border
                                border.width: 1

                                Rectangle {
                                    x: root.proxyEnabled ? 22 : 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: root.proxyEnabled ? Theme.red : Theme.fgDark

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: 150
                                            easing.type: Easing.OutQuint
                                        }

                                    }

                                }

                                TapHandler {
                                    onTapped: {
                                        root.proxyEnabled = !root.proxyEnabled;
                                    }
                                }

                            }

                        }

                        // Form Controls (Enabled only when proxy is toggled)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            opacity: root.proxyEnabled ? 1 : 0.4
                            enabled: root.proxyEnabled

                            // Proxy Type Selector
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12

                                Text {
                                    text: "Proxy Protocol"
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                    Layout.preferredWidth: 100
                                }

                                RowLayout {
                                    spacing: 8

                                    Repeater {
                                        model: ["HTTP", "HTTPS", "SOCKS5"]

                                        delegate: Rectangle {
                                            width: 78
                                            height: 26
                                            radius: 6
                                            color: root.proxyType === modelData ? Theme.redBg : (protoHover.hovered ? Theme.bgSecondary : "transparent")
                                            border.color: root.proxyType === modelData ? Theme.red : Theme.border
                                            border.width: 1

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.pixelSize: 10
                                                font.bold: root.proxyType === modelData
                                                color: Theme.fg
                                                font.family: Theme.fontFamily
                                            }

                                            HoverHandler {
                                                id: protoHover
                                            }

                                            TapHandler {
                                                onTapped: {
                                                    root.proxyType = modelData;
                                                    // Set reasonable default ports based on protocol if field is empty
                                                    if (proxyPortInput.text === "" || proxyPortInput.text === "8080" || proxyPortInput.text === "1080") {
                                                        if (modelData === "SOCKS5") {
                                                            proxyPortInput.text = "1080";
                                                            proxyPortSlider.value = 1080;
                                                        } else {
                                                            proxyPortInput.text = "8080";
                                                            proxyPortSlider.value = 8080;
                                                        }
                                                    }
                                                }
                                            }

                                            Behavior on color {
                                                ColorAnimation {
                                                    duration: 100
                                                }

                                            }

                                        }

                                    }

                                }

                            }

                            // Proxy Server Host/Port Configuration
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 14

                                // Host Name / IP address
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Text {
                                        text: "Proxy Hostname or IP Address"
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 32
                                        radius: 6
                                        color: Theme.bgSecondary
                                        border.color: proxyHostInput.activeFocus ? Theme.red : Theme.border
                                        border.width: 1

                                        TextInput {
                                            id: proxyHostInput

                                            anchors.fill: parent
                                            anchors.margins: 6
                                            color: Theme.fg
                                            font.pixelSize: 11
                                            font.family: Theme.fontFamily
                                            clip: true

                                            Text {
                                                text: "e.g. 127.0.0.1"
                                                color: Theme.fgDark
                                                font.pixelSize: 11
                                                font.family: Theme.fontFamily
                                                visible: parent.text === ""
                                                anchors.fill: parent
                                                verticalAlignment: TextInput.AlignVCenter
                                            }

                                        }

                                    }

                                }

                                // Port
                                ColumnLayout {
                                    Layout.preferredWidth: 100
                                    spacing: 4

                                    Text {
                                        text: "Port"
                                        font.pixelSize: 10
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        height: 32
                                        radius: 6
                                        color: Theme.bgSecondary
                                        border.color: proxyPortInput.activeFocus ? Theme.red : Theme.border
                                        border.width: 1

                                        TextInput {
                                            id: proxyPortInput

                                            anchors.fill: parent
                                            anchors.margins: 6
                                            color: Theme.fg
                                            font.pixelSize: 11
                                            font.family: Theme.fontFamily
                                            clip: true
                                            onTextChanged: {
                                                let p = parseInt(text);
                                                if (p >= 1 && p <= 65535)
                                                    proxyPortSlider.value = Math.max(80, Math.min(9999, p));

                                            }

                                            Text {
                                                text: "8080"
                                                color: Theme.fgDark
                                                font.pixelSize: 11
                                                font.family: Theme.fontFamily
                                                visible: parent.text === ""
                                                anchors.fill: parent
                                                verticalAlignment: TextInput.AlignVCenter
                                            }

                                        }

                                    }

                                }

                            }

                            // Dynamic Port Slider tuning (HTTP/SOCKS standard port adjustments)
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true

                                    Text {
                                        text: "Quick Port Selector"
                                        font.pixelSize: 9
                                        color: Theme.fgMuted
                                        font.family: Theme.fontFamily
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                    }

                                    Text {
                                        text: Math.round(proxyPortSlider.value)
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: Theme.red
                                        font.family: Theme.fontFamily
                                    }

                                }

                                Slider {
                                    id: proxyPortSlider

                                    Layout.fillWidth: true
                                    from: 80
                                    to: 9999
                                    value: 8080
                                    onMoved: (val) => {
                                        let cleanVal = Math.round(val);
                                        proxyPortInput.text = cleanVal.toString();
                                    }
                                }

                            }

                            // Bypass Host Override Addresses
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    text: "Bypass Proxy for These Hosts (comma-separated list)"
                                    font.pixelSize: 10
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 50
                                    radius: 6
                                    color: Theme.bgSecondary
                                    border.color: proxyBypassInput.activeFocus ? Theme.red : Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: proxyBypassInput

                                        anchors.fill: parent
                                        anchors.margins: 6
                                        color: Theme.fg
                                        font.pixelSize: 11
                                        font.family: Theme.fontFamily
                                        clip: true

                                        Text {
                                            text: "e.g. localhost, 127.0.0.1, .local, 192.168.1.0/24"
                                            color: Theme.fgDark
                                            font.pixelSize: 11
                                            font.family: Theme.fontFamily
                                            visible: parent.text === ""
                                            anchors.fill: parent
                                            verticalAlignment: TextInput.AlignVCenter
                                        }

                                    }

                                }

                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 150
                                }

                            }

                        }

                        // Save Trigger
                        Rectangle {
                            Layout.fillWidth: true
                            height: 34
                            radius: 6
                            color: saveProxyHover.hovered ? Theme.red : Theme.redBg
                            border.color: Theme.red
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: "Apply Global Proxy Settings"
                                font.pixelSize: 11
                                font.bold: true
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            HoverHandler {
                                id: saveProxyHover
                            }

                            TapHandler {
                                onTapped: root.saveProxySettings()
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                        }

                    }

                    Behavior on border.color {
                        ColorAnimation {
                            duration: 150
                        }

                    }

                }

            }

            Item {
                height: 10
            }

        }

    }

    // --- Glassmorphic Add WireGuard Profile Modal Popup ---
    Rectangle {
        id: modalOverlay

        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.75)
        visible: root.showAddWgModal
        z: 100

        Rectangle {
            anchors.centerIn: parent
            width: 440
            height: root.activeModalTab === "import" ? 220 : 480
            radius: 16
            color: Qt.rgba(Theme.bgTertiary.r, Theme.bgTertiary.g, Theme.bgTertiary.b, 0.92)
            border.color: Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 14

                // Modal Header
                RowLayout {
                    Layout.fillWidth: true

                    ColumnLayout {
                        spacing: 2
                        Layout.fillWidth: true

                        Text {
                            text: "Add WireGuard Profile"
                            font.pixelSize: 13
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Import an existing .conf file or configure profile inputs manually."
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }

                    }

                    Text {
                        text: "✕"
                        font.pixelSize: 12
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily

                        TapHandler {
                            onTapped: root.showAddWgModal = false
                        }

                    }

                }

                // Modal Tab Selector (Import vs Manual)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: [{
                            "id": "import",
                            "title": "Import File (.conf)"
                        }, {
                            "id": "manual",
                            "title": "Manual Setup"
                        }]

                        delegate: Rectangle {
                            Layout.fillWidth: true
                            height: 26
                            radius: 6
                            color: root.activeModalTab === modelData.id ? Theme.redBg : "transparent"
                            border.color: root.activeModalTab === modelData.id ? Theme.red : Theme.border
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: modelData.title
                                font.pixelSize: 10
                                font.bold: root.activeModalTab === modelData.id
                                color: Theme.fg
                                font.family: Theme.fontFamily
                            }

                            TapHandler {
                                onTapped: root.activeModalTab = modelData.id
                            }

                        }

                    }

                }

                // Tab Content A: File Import Selector
                ColumnLayout {
                    visible: root.activeModalTab === "import"
                    Layout.fillWidth: true
                    spacing: 16
                    Layout.topMargin: 10

                    Rectangle {
                        Layout.fillWidth: true
                        height: 52
                        radius: 8
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "📁 Click to select WG Configuration File"
                            font.pixelSize: 11
                            color: Theme.red
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: {
                                zenityFileSelector.running = false;
                                zenityFileSelector.running = true;
                            }
                        }

                    }

                    Text {
                        text: "* Selecting file triggers Zenity GUI file loader asynchronously."
                        font.pixelSize: 8
                        font.italic: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                }

                // Tab Content B: Manual Setup Form
                Flickable {
                    visible: root.activeModalTab === "manual"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    contentHeight: manualFormCol.implicitHeight
                    contentWidth: width
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: manualFormCol

                        width: parent.width
                        spacing: 10

                        // Profile Name
                        ColumnLayout {
                            spacing: 3
                            Layout.fillWidth: true

                            Text {
                                text: "Profile Name *"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 5
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                TextInput {
                                    id: wgName

                                    anchors.fill: parent
                                    anchors.margins: 5
                                    color: Theme.fg
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    clip: true
                                }

                            }

                        }

                        // Client Private Key
                        ColumnLayout {
                            spacing: 3
                            Layout.fillWidth: true

                            Text {
                                text: "Client Private Key *"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 5
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                TextInput {
                                    id: wgPrivateKey

                                    anchors.fill: parent
                                    anchors.margins: 5
                                    color: Theme.fg
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    clip: true
                                }

                            }

                        }

                        // Interface IP address
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    text: "Client IPv4 Address *"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 5
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: wgAddress

                                        text: "10.0.0.2/24"
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        color: Theme.fg
                                        font.pixelSize: 10
                                        font.family: Theme.fontFamily
                                        clip: true
                                    }

                                }

                            }

                            ColumnLayout {
                                Layout.preferredWidth: 140
                                spacing: 3

                                Text {
                                    text: "DNS Servers"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 5
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: wgDns

                                        text: "1.1.1.1"
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        color: Theme.fg
                                        font.pixelSize: 10
                                        font.family: Theme.fontFamily
                                        clip: true
                                    }

                                }

                            }

                        }

                        // Peer Configuration
                        Rectangle {
                            Layout.fillWidth: true
                            height: 1
                            color: Theme.border
                            Layout.topMargin: 4
                            Layout.bottomMargin: 4
                        }

                        // Peer Public Key
                        ColumnLayout {
                            spacing: 3
                            Layout.fillWidth: true

                            Text {
                                text: "Peer Public Key *"
                                font.pixelSize: 9
                                color: Theme.fgMuted
                                font.family: Theme.fontFamily
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: 28
                                radius: 5
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1

                                TextInput {
                                    id: wgPublicKey

                                    anchors.fill: parent
                                    anchors.margins: 5
                                    color: Theme.fg
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    clip: true
                                }

                            }

                        }

                        // Peer Endpoint / Allowed IPs
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Text {
                                    text: "Endpoint Server (host:port)"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 5
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: wgEndpoint

                                        text: "vpn.example.com:51820"
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        color: Theme.fg
                                        font.pixelSize: 10
                                        font.family: Theme.fontFamily
                                        clip: true
                                    }

                                }

                            }

                            ColumnLayout {
                                Layout.preferredWidth: 140
                                spacing: 3

                                Text {
                                    text: "Allowed IPs"
                                    font.pixelSize: 9
                                    color: Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 28
                                    radius: 5
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1

                                    TextInput {
                                        id: wgAllowedIps

                                        text: "0.0.0.0/0"
                                        anchors.fill: parent
                                        anchors.margins: 5
                                        color: Theme.fg
                                        font.pixelSize: 10
                                        font.family: Theme.fontFamily
                                        clip: true
                                    }

                                }

                            }

                        }

                    }

                }

                // Modal Action Buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Layout.topMargin: 8

                    Rectangle {
                        width: 70
                        height: 32
                        radius: 6
                        color: "transparent"
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.pixelSize: 10
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.showAddWgModal = false
                        }

                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        visible: root.activeModalTab === "manual"
                        width: 120
                        height: 32
                        radius: 6
                        color: Theme.red
                        border.color: Theme.red
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "Save & Create"
                            font.pixelSize: 10
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }

                        TapHandler {
                            onTapped: root.createWireguardProfile()
                        }

                    }

                }

            }

            Behavior on height {
                NumberAnimation {
                    duration: 250
                    easing.type: Easing.OutQuint
                }

            }

        }

        // Catch clicks/taps on overlay to prevent them leaking through
        TapHandler {
        }

    }

    // --- Sliding Toast Notification Toast ---
    Rectangle {
        id: notificationToast

        anchors.top: parent.top
        anchors.topMargin: root.toastVisible ? 20 : -100
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(420, parent.width - 40)
        height: 54
        radius: 8
        color: root.toastType === "Error" ? Theme.redBg : Theme.bgTertiary
        border.color: root.toastType === "Error" ? Theme.red : Theme.border
        border.width: 1
        z: 1000

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 12

            Text {
                text: root.toastType === "Error" ? "󰅚" : "󰄬"
                font.pixelSize: 20
                color: root.toastType === "Error" ? Theme.red : Theme.green
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: root.toastType
                    font.pixelSize: 11
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Text {
                    text: root.toastMessage
                    font.pixelSize: 9
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

            }

            Text {
                text: "✕"
                font.pixelSize: 11
                color: Theme.fgDark
                font.family: Theme.fontFamily

                TapHandler {
                    onTapped: root.toastVisible = false
                }

            }

        }

        Timer {
            id: toastTimer

            interval: 5000
            running: false
            repeat: false
            onTriggered: root.toastVisible = false
        }

        Behavior on anchors.topMargin {
            NumberAnimation {
                duration: 250
                easing.type: Easing.OutBack
            }

        }

    }

    // --- Smooth Unified Scrollbar ---
    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

}
