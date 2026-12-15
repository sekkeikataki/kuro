import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // Core Properties
    property bool nlActive: false
    property string scheduleMode: "manual" // "manual", "sun", "schedule"
    property int dayTemp: 6500
    property int nightTemp: 3500
    property real latitude: 49.7540
    property real longitude: 18.1306
    property real scheduleStartHour: 20.0
    property real scheduleEndHour: 6.0
    property string preferredBackend: "auto"

    // State Properties
    property var detectedBackends: []
    property string activeBackend: "wlsunset"
    property bool isLoaded: false

    // Live Color Temperature & Glow Bindings
    property int currentActiveTemp: {
        if (!root.nlActive) return root.dayTemp;
        if (root.scheduleMode === "manual") return root.nightTemp;
        if (root.scheduleMode === "schedule") {
            return root.isCustomScheduleActive() ? root.nightTemp : root.dayTemp;
        }
        if (root.scheduleMode === "sun") {
            return root.isSunScheduleActive() ? root.nightTemp : root.dayTemp;
        }
        return root.dayTemp;
    }
    property color currentGlowColor: root.kelvinToRGB(root.currentActiveTemp)

    // Calculated Solar Cycles
    property var sunTimes: root.calculateSunriseSunset(root.latitude, root.longitude)
    property string sunriseStr: root.formatTime(root.sunTimes.sunrise)
    property string sunsetStr: root.formatTime(root.sunTimes.sunset)

    // Check custom hourly schedule active state
    function isCustomScheduleActive() {
        let now = new Date();
        let hour = now.getHours() + now.getMinutes() / 60.0;
        let start = root.scheduleStartHour;
        let end = root.scheduleEndHour;
        if (start < end) {
            return hour >= start && hour <= end;
        } else { // Spans midnight (e.g. 20:00 to 06:00)
            return hour >= start || hour <= end;
        }
    }

    // Check calculated sun schedule active state
    function isSunScheduleActive() {
        let now = new Date();
        let hour = now.getHours() + now.getMinutes() / 60.0;
        let sunrise = root.sunTimes.sunrise;
        let sunset = root.sunTimes.sunset;
        if (sunset > sunrise) { // Normal day solar cycle
            return hour >= sunset || hour <= sunrise;
        } else {
            return false;
        }
    }

    // Mathematical Kelvin to RGB converter (Tanner Helland's algorithm)
    function kelvinToRGB(kelvin) {
        let temp = kelvin / 100;
        let r = 0, g = 0, b = 0;
        
        if (temp <= 66) {
            r = 255;
            g = temp;
            g = 99.4708025861 * Math.log(g) - 161.1195681661;
            if (temp <= 19) {
                b = 0;
            } else {
                b = temp - 10;
                b = 138.5177312231 * Math.log(b) - 305.0447927307;
            }
        } else {
            r = temp - 60;
            r = 329.698727446 * Math.pow(r, -0.1332047592);
            g = temp - 60;
            g = 288.1221695283 * Math.pow(g, -0.0755148492);
            b = 255;
        }
        
        r = Math.max(0, Math.min(255, Math.round(r)));
        g = Math.max(0, Math.min(255, Math.round(g)));
        b = Math.max(0, Math.min(255, Math.round(b)));
        
        return Qt.rgba(r / 255.0, g / 255.0, b / 255.0, 1.0);
    }

    // Temperature label helper
    function getTempLabel(temp) {
        if (temp < 1500) return "Candlelight Glow";
        if (temp < 2500) return "Warm Amber";
        if (temp < 3500) return "Sunset Warmth";
        if (temp < 4500) return "Soft Incandescent";
        if (temp < 5500) return "Halogen White";
        if (temp < 6500) return "D65 Daylight";
        if (temp < 8000) return "Overcast Sky";
        return "Arctic Blue";
    }

    // Sunrise/Sunset mathematical calculator
    function calculateSunriseSunset(lat, lon) {
        let latClamped = Math.max(-90.0, Math.min(90.0, lat));
        let lonClamped = Math.max(-180.0, Math.min(180.0, lon));
        
        let now = new Date();
        let start = new Date(now.getFullYear(), 0, 0);
        let diff = now - start;
        let oneDay = 1000 * 60 * 60 * 24;
        let dayOfYear = Math.floor(diff / oneDay);
        
        let timezoneOffsetHours = -now.getTimezoneOffset() / 60.0;
        
        let decl = 23.45 * Math.sin((2 * Math.PI / 365) * (284 + dayOfYear));
        let declRad = decl * Math.PI / 180;
        let latRad = latClamped * Math.PI / 180;
        
        let cosH = -Math.tan(latRad) * Math.tan(declRad);
        cosH = Math.max(-1.0, Math.min(1.0, cosH));
        
        let H = Math.acos(cosH) * 180 / Math.PI;
        let solarNoon = 12.0 - (lonClamped / 15.0);
        
        let sunriseUTC = solarNoon - (H / 15.0);
        let sunsetUTC = solarNoon + (H / 15.0);
        
        let sunriseLocal = (sunriseUTC + timezoneOffsetHours + 24) % 24;
        let sunsetLocal = (sunsetUTC + timezoneOffsetHours + 24) % 24;
        
        return {
            sunrise: sunriseLocal,
            sunset: sunsetLocal
        };
    }

    // Schedule Hour Formatting
    function formatScheduleHour(decimalHour) {
        let hour = Math.floor(decimalHour);
        let minVal = (decimalHour - hour) >= 0.5 ? "30" : "00";
        let ampm = hour >= 12 ? "PM" : "AM";
        let dispHour = hour % 12;
        if (dispHour === 0) dispHour = 12;
        return dispHour + ":" + minVal + " " + ampm;
    }

    // Solar Hour Formatting
    function formatTime(decimalHours) {
        let hours = Math.floor(decimalHours);
        let minutes = Math.floor((decimalHours - hours) * 60);
        let ampm = hours >= 12 ? "PM" : "AM";
        let dispHours = hours % 12;
        if (dispHours === 0) dispHours = 12;
        let dispMinutes = minutes < 10 ? "0" + minutes : minutes;
        return dispHours + ":" + dispMinutes + " " + ampm;
    }

    // Custom schedule duration text
    function getScheduleDurationString() {
        let start = root.scheduleStartHour;
        let end = root.scheduleEndHour;
        let duration = 0;
        if (start < end) {
            duration = end - start;
        } else {
            duration = (24.0 - start) + end;
        }
        
        let hours = Math.floor(duration);
        let minutes = (duration - hours) * 60;
        
        if (minutes > 0) {
            return hours + " hours, 30 minutes (" + root.formatScheduleHour(start) + " to " + root.formatScheduleHour(end) + ")";
        } else {
            return hours + " hours (" + root.formatScheduleHour(start) + " to " + root.formatScheduleHour(end) + ")";
        }
    }

    // Probes for installed display backends
    Process {
        id: backendProber
        command: ["sh", "-c", "for cmd in gammastep wlsunset hyprshade redshift; do which $cmd >/dev/null 2>&1 && echo $cmd; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let list = text.trim().split("\n").filter(x => x !== "")
                root.detectedBackends = list
                root.initialize()
            }
        }
    }

    // Geolocation detection process via IP API
    Process {
        id: geolocator
        command: ["curl", "-s", "https://ipinfo.io/loc"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parts = text.trim().split(",")
                    if (parts.length === 2) {
                        root.latitude = parseFloat(parts[0])
                        root.longitude = parseFloat(parts[1])
                        root.updateNl()
                    }
                } catch (e) {
                    console.log("Error during geolocation lookup: " + e)
                }
            }
        }
    }

    // Load persisted settings
    Process {
        id: configLoader
        command: ["sh", "-c", "cat ~/.config/quickshell/nightlight_config.json 2>/dev/null || echo '{\"nlActive\":false,\"scheduleMode\":\"manual\",\"dayTemp\":6500,\"nightTemp\":3500,\"latitude\":49.7540,\"longitude\":18.1306,\"scheduleStartHour\":20.0,\"scheduleEndHour\":6.0,\"preferredBackend\":\"auto\"}'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let config = JSON.parse(text)
                    root.nlActive = config.nlActive ?? false
                    root.scheduleMode = config.scheduleMode ?? "manual"
                    root.dayTemp = config.dayTemp ?? 6500
                    root.nightTemp = config.nightTemp ?? 3500
                    root.latitude = config.latitude ?? 49.7540
                    root.longitude = config.longitude ?? 18.1306
                    root.scheduleStartHour = config.scheduleStartHour ?? 20.0
                    root.scheduleEndHour = config.scheduleEndHour ?? 6.0
                    root.preferredBackend = config.preferredBackend ?? "auto"
                    
                    root.isLoaded = true
                    root.initialize()
                } catch (e) {
                    console.log("Error parsing nightlight_config.json: " + e)
                }
            }
        }
    }

    // Save configurations
    function saveConfig() {
        if (!root.isLoaded) return;
        let json = JSON.stringify({
            nlActive: root.nlActive,
            scheduleMode: root.scheduleMode,
            dayTemp: root.dayTemp,
            nightTemp: root.nightTemp,
            latitude: root.latitude,
            longitude: root.longitude,
            scheduleStartHour: root.scheduleStartHour,
            scheduleEndHour: root.scheduleEndHour,
            preferredBackend: root.preferredBackend
        })
        root.runAction(["sh", "-c", "mkdir -p ~/.config/quickshell && echo '" + json + "' > ~/.config/quickshell/nightlight_config.json"])
    }

    // Auto select optimal display backend
    function autoSelectBackend() {
        if (!root.isLoaded) return;
        
        if (root.preferredBackend !== "auto") {
            root.activeBackend = root.preferredBackend
            return
        }
        
        let list = root.detectedBackends
        if (list.indexOf("gammastep") !== -1) {
            root.activeBackend = "gammastep"
        } else if (list.indexOf("wlsunset") !== -1) {
            root.activeBackend = "wlsunset"
        } else if (list.indexOf("redshift") !== -1) {
            root.activeBackend = "redshift"
        } else if (list.indexOf("hyprshade") !== -1) {
            root.activeBackend = "hyprshade"
        } else {
            root.activeBackend = "wlsunset"
        }
    }

    // Initialize state when probers and loaders finish
    function initialize() {
        if (root.isLoaded && root.detectedBackends.length > 0) {
            root.autoSelectBackend()
            root.updateNl()
        }
    }

    // Set Backend Processes
    Process {
        id: nlSetter
    }

    Process {
        id: nlAction
        stdout: StdioCollector {
            onStreamFinished: {
                // Settings saved successfully
            }
        }
    }

    function runAction(cmd) {
        nlAction.running = false
        nlAction.command = cmd
        nlAction.running = true
    }

    property bool nlChangePending: false

    Timer {
        id: nlThrottleTimer
        interval: 150
        running: false
        repeat: false
        onTriggered: {
            if (nlChangePending) {
                realUpdateNl()
                nlChangePending = false
            }
        }
    }

    // Periodic schedule checker
    Timer {
        id: scheduleCheckerTimer
        interval: 30000
        running: root.nlActive && (root.scheduleMode === "schedule" || root.scheduleMode === "sun")
        repeat: true
        onTriggered: {
            root.updateNl()
        }
    }

    function updateNl() {
        nlChangePending = true
        if (!nlThrottleTimer.running) {
            nlThrottleTimer.start()
        }
    }

    // Real update launcher
    function realUpdateNl() {
        if (!root.isLoaded) return;
        
        let filterShouldBeActive = false
        if (root.nlActive) {
            if (root.scheduleMode === "manual") {
                filterShouldBeActive = true
            } else if (root.scheduleMode === "sun") {
                filterShouldBeActive = true // Let wlsunset/gammastep handle solar cycles natively
            } else if (root.scheduleMode === "schedule") {
                filterShouldBeActive = root.isCustomScheduleActive()
            }
        }

        let cmd = "pkill wlsunset; pkill gammastep; pkill redshift; which hyprshade >/dev/null 2>&1 && hyprshade off"

        if (filterShouldBeActive) {
            if (root.activeBackend === "wlsunset") {
                if (root.scheduleMode === "sun") {
                    cmd += "; setsid wlsunset -t " + root.nightTemp + " -T " + root.dayTemp + " -l " + root.latitude + " -L " + root.longitude + " >/dev/null 2>&1 &"
                } else {
                    cmd += "; setsid wlsunset -t " + root.nightTemp + " -T " + root.dayTemp + " >/dev/null 2>&1 &"
                }
            } else if (root.activeBackend === "gammastep") {
                if (root.scheduleMode === "sun") {
                    cmd += "; setsid gammastep -c /dev/null -l " + root.latitude + ":" + root.longitude + " -t " + root.dayTemp + ":" + root.nightTemp + " >/dev/null 2>&1 &"
                } else if (root.scheduleMode === "schedule" || root.scheduleMode === "manual") {
                    cmd += "; setsid gammastep -c /dev/null -O " + root.nightTemp + " >/dev/null 2>&1 &"
                }
            } else if (root.activeBackend === "redshift") {
                if (root.scheduleMode === "sun") {
                    cmd += "; setsid redshift -c /dev/null -l " + root.latitude + ":" + root.longitude + " -t " + root.dayTemp + ":" + root.nightTemp + " >/dev/null 2>&1 &"
                } else if (root.scheduleMode === "schedule" || root.scheduleMode === "manual") {
                    cmd += "; setsid redshift -c /dev/null -O " + root.nightTemp + " >/dev/null 2>&1 &"
                }
            } else if (root.activeBackend === "hyprshade") {
                cmd += "; setsid hyprshade on blue-light-filter >/dev/null 2>&1 &"
            }
        } else {
            if (root.activeBackend === "gammastep") {
                cmd += "; gammastep -c /dev/null -x >/dev/null 2>&1"
            } else if (root.activeBackend === "redshift") {
                cmd += "; redshift -c /dev/null -x >/dev/null 2>&1"
            }
        }

        nlSetter.running = false
        nlSetter.command = ["sh", "-c", cmd]
        nlSetter.running = true

        root.saveConfig()
    }

    // Backend selection label helpers
    function getBackendStatusLabel(backend) {
        if (backend === "auto") return "Recommended";
        let isInstalled = root.detectedBackends.indexOf(backend) !== -1;
        return isInstalled ? "Installed" : "Missing";
    }

    function getBackendStatusColor(backend) {
        if (backend === "auto") return Theme.red;
        let isInstalled = root.detectedBackends.indexOf(backend) !== -1;
        return isInstalled ? Theme.green : Theme.fgDark;
    }

    // Layout Structure
    Flickable {
        id: nlFlickable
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
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            spacing: 24

            // Header Section
            ColumnLayout {
                spacing: 8
                Text { text: "Night Light Manager"; font.pixelSize: 18; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                Text { text: "High-fidelity display color temperature and blue light regulator."; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }
            }

            // Live Color Temperature Glow Ring
            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 200
                height: 200

                // Pulsating outer aura
                Rectangle {
                    id: glowOuter
                    anchors.centerIn: parent
                    width: 160
                    height: 160
                    radius: 80
                    color: root.currentGlowColor
                    opacity: root.nlActive ? 0.25 : 0.08

                    SequentialAnimation on scale {
                        loops: Animation.Infinite
                        running: root.nlActive
                        NumberAnimation { to: 1.15; duration: 2500; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 1.0; duration: 2500; easing.type: Easing.InOutSine }
                    }
                }

                // Secondary subtle border pulse ring
                Rectangle {
                    anchors.centerIn: parent
                    width: 140
                    height: 140
                    radius: 70
                    color: "transparent"
                    border.color: root.currentGlowColor
                    border.width: 2
                    opacity: root.nlActive ? 0.4 : 0.15

                    SequentialAnimation on scale {
                        loops: Animation.Infinite
                        running: root.nlActive
                        NumberAnimation { to: 1.08; duration: 2500; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0.95; duration: 2500; easing.type: Easing.InOutSine }
                    }
                }

                // Central display dome
                Rectangle {
                    anchors.centerIn: parent
                    width: 120
                    height: 120
                    radius: 60
                    color: Theme.bgSecondary
                    border.color: Theme.border
                    border.width: 1

                    // Top gloss overlay
                    Rectangle {
                        anchors.fill: parent
                        radius: 60
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1,1,1,0.03) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 2

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "󰖔"
                            font.pixelSize: 26
                            color: root.currentGlowColor
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.currentActiveTemp + "K"
                            font.pixelSize: 15
                            font.bold: true
                            color: Theme.fg;
                            font.family: Theme.fontFamily
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.getTempLabel(root.currentActiveTemp)
                            font.pixelSize: 9
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // Main Activation Toggle
            Rectangle {
                Layout.fillWidth: true
                height: 70
                radius: 12
                color: root.nlActive ? Theme.redBg : Theme.bgTertiary
                border.color: root.nlActive ? Theme.red : Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 20
                    spacing: 16

                    Text {
                        text: "󰖔"
                        font.pixelSize: 24
                        color: root.nlActive ? Theme.red : Theme.fgMuted
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Text { text: "Blue Light Regulator"; font.pixelSize: 13; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                        Text { text: root.nlActive ? "Active & Calibrating Display Color Temp" : "Disabled"; font.pixelSize: 11; color: Theme.fgMuted; font.family: Theme.fontFamily }
                    }

                    Rectangle {
                        width: 50; height: 26; radius: 13
                        color: root.nlActive ? Theme.red : Theme.bg
                        border.color: Theme.border
                        
                        Rectangle {
                            x: root.nlActive ? 26 : 2
                            anchors.verticalCenter: parent.verticalCenter
                            width: 22; height: 22; radius: 11
                            color: "white"
                            Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                        }

                        TapHandler {
                            onTapped: {
                                root.nlActive = !root.nlActive
                                root.updateNl()
                            }
                        }
                    }
                }
            }

            // Filter Schedule Mode Select Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Filter Schedule Mode"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 86
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    { id: "manual", label: "Always On", desc: "Filter active 24/7" },
                                    { id: "sun", label: "Sunrise/Sunset", desc: "Follow solar cycle" },
                                    { id: "schedule", label: "Custom Schedule", desc: "Hourly activation" }
                                ]
                                
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: 50
                                    radius: 8
                                    color: root.scheduleMode === modelData.id ? Theme.redBg : Theme.bgSecondary
                                    border.color: root.scheduleMode === modelData.id ? Theme.red : Theme.border
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 2
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData.label
                                            font.pixelSize: 11
                                            font.bold: root.scheduleMode === modelData.id
                                            color: root.scheduleMode === modelData.id ? Theme.fg : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData.desc
                                            font.pixelSize: 8
                                            color: Theme.fgDark
                                            font.family: Theme.fontFamily
                                        }
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.scheduleMode = modelData.id
                                            root.updateNl()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Custom Coordinates Editor (For Sunrise/Sunset Mode)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: root.scheduleMode === "sun"

                Text {
                    text: "Astronomical Coordinates Lookup"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 140
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            // Latitude Text Field
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text { text: "Latitude"; font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1
                                    
                                    TextInput {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: root.latitude.toString()
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        
                                        onTextEdited: {
                                            let parsed = parseFloat(text)
                                            if (!isNaN(parsed)) {
                                                root.latitude = parsed
                                                root.updateNl()
                                            }
                                        }
                                    }
                                }
                            }

                            // Longitude Text Field
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text { text: "Longitude"; font.pixelSize: 11; font.bold: true; color: Theme.fgMuted; font.family: Theme.fontFamily }
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 36
                                    radius: 6
                                    color: Theme.bgSecondary
                                    border.color: Theme.border
                                    border.width: 1
                                    
                                    TextInput {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        verticalAlignment: TextInput.AlignVCenter
                                        text: root.longitude.toString()
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 12
                                        
                                        onTextEdited: {
                                            let parsed = parseFloat(text)
                                            if (!isNaN(parsed)) {
                                                root.longitude = parsed
                                                root.updateNl()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Geolocation and calculated sunrise/sunset details
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 12

                            // Auto-detect button
                            Rectangle {
                                height: 36
                                radius: 6
                                color: geolocator.running ? Theme.bgSecondary : Theme.redBg
                                border.color: geolocator.running ? Theme.border : Theme.red
                                border.width: 1
                                implicitWidth: 160

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Text { text: geolocator.running ? "󱑎" : "󰃤"; color: Theme.red; font.pixelSize: 13 }
                                    Text {
                                        text: geolocator.running ? "Locating..." : "Auto-Detect Coordinates"
                                        font.pixelSize: 10
                                        font.bold: true
                                        color: Theme.fg
                                        font.family: Theme.fontFamily
                                    }
                                }

                                TapHandler {
                                    enabled: !geolocator.running
                                    onTapped: {
                                        geolocator.running = false
                                        geolocator.running = true
                                    }
                                }
                            }

                            Item { Layout.fillWidth: true }

                            ColumnLayout {
                                spacing: 2
                                RowLayout {
                                    spacing: 4
                                    Text { text: "🌅"; font.pixelSize: 11 }
                                    Text { text: "Sunrise: " + root.sunriseStr; font.pixelSize: 10; color: Theme.fg; font.family: Theme.fontFamily }
                                }
                                RowLayout {
                                    spacing: 4
                                    Text { text: "🌇"; font.pixelSize: 11 }
                                    Text { text: "Sunset: " + root.sunsetStr; font.pixelSize: 10; color: Theme.fg; font.family: Theme.fontFamily }
                                }
                            }
                        }
                    }
                }
            }

            // Custom Schedule Hour Sliders Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                visible: root.scheduleMode === "schedule"

                Text {
                    text: "Hourly Active Schedule"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 180
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        // Start Hour
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Activation Start Time"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.formatScheduleHour(root.scheduleStartHour); font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0.0
                                to: 23.5
                                value: root.scheduleStartHour
                                onMoved: (val) => {
                                    root.scheduleStartHour = Math.round(val * 2) / 2
                                    root.updateNl()
                                }
                            }
                        }

                        // End Hour
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Deactivation End Time"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.formatScheduleHour(root.scheduleEndHour); font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 0.0
                                to: 23.5
                                value: root.scheduleEndHour
                                onMoved: (val) => {
                                    root.scheduleEndHour = Math.round(val * 2) / 2
                                    root.updateNl()
                                }
                            }
                        }
                        
                        // Duration Info
                        Text {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignHCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: "Active for " + root.getScheduleDurationString()
                            font.pixelSize: 11
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // High-Fidelity Transition Curves Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "High-Fidelity Transition Curves"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 180
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 16

                        // Daytime Temperature
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Daytime Temperature"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.dayTemp + "K"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 4500
                                to: 8000
                                value: root.dayTemp
                                onMoved: (val) => {
                                    root.dayTemp = Math.round(val / 100) * 100
                                    root.updateNl()
                                }
                            }
                        }

                        // Nighttime Temperature
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Nighttime Temperature"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Item { Layout.fillWidth: true }
                                Text { text: root.nightTemp + "K"; font.pixelSize: 11; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                            }
                            Slider {
                                Layout.fillWidth: true
                                from: 1000
                                to: 4500
                                value: root.nightTemp
                                onMoved: (val) => {
                                    root.nightTemp = Math.round(val / 100) * 100
                                    root.updateNl()
                                }
                            }
                        }
                    }
                }
            }

            // Display Control Backend Selection Card
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "Display Control Backend"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 130
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: Theme.border
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 16
                        spacing: 12

                        RowLayout {
                            Layout.fillWidth: true
                            ColumnLayout {
                                spacing: 2
                                Text { text: "Display Controller Backend"; font.pixelSize: 12; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                                Text { text: "Choose which display regulator manages screen temp"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.activeBackend.toUpperCase() + " (Active)"
                                font.pixelSize: 10
                                font.bold: true
                                color: Theme.green
                                font.family: Theme.fontFamily
                            }
                        }

                        // Selection pill row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: ["auto", "wlsunset", "gammastep", "redshift", "hyprshade"]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    height: 38
                                    radius: 6
                                    color: root.preferredBackend === modelData ? Theme.redBg : Theme.bgSecondary
                                    border.color: root.preferredBackend === modelData ? Theme.red : Theme.border
                                    border.width: 1

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: 2
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: modelData === "auto" ? "Auto-Select" : modelData
                                            font.pixelSize: 10
                                            font.bold: root.preferredBackend === modelData
                                            color: root.preferredBackend === modelData ? Theme.fg : Theme.fgMuted
                                            font.family: Theme.fontFamily
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: root.getBackendStatusLabel(modelData)
                                            font.pixelSize: 8
                                            color: root.getBackendStatusColor(modelData)
                                            font.family: Theme.fontFamily
                                        }
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.preferredBackend = modelData
                                            root.autoSelectBackend()
                                            root.updateNl()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item { height: 20 }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics
    Scrollbar {
        target: nlFlickable
        topMargin: 80
    }
}
