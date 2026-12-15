import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../Modules"
import "../Services"

PanelWindow {
    id: launcherWindow

    anchors {
        left: true
        right: true
        top: true
        bottom: true
    }

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "quickshell-launcher"

    visible: ShellState.launcherVisible
    focusable: visible
    color: Qt.rgba(0, 0, 0, 0.52)

    property var allItems: []
    property var clipItems: []
    property var filteredItems: []
    property int selectedIndex: 0
    property string activeTab: "all" // "all" | "app" | "window" | "action"

    readonly property var modeTabs: [
        { id: "all",      label: "All",      prefix: "" },
        { id: "app",      label: "Apps",     prefix: "" },
        { id: "window",   label: "Windows",  prefix: "" },
        { id: "action",   label: "Power",    prefix: "" },
        { id: "calc",     label: "= Calc",   prefix: "= " },
        { id: "settings", label: ": Settings", prefix: ": " },
        { id: "clip",     label: "@ Clip",   prefix: "@ " },
        { id: "theme",    label: "Theme",    prefix: "theme " },
        { id: "cmd",      label: "> Run",    prefix: "> " }
    ]

    Shortcut {
        sequence: "Meta+Q"
        context: Qt.ApplicationShortcut
        onActivated: ShellState.launcherVisible = false
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: ShellState.launcherVisible = false
    }

    onVisibleChanged: {
        if (visible) {
            searchInput.text = ""
            activeTab = "all"
            selectedIndex = 0
            queryAll()
            searchInput.forceActiveFocus()
            cardPopIn.restart()
        }
    }

    function queryAll() {
        allItems = []
        filteredItems = []
        appIndexerProcess.running = false
        appIndexerProcess.running = true
        windowQueryProcess.running = false
        windowQueryProcess.running = true
        clipQueryProcess.running = false
        clipQueryProcess.running = true
    }

    Process { id: launchProcess }

    function luaEscape(s) {
        return s.replace(/\\/g, "\\\\").replace(/"/g, '\\"')
    }

    function launchExec(execStr) {
        launchProcess.running = false
        launchProcess.command = ["hyprctl", "dispatch", 'hl.dsp.exec_cmd("' + luaEscape(execStr) + '")']
        launchProcess.running = true
    }

    function launchDispatch(luaCall) {
        launchProcess.running = false
        launchProcess.command = ["hyprctl", "dispatch", luaCall]
        launchProcess.running = true
    }

    function addSystemActions() {
        var actions = [
            { "name": "Lock Screen",      "exec": "hyprlock",             "icon": "system-lock-screen", "type": "action", "detail": "Lock the current session" },
            { "name": "Suspend / Sleep",  "exec": "systemctl suspend",    "icon": "system-suspend",     "type": "action", "detail": "Suspend system to RAM" },
            { "name": "Hibernate System", "exec": "systemctl hibernate",  "icon": "system-hibernate",   "type": "action", "detail": "Save session to disk and power off" },
            { "name": "Reboot System",    "exec": "systemctl reboot",     "icon": "system-reboot",      "type": "action", "detail": "Restart the computer" },
            { "name": "Power Off",        "exec": "systemctl poweroff",   "icon": "system-shutdown",    "type": "action", "detail": "Shut down the computer" },
            { "name": "Exit Hyprland",    "exec": "hl.dsp.exit()",        "viaDispatch": true, "icon": "system-log-out", "type": "action", "detail": "Exit graphical session" }
        ]
        for (var i = 0; i < actions.length; i++) allItems.push(actions[i])
        filterResults()
    }

    Process {
        id: appIndexerProcess
        command: ["/home/sekkei/.config/quickshell/scripts/launcher_indexer.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text)
                    for (var i = 0; i < parsed.length; i++) {
                        var item = parsed[i]
                        item.type = "app"
                        item.detail = item.comment ? item.comment : "Application"
                        allItems.push(item)
                    }
                } catch (e) {}
                filterResults()
            }
        }
    }

    Process {
        id: windowQueryProcess
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var parsed = JSON.parse(text)
                    for (var i = 0; i < parsed.length; i++) {
                        var win = parsed[i]
                        if (!win.title) continue
                        allItems.push({
                            "name": win.title,
                            "exec": 'hl.dsp.focus({ window = "address:' + win.address + '" })',
                            "viaDispatch": true,
                            "icon": win.class ? win.class.toLowerCase() : "application-x-executable",
                            "type": "window",
                            "detail": "Workspace " + win.workspace.name + " · " + (win.class || "Window")
                        })
                    }
                } catch (e) {}
                addSystemActions()
            }
        }
    }

    Process {
        id: clipQueryProcess
        command: ["bash", "-c", "cliphist list 2>/dev/null | head -n 40"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                var lines = text.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var ln = lines[i]
                    var tab = ln.indexOf("\t")
                    if (tab === -1) continue
                    var id = ln.substring(0, tab).trim()
                    var preview = ln.substring(tab + 1).trim()
                    if (!preview) continue
                    out.push({
                        "name": preview,
                        "exec": "cliphist list | grep -m1 '^" + id + "\\t' | cliphist decode | wl-copy",
                        "icon": "",
                        "type": "clip",
                        "detail": "Clipboard entry #" + id + " · Enter to copy"
                    })
                }
                clipItems = out
                if (searchInput.text.trim().startsWith("@")) filterResults()
            }
        }
    }

    function scoreItem(item, query) {
        var name = (item.name || "").toLowerCase()
        var detail = (item.detail || "").toLowerCase()
        if (name === query) return 100
        if (name.startsWith(query)) return 85
        if (name.indexOf(" " + query) !== -1) return 70
        if (name.indexOf(query) !== -1) return 55
        if (detail.indexOf(query) !== -1) return 30
        if ((item.type || "").toLowerCase().indexOf(query) !== -1) return 15
        return 0
    }

    function filterResults() {
        var raw = searchInput.text.trim()
        var query = raw.toLowerCase()

        if (raw.startsWith("=") && raw.length > 1) {
            var expr = raw.substring(1).trim()
            if (/^[0-9+\-*/().%\s^]+$/.test(expr)) {
                try {
                    var val = Function('"use strict"; return (' + expr.replace(/\^/g, "**") + ')')()
                    filteredItems = isFinite(val) ? [{
                        "name": "= " + val,
                        "exec": "printf '%s' '" + val + "' | wl-copy",
                        "icon": "",
                        "type": "calc",
                        "detail": expr + " · Press Enter to copy result"
                    }] : []
                } catch (e) { filteredItems = [] }
            } else {
                filteredItems = []
            }
        } else if (raw.startsWith(">") && raw.length > 1) {
            var shCmd = raw.substring(1).trim()
            filteredItems = [{
                "name": shCmd,
                "exec": shCmd,
                "icon": "utilities-terminal",
                "type": "cmd",
                "detail": "Execute shell command via Hyprland"
            }]
        } else if (raw.startsWith("@")) {
            var cQuery = raw.substring(1).trim().toLowerCase()
            filteredItems = clipItems.filter(c => cQuery === "" || c.name.toLowerCase().indexOf(cQuery) !== -1).slice(0, 40)
        } else if (raw.startsWith(":")) {
            var sQuery = raw.substring(1).trim().toLowerCase()
            var pages = ["Theming", "Wallpaper", "Displays", "Workspaces", "Audio", "Network", "Bluetooth", "Keybinds", "Performance", "Power", "Notifications", "Input", "Terminal", "Gaming", "Updates", "Privacy", "Storage", "Services", "About"]
            filteredItems = pages.filter(p => sQuery === "" || p.toLowerCase().indexOf(sQuery) !== -1).map(p => ({
                "name": "Settings · " + p,
                "exec": "quickshell ipc call shell setSettingsPage " + p,
                "icon": "preferences-system",
                "type": "settings",
                "detail": "Jump directly to " + p + " settings"
            }))
        } else if (query.startsWith("theme")) {
            var tQuery = query.replace(/^theme\s*/, "")
            var presets = [
                { id: "elite-crimson",    label: "Elite Crimson" },
                { id: "cyber-violet",     label: "Cyber Violet" },
                { id: "catppuccin-mocha", label: "Catppuccin Mocha" },
                { id: "nord-frost",       label: "Nord Frost" },
                { id: "emerald-matrix",   label: "Emerald Matrix" },
                { id: "amber-forge",      label: "Amber Forge" },
                { id: "oled-mono",        label: "OLED Mono" },
                { id: "wallust",          label: "Wallust · Sync from Wallpaper" }
            ]
            filteredItems = presets.filter(p => tQuery === "" || p.id.indexOf(tQuery) !== -1 || p.label.toLowerCase().indexOf(tQuery) !== -1).map(p => ({
                "name": p.label,
                "exec": p.id === "wallust"
                    ? "python3 ~/.config/quickshell/scripts/apply_theme.py --from-wallust"
                    : "python3 ~/.config/quickshell/scripts/apply_theme.py --preset " + p.id,
                "icon": "preferences-desktop-theme",
                "type": "theme",
                "detail": "Switch entire desktop theme live"
            }))
        } else {
            var pool = activeTab === "all"
                ? allItems
                : allItems.filter(item => item.type === activeTab)

            if (query === "") {
                if (activeTab === "all") {
                    var wins = pool.filter(i => i.type === "window")
                    var apps = pool.filter(i => i.type === "app")
                    filteredItems = wins.concat(apps).slice(0, 100)
                } else {
                    filteredItems = pool.slice(0, 100)
                }
            } else {
                var scored = []
                for (var i = 0; i < pool.length; i++) {
                    var sc = scoreItem(pool[i], query)
                    if (sc > 0) scored.push({ item: pool[i], score: sc })
                }
                scored.sort((a, b) => b.score - a.score)
                filteredItems = scored.slice(0, 80).map(s => s.item)
            }
        }

        if (selectedIndex >= filteredItems.length) selectedIndex = 0
        resultsModel.clear()
        for (var j = 0; j < filteredItems.length; j++) {
            resultsModel.append(filteredItems[j])
        }
    }

    function executeSelected() {
        if (filteredItems.length === 0 || selectedIndex < 0 || selectedIndex >= filteredItems.length) {
            var rawCmd = searchInput.text.trim()
            if (rawCmd !== "") {
                launchExec(rawCmd)
                ShellState.launcherVisible = false
            }
            return
        }

        var selected = filteredItems[selectedIndex]
        if (selected.viaDispatch) {
            launchDispatch(selected.exec)
        } else {
            launchExec(selected.exec)
        }
        ShellState.launcherVisible = false
    }

    function fallbackGlyph(type) {
        switch (type) {
            case "window":   return "󰖲"
            case "action":   return "󰐥"
            case "calc":     return "󰃬"
            case "cmd":      return "󰆍"
            case "clip":     return "󰅌"
            case "settings": return "󰒓"
            case "theme":    return "󰏘"
            default:         return "󰀻"
        }
    }

    function badgeLabel(type) {
        switch (type) {
            case "window":   return "WIN"
            case "action":   return "SYS"
            case "calc":     return "CALC"
            case "cmd":      return "RUN"
            case "clip":     return "CLIP"
            case "settings": return "CFG"
            case "theme":    return "THEME"
            default:         return "APP"
        }
    }

    ListModel { id: resultsModel }

    // Click backdrop to close
    MouseArea {
        anchors.fill: parent
        onClicked: ShellState.launcherVisible = false
    }

    // Main Frosted-Glass Command Palette Card
    Rectangle {
        id: paletteCard
        anchors.centerIn: parent
        width: Math.min(720, parent.width - 48)
        height: 540
        radius: Theme.radius + 4
        color: Theme.surfaceBg
        border.color: Theme.accentGlow
        border.width: Theme.borderWidth
        clip: true

        ParallelAnimation {
            id: cardPopIn
            NumberAnimation { target: paletteCard; property: "scale"; from: 0.96; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
            NumberAnimation { target: paletteCard; property: "opacity"; from: 0.0; to: 1.0; duration: 130; easing.type: Easing.OutCubic }
        }

        // Prevent backdrop click from closing when clicking inside card
        MouseArea { anchors.fill: parent }

        // Top accent glow strip
        Rectangle {
            visible: Theme.accentLine
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Theme.radius
            anchors.rightMargin: Theme.radius
            height: 2
            color: Theme.red
            opacity: 0.85
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // ── SEARCH INPUT ROW ──────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 62
                color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 18
                    spacing: 14

                    Text {
                        text: "󰍉"
                        font.pixelSize: 20
                        font.family: Theme.monoFont
                        color: Theme.red
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.pixelSize: 16
                        font.family: Theme.fontFamily
                        color: Theme.fg
                        selectionColor: Theme.redBg
                        selectedTextColor: Theme.fg
                        clip: true

                        onTextChanged: {
                            selectedIndex = 0
                            filterResults()
                        }

                        Keys.onUpPressed: {
                            if (filteredItems.length > 0) {
                                selectedIndex = (selectedIndex - 1 + filteredItems.length) % filteredItems.length
                                resultsView.positionViewAtIndex(selectedIndex, ListView.Contain)
                            }
                        }
                        Keys.onDownPressed: {
                            if (filteredItems.length > 0) {
                                selectedIndex = (selectedIndex + 1) % filteredItems.length
                                resultsView.positionViewAtIndex(selectedIndex, ListView.Contain)
                            }
                        }
                        Keys.onTabPressed: {
                            var tabs = ["all", "app", "window", "action"]
                            var idx = tabs.indexOf(activeTab)
                            activeTab = tabs[(idx + 1) % tabs.length]
                            if (/^[=>:@]|^theme/.test(searchInput.text.trim())) searchInput.text = ""
                            filterResults()
                        }
                        Keys.onReturnPressed: executeSelected()
                        Keys.onEnterPressed: executeSelected()
                        Keys.onEscapePressed: ShellState.launcherVisible = false

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "Search apps, windows, =calc, @clip, :settings, theme..."
                            font.pixelSize: 15
                            font.family: Theme.fontFamily
                            color: Theme.fgDark
                            visible: searchInput.text === ""
                        }
                    }

                    // Result count pill
                    Rectangle {
                        implicitHeight: 22
                        implicitWidth: countTxt.implicitWidth + 14
                        radius: 6
                        color: Theme.alpha(Theme.fg, 0.05)
                        border.color: Theme.glassBorder
                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            text: resultsModel.count.toString()
                            font.pixelSize: 10
                            font.bold: true
                            font.family: Theme.monoFont
                            color: Theme.fgMuted
                        }
                    }

                    // Clear button
                    Rectangle {
                        visible: searchInput.text !== ""
                        width: 24; height: 24; radius: 6
                        color: clearHover.hovered ? Theme.redBg : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.pixelSize: 12
                            font.family: Theme.monoFont
                            color: clearHover.hovered ? Theme.red : Theme.fgMuted
                        }
                        HoverHandler { id: clearHover }
                        TapHandler { onTapped: { searchInput.text = ""; searchInput.forceActiveFocus() } }
                    }
                }
            }

            // ── MODE PILLS BAR ────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                color: Theme.alpha(Theme.bg, 0.25)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 6

                    Repeater {
                        model: launcherWindow.modeTabs
                        delegate: Rectangle {
                            readonly property bool isCurrent: {
                                var raw = searchInput.text.trim().toLowerCase()
                                if (modelData.prefix !== "") return raw.startsWith(modelData.prefix.trim())
                                return !(/^[=>:@]|^theme/.test(raw)) && launcherWindow.activeTab === modelData.id
                            }

                            implicitHeight: 24
                            implicitWidth: tabLbl.implicitWidth + 16
                            radius: 6
                            color: isCurrent ? Theme.redBg : (tabHover.hovered ? Theme.alpha(Theme.fg, 0.06) : "transparent")
                            border.color: isCurrent ? Theme.red : (tabHover.hovered ? Theme.glassBorder : "transparent")
                            border.width: 1

                            Text {
                                id: tabLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                font.pixelSize: 10
                                font.bold: isCurrent
                                font.family: Theme.fontFamily
                                color: isCurrent ? Theme.red : Theme.fgMuted
                            }

                            HoverHandler { id: tabHover }
                            TapHandler {
                                onTapped: {
                                    if (modelData.prefix !== "") {
                                        searchInput.text = modelData.prefix
                                    } else {
                                        launcherWindow.activeTab = modelData.id
                                        if (/^[=>:@]|^theme/.test(searchInput.text.trim())) searchInput.text = ""
                                        filterResults()
                                    }
                                    searchInput.forceActiveFocus()
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.glassBorder }

            // ── RESULTS LIST (PROPERLY CLIPPED) ───────────────────────────
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ListView {
                    id: resultsView
                    anchors.fill: parent
                    anchors.margins: 10
                    model: resultsModel
                    spacing: 4
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickDeceleration: 5000
                    maximumFlickVelocity: 9000
                    currentIndex: launcherWindow.selectedIndex

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: (event) => {
                            var delta = (event.angleDelta.y / 120) * 145
                            var maxY = Math.max(0, resultsView.contentHeight - resultsView.height)
                            resultsView.contentY = Math.max(0, Math.min(maxY, resultsView.contentY - delta))
                            event.accepted = true
                        }
                    }

                    delegate: Rectangle {
                        readonly property bool isSelected: index === launcherWindow.selectedIndex
                        readonly property string resolvedIcon: (model.icon && model.icon !== "") ? Quickshell.iconPath(model.icon, true) : ""

                        width: resultsView.width
                        height: 54
                        radius: Theme.radiusSmall
                        color: isSelected ? Theme.redBg : (rowMouse.containsMouse ? Theme.alpha(Theme.fg, 0.04) : "transparent")
                        border.color: isSelected ? Theme.accentGlow : "transparent"
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: 100 } }

                        // Active left accent bar
                        Rectangle {
                            visible: isSelected
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: 24
                            radius: 2
                            color: Theme.red
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 12
                            spacing: 12

                            // Real Freedesktop App Icon + Nerd Font Fallback
                            Rectangle {
                                width: 34; height: 34
                                radius: 8
                                color: isSelected ? Theme.alpha(Theme.red, 0.16) : Theme.alpha(Theme.fg, 0.05)
                                border.color: isSelected ? Theme.accentGlow : Theme.glassBorder
                                border.width: 1

                                Image {
                                    id: appImg
                                    anchors.centerIn: parent
                                    width: 22; height: 22
                                    source: resolvedIcon
                                    visible: resolvedIcon !== "" && status === Image.Ready
                                    sourceSize.width: 44
                                    sourceSize.height: 44
                                    smooth: true
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: !appImg.visible
                                    text: launcherWindow.fallbackGlyph(model.type)
                                    font.pixelSize: 16
                                    font.family: Theme.monoFont
                                    color: isSelected ? Theme.red : Theme.fgMuted
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: model.name
                                    font.pixelSize: 13
                                    font.weight: isSelected ? Font.DemiBold : Font.Medium
                                    font.family: Theme.fontFamily
                                    color: Theme.fg
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: model.detail
                                    font.pixelSize: 10
                                    font.family: Theme.fontFamily
                                    color: Theme.fgMuted
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Crisp Type Badge
                            Rectangle {
                                implicitHeight: 20
                                implicitWidth: typeBadgeTxt.implicitWidth + 14
                                radius: 5
                                color: isSelected ? Theme.red : Theme.alpha(Theme.fg, 0.06)

                                Text {
                                    id: typeBadgeTxt
                                    anchors.centerIn: parent
                                    text: launcherWindow.badgeLabel(model.type)
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.family: Theme.monoFont
                                    color: isSelected ? Theme.bg : Theme.fgMuted
                                }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: launcherWindow.selectedIndex = index
                            onClicked: {
                                launcherWindow.selectedIndex = index
                                launcherWindow.executeSelected()
                            }
                        }
                    }
                }

                // Empty State
                ColumnLayout {
                    anchors.centerIn: parent
                    visible: resultsModel.count === 0
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰍉"
                        font.pixelSize: 28
                        font.family: Theme.monoFont
                        color: Theme.fgDark
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: searchInput.text.trim() !== ""
                            ? "No matches · Press Enter to run as command"
                            : "Type to search apps, windows, or commands"
                        font.pixelSize: 12
                        font.family: Theme.fontFamily
                        color: Theme.fgMuted
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.glassBorder }

            // ── FOOTER BAR ────────────────────────────────────────────────
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                color: Theme.alpha(Theme.bg, 0.35)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 14

                    Text {
                        text: "↵ Launch   ↑↓ Move   Tab Mode   Esc Close"
                        font.pixelSize: 10
                        font.family: Theme.monoFont
                        color: Theme.fgMuted
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "COMMAND PALETTE"
                        font.pixelSize: 9
                        font.bold: true
                        font.letterSpacing: 1.4
                        font.family: Theme.fontFamily
                        color: Theme.red
                    }
                }
            }
        }
    }
}
