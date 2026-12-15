import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    // ── State ──
    property bool dndEnabled: ShellState.dndEnabled
    property bool soundEnabled: true
    property bool makoAvailable: false
    property bool nativeServerAvailable: (NotificationService.server && NotificationService.server.trackedNotifications) ? true : false

    // Notification count from Quickshell native server
    readonly property int notificationCount: {
        if (nativeServerAvailable && NotificationService.server.trackedNotifications.values)
            return NotificationService.server.trackedNotifications.values.length
        return makoModel.count
    }

    // Mako fallback model (only populated if native server has nothing and makoctl exists)
    ListModel { id: makoModel }

    // ── Component.onCompleted: Load persisted state ──
    Component.onCompleted: {
        loadDndState.running = true
        loadSoundState.running = true
        checkMako.running = true
    }

    // ────────────────────────────────────────────────────
    // PERSISTENCE: DND state file
    // ────────────────────────────────────────────────────
    Process {
        id: loadDndState
        command: ["sh", "-c", "cat ~/.config/quickshell/dnd_enabled 2>/dev/null || echo 'false'"]
        stdout: StdioCollector {
            onStreamFinished: {
                let val = text.trim()
                root.dndEnabled = (val === "true")
                ShellState.dndEnabled = root.dndEnabled
            }
        }
    }

    Process {
        id: saveDndState
        stdout: StdioCollector { onStreamFinished: {} }
    }

    function persistDnd(enabled) {
        saveDndState.running = false
        saveDndState.command = ["sh", "-c", "echo '" + (enabled ? "true" : "false") + "' > ~/.config/quickshell/dnd_enabled"]
        saveDndState.running = true
    }

    // ────────────────────────────────────────────────────
    // PERSISTENCE: Sound state (notif_config.json)
    // ────────────────────────────────────────────────────
    Process {
        id: loadSoundState
        command: ["sh", "-c", "cat ~/.config/quickshell/notif_config.json 2>/dev/null || echo '{\"sound_enabled\":true}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(text.trim())
                    root.soundEnabled = data.sound_enabled !== false
                } catch (e) {
                    root.soundEnabled = true
                }
            }
        }
    }

    Process {
        id: saveSoundState
        stdout: StdioCollector { onStreamFinished: {} }
    }

    function persistSound(enabled) {
        saveSoundState.running = false
        saveSoundState.command = ["sh", "-c", "echo '{\"sound_enabled\":" + (enabled ? "true" : "false") + "}' > ~/.config/quickshell/notif_config.json"]
        saveSoundState.running = true
    }

    // ────────────────────────────────────────────────────
    // MAKO: Check availability & fetch history fallback
    // ────────────────────────────────────────────────────
    Process {
        id: checkMako
        command: ["sh", "-c", "command -v makoctl >/dev/null 2>&1 && echo 'yes' || echo 'no'"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.makoAvailable = (text.trim() === "yes")
                // If native server has no tracked notifications, try mako as fallback
                if (root.makoAvailable && !root.nativeServerAvailable) {
                    fetchMakoHistory.running = true
                }
            }
        }
    }

    Process {
        id: fetchMakoHistory
        command: ["sh", "-c", "makoctl history 2>/dev/null || echo '{\"data\":[]}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                makoModel.clear()
                try {
                    let data = JSON.parse(text.trim())
                    let items = data.data || []
                    // Mako history is an array of arrays
                    if (items.length > 0 && Array.isArray(items[0])) {
                        items = items[0]
                    }
                    for (let i = 0; i < items.length && i < 50; i++) {
                        let n = items[i]
                        let appName = ""
                        let summary = ""
                        let body = ""
                        let ts = ""
                        if (n["app-name"] && n["app-name"].data) appName = n["app-name"].data
                        else if (typeof n["app-name"] === "string") appName = n["app-name"]
                        if (n.summary && n.summary.data) summary = n.summary.data
                        else if (typeof n.summary === "string") summary = n.summary
                        if (n.body && n.body.data) body = n.body.data
                        else if (typeof n.body === "string") body = n.body
                        if (n.time) {
                            let d = new Date(n.time.data ? parseInt(n.time.data) / 1000 : parseInt(n.time) / 1000)
                            ts = d.toLocaleTimeString([], {hour: '2-digit', minute: '2-digit'})
                        }
                        makoModel.append({
                            appName: appName || "Unknown",
                            summary: summary || "No title",
                            body: body.length > 80 ? body.substring(0, 80) + "…" : (body || ""),
                            timestamp: ts
                        })
                    }
                } catch (e) {
                    console.log("Error parsing makoctl history:", e)
                }
            }
        }
    }

    Process {
        id: makoAction
        stdout: StdioCollector {
            onStreamFinished: {
                // Refresh history after action
                if (root.makoAvailable && !root.nativeServerAvailable) {
                    fetchMakoHistory.running = false
                    fetchMakoHistory.running = true
                }
            }
        }
    }

    // Periodic refresh
    Timer {
        id: refreshTimer
        interval: 5000
        running: true
        repeat: true
        onTriggered: {
            if (root.makoAvailable && !root.nativeServerAvailable) {
                fetchMakoHistory.running = false
                fetchMakoHistory.running = true
            }
        }
    }

    // ────────────────────────────────────────────────────
    // ACTIONS
    // ────────────────────────────────────────────────────
    function toggleDnd() {
        root.dndEnabled = !root.dndEnabled
        ShellState.dndEnabled = root.dndEnabled
        persistDnd(root.dndEnabled)
    }

    function toggleSound() {
        root.soundEnabled = !root.soundEnabled
        persistSound(root.soundEnabled)
    }

    function clearAllNotifications() {
        // Native server: dismiss all tracked
        if (root.nativeServerAvailable) {
            let list = NotificationService.server.trackedNotifications.values
            let items = []
            for (let i = 0; i < list.length; i++) {
                items.push(list[i])
            }
            for (let j = 0; j < items.length; j++) {
                if (items[j]) items[j].dismiss()
            }
        }
        // Mako fallback
        if (root.makoAvailable) {
            makoAction.running = false
            makoAction.command = ["makoctl", "dismiss", "--all"]
            makoAction.running = true
        }
        makoModel.clear()
    }

    function dismissNativeNotification(notification) {
        if (notification) notification.dismiss()
    }

    function removeMakoItem(index) {
        makoModel.remove(index)
    }

    // ════════════════════════════════════════════════════
    // UI
    // ════════════════════════════════════════════════════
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

            // ── Title Row with Notification Count Badge ──
            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "Notifications"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                // Count badge
                Rectangle {
                    visible: root.notificationCount > 0
                    width: Math.max(22, badgeText.implicitWidth + 10)
                    height: 22
                    radius: 11
                    color: Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    Text {
                        id: badgeText
                        anchors.centerIn: parent
                        text: root.notificationCount.toString()
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }
                }

                Item { Layout.fillWidth: true }

                // DND indicator pill
                Rectangle {
                    visible: root.dndEnabled
                    height: 22
                    implicitWidth: dndPillRow.implicitWidth + 14
                    radius: 11
                    color: Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    Row {
                        id: dndPillRow
                        anchors.centerIn: parent
                        spacing: 4
                        Text { text: "󰂛"; font.pixelSize: 11; color: Theme.red; font.family: Theme.fontFamily }
                        Text { text: "DND Active"; font.pixelSize: 9; font.bold: true; color: Theme.red; font.family: Theme.fontFamily }
                    }
                }
            }

            // ── SECTION: Quick Controls ──
            Text {
                text: "QUICK CONTROLS"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            // Do Not Disturb Toggle
            PrivacyToggle {
                title: "Do Not Disturb"
                statusText: root.dndEnabled ? "ALL NOTIFICATIONS SILENCED" : "NOTIFICATIONS ENABLED"
                active: root.dndEnabled
                icon: root.dndEnabled ? "󰂛" : "󰂚"
                onToggled: root.toggleDnd()
            }

            // Notification Sound Toggle
            PrivacyToggle {
                title: "Notification Sounds"
                statusText: root.soundEnabled ? "SOUND ON" : "SOUND MUTED"
                active: root.soundEnabled
                icon: root.soundEnabled ? "󰕾" : "󰖁"
                onToggled: root.toggleSound()
            }

            // ── SECTION: Notification History ──
            Item { height: 4 }

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                Text {
                    text: "NOTIFICATION HISTORY"
                    font.pixelSize: 12
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }

                Item { Layout.fillWidth: true }

                // Refresh Button
                Rectangle {
                    height: 26
                    width: 26
                    radius: 13
                    color: refreshHover.hovered ? Theme.bgSecondary : "transparent"
                    border.color: refreshHover.hovered ? Theme.border : "transparent"
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.pixelSize: 14
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    HoverHandler { id: refreshHover }
                    TapHandler {
                        onTapped: {
                            if (root.makoAvailable && !root.nativeServerAvailable) {
                                fetchMakoHistory.running = false
                                fetchMakoHistory.running = true
                            }
                        }
                    }
                }

                // Clear All Button
                Rectangle {
                    height: 26
                    implicitWidth: clearRow.implicitWidth + 16
                    radius: 6
                    color: clearAllHover.hovered ? Theme.redBg : Theme.bgTertiary
                    border.color: clearAllHover.hovered ? Theme.red : Theme.border
                    border.width: 1
                    opacity: root.notificationCount > 0 ? 1.0 : 0.4

                    Row {
                        id: clearRow
                        anchors.centerIn: parent
                        spacing: 4

                        Text { text: "󰎟"; font.pixelSize: 11; color: clearAllHover.hovered ? Theme.red : Theme.fgMuted; font.family: Theme.fontFamily }
                        Text { text: "Clear All"; font.pixelSize: 10; font.bold: true; color: clearAllHover.hovered ? Theme.fg : Theme.fgMuted; font.family: Theme.fontFamily }
                    }

                    HoverHandler { id: clearAllHover }
                    TapHandler {
                        enabled: root.notificationCount > 0
                        onTapped: root.clearAllNotifications()
                    }
                }
            }

            // ── Native Server Notification List ──
            Repeater {
                id: nativeRepeater
                model: root.nativeServerAvailable ? NotificationService.server.trackedNotifications : undefined

                delegate: Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: nativeCardCol.implicitHeight + 20
                    radius: 10
                    color: nativeCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: nativeCardHover.hovered ? Theme.red : Theme.border
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on border.color { ColorAnimation { duration: 100 } }

                    HoverHandler { id: nativeCardHover }

                    ColumnLayout {
                        id: nativeCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 6
                                color: Theme.redBg

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰂚"
                                    font.pixelSize: 14
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }
                            }

                            Text {
                                text: (modelData.appName || "Notification").toUpperCase()
                                font.pixelSize: 9
                                font.bold: true
                                color: Theme.red
                                font.family: Theme.fontFamily
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            // Delete button
                            Rectangle {
                                width: 22
                                height: 22
                                radius: 4
                                color: nativeDelHover.hovered ? Theme.redBg : "transparent"
                                border.color: nativeDelHover.hovered ? Theme.red : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.pixelSize: 11
                                    color: nativeDelHover.hovered ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                HoverHandler { id: nativeDelHover }
                                TapHandler {
                                    onTapped: root.dismissNativeNotification(modelData)
                                }
                            }
                        }

                        Text {
                            text: modelData.summary || ""
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }

                        Text {
                            text: modelData.body || ""
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            visible: (modelData.body || "") !== ""
                        }
                    }
                }
            }

            // ── Mako Fallback Notification List ──
            Repeater {
                model: (!root.nativeServerAvailable && root.makoAvailable) ? makoModel : undefined

                delegate: Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: makoCardCol.implicitHeight + 20
                    radius: 10
                    color: makoCardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary
                    border.color: makoCardHover.hovered ? Theme.red : Theme.border
                    border.width: 1

                    Behavior on color { ColorAnimation { duration: 100 } }
                    Behavior on border.color { ColorAnimation { duration: 100 } }

                    HoverHandler { id: makoCardHover }

                    ColumnLayout {
                        id: makoCardCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 10
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                width: 28
                                height: 28
                                radius: 6
                                color: Theme.redBg

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰂚"
                                    font.pixelSize: 14
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: model.appName.toUpperCase()
                                    font.pixelSize: 9
                                    font.bold: true
                                    color: Theme.red
                                    font.family: Theme.fontFamily
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: model.timestamp
                                    font.pixelSize: 8
                                    color: Theme.fgDark
                                    font.family: Theme.fontFamily
                                    visible: model.timestamp !== ""
                                }
                            }

                            // Delete button
                            Rectangle {
                                width: 22
                                height: 22
                                radius: 4
                                color: makoDelHover.hovered ? Theme.redBg : "transparent"
                                border.color: makoDelHover.hovered ? Theme.red : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.pixelSize: 11
                                    color: makoDelHover.hovered ? Theme.red : Theme.fgMuted
                                    font.family: Theme.fontFamily
                                }

                                HoverHandler { id: makoDelHover }
                                TapHandler {
                                    onTapped: root.removeMakoItem(model.index)
                                }
                            }
                        }

                        Text {
                            text: model.summary
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }

                        Text {
                            text: model.body
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            visible: model.body !== ""
                        }
                    }
                }
            }

            // ── Empty State ──
            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.notificationCount === 0 && (root.nativeServerAvailable || root.makoAvailable)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "󰂛"
                        font.pixelSize: 28
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Text {
                        text: "No notifications"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Text {
                        text: "You're all caught up"
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }

            // ── No daemon fallback ──
            Rectangle {
                Layout.fillWidth: true
                height: 100
                radius: 12
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: !root.nativeServerAvailable && !root.makoAvailable

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 12

                    Rectangle {
                        width: 40
                        height: 40
                        radius: 20
                        color: Theme.bgSecondary

                        Text {
                            anchors.centerIn: parent
                            text: "󰀦"
                            font.pixelSize: 20
                            color: Theme.yellow
                            font.family: Theme.fontFamily
                        }
                    }

                    ColumnLayout {
                        spacing: 2

                        Text {
                            text: "No supported notification daemon detected"
                            font.pixelSize: 11
                            font.bold: true
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }
                        Text {
                            text: "Install mako for notification management."
                            font.pixelSize: 10
                            color: Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                        Text {
                            text: "pacman -S mako"
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }
                }
            }

            // ── SECTION: Daemon Info ──
            Item { height: 4 }

            Text {
                text: "DAEMON STATUS"
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: daemonInfoCol.implicitHeight + 24
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1

                ColumnLayout {
                    id: daemonInfoCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    spacing: 8

                    // Native server row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: root.nativeServerAvailable ? Theme.green : Theme.fgDark
                        }

                        Text {
                            text: "Quickshell Notification Server"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }

                        Text {
                            text: root.nativeServerAvailable ? "Active" : "Unavailable"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.nativeServerAvailable ? Theme.green : Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }

                    // Mako row
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Rectangle {
                            width: 8
                            height: 8
                            radius: 4
                            color: root.makoAvailable ? Theme.green : Theme.fgDark
                        }

                        Text {
                            text: "mako (makoctl)"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }

                        Text {
                            text: root.makoAvailable ? "Installed" : "Not Found"
                            font.pixelSize: 10
                            font.bold: true
                            color: root.makoAvailable ? Theme.green : Theme.fgDark
                            font.family: Theme.fontFamily
                        }
                    }

                    // DND config path
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰈔"
                            font.pixelSize: 12
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "DND config: ~/.config/quickshell/dnd_enabled"
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }
                    }

                    // Sound config path
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰈔"
                            font.pixelSize: 12
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                        }

                        Text {
                            text: "Sound config: ~/.config/quickshell/notif_config.json"
                            font.pixelSize: 9
                            color: Theme.fgDark
                            font.family: Theme.fontFamily
                            Layout.fillWidth: true
                        }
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
