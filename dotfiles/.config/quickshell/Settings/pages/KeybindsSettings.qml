import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property var allBinds: []
    property var groupedBinds: ({})
    property var groupOrder: []
    property int totalBinds: 0
    property bool loaded: false
    property bool errorState: false
    property string searchText: ""

    // Key Recorder properties
    property bool recorderVisible: false

    onRecorderVisibleChanged: {
        if (typeof settingsWindow !== "undefined") {
            settingsWindow.isRecordingKeybind = recorderVisible
        }
    }
    property string recDispatcher: ""
    property string recArg: ""
    property string recOldKey: ""
    property int recOldModmask: 0
    property var recMods: []
    property string recKeyName: ""
    property bool recComplete: false
    
    function openRecorder(dispatcher, arg, key, modmask) {
        root.recDispatcher = dispatcher
        root.recArg = arg
        root.recOldKey = key
        root.recOldModmask = modmask
        root.recMods = []
        root.recKeyName = ""
        root.recComplete = false
        root.recorderVisible = true
        recorderFocusItem.focus = true
    }

    function decodeMods(mask) {
        let mods = []
        if (mask & 64)  mods.push("SUPER")
        if (mask & 1)   mods.push("SHIFT")
        if (mask & 4)   mods.push("CTRL")
        if (mask & 8)   mods.push("ALT")
        return mods
    }

    function modColor(mod) {
        switch (mod) {
            case "SUPER": return Theme.red
            case "SHIFT": return Theme.yellow
            case "CTRL":  return Theme.green
            case "ALT":   return "#8b5cf6"
            default:      return Theme.fgMuted
        }
    }

    function modBgColor(mod) {
        switch (mod) {
            case "SUPER": return Theme.redBg
            case "SHIFT": return "#422006"
            case "CTRL":  return "#052e16"
            case "ALT":   return "#1e1b4b"
            default:      return Theme.bgSecondary
        }
    }

    function rebuildGroups() {
        let query = root.searchText.toLowerCase().trim()
        let filtered = root.allBinds.filter(b => {
            if (query === "") return true
            let mods = decodeMods(b.modmask).join(" ").toLowerCase()
            return b.key.toLowerCase().includes(query)
                || b.dispatcher.toLowerCase().includes(query)
                || b.arg.toLowerCase().includes(query)
                || mods.includes(query)
        })

        let groups = {}
        let order = []
        filtered.forEach(b => {
            let cat = b.dispatcher.toUpperCase()
            if (!groups[cat]) {
                groups[cat] = []
                order.push(cat)
            }
            groups[cat].push(b)
        })
        order.sort()

        root.groupedBinds = groups
        root.groupOrder = order
        root.totalBinds = filtered.length

        // Rebuild the ListModel
        bindModel.clear()
        order.forEach(cat => {
            bindModel.append({ itemType: "header", category: cat, catCount: groups[cat].length, modmask: 0, key: "", dispatcher: "", arg: "" })
            groups[cat].forEach(b => {
                bindModel.append({ itemType: "bind", category: cat, catCount: 0, modmask: b.modmask, key: b.key, dispatcher: b.dispatcher, arg: b.arg })
            })
        })
    }

    ListModel { id: bindModel }

    Process {
        id: bindsProcess
        command: ["hyprctl", "binds", "-j"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let arr = JSON.parse(text)
                    if (!Array.isArray(arr)) {
                        root.errorState = true
                        root.loaded = true
                        return
                    }
                    root.allBinds = arr
                    root.loaded = true
                    root.errorState = false
                    root.rebuildGroups()
                } catch (e) {
                    console.log("KeybindsSettings: error parsing hyprctl binds: " + e)
                    root.errorState = true
                    root.loaded = true
                }
            }
        }
    }

    Process {
        id: bindsErrorCheck
        command: ["which", "hyprctl"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() === "") {
                    root.errorState = true
                    root.loaded = true
                }
            }
        }
    }

    Process {
        id: saveBindProcess
        stdout: StdioCollector {
            onStreamFinished: {
                let out = text.trim()
                if (out.indexOf("Error") >= 0) {
                    console.log("Error saving bind: " + out)
                } else {
                    console.log("Successfully saved bind!")
                    root.recorderVisible = false
                    bindsProcess.running = false
                    bindsProcess.running = true
                }
            }
        }
    }
    
    function saveNewKeybind() {
        let modsStr = root.recMods.join(",")
        let oldModsStr = decodeMods(root.recOldModmask).join(",")
        let cmd = [
            "python3",
            "/home/sekkei/.config/quickshell/Settings/scripts/change_bind.py",
            root.recDispatcher,
            oldModsStr,
            root.recOldKey,
            modsStr,
            root.recKeyName
        ]
        saveBindProcess.running = false
        saveBindProcess.command = cmd
        saveBindProcess.running = true
    }

    Item {
        id: recorderFocusItem
        anchors.fill: parent
        visible: root.recorderVisible
        
        Keys.onPressed: (event) => {
            if (!root.recorderVisible || root.recComplete) return
            
            let mods = []
            if (event.modifiers & Qt.MetaModifier)    mods.push("SUPER")
            if (event.modifiers & Qt.ShiftModifier)   mods.push("SHIFT")
            if (event.modifiers & Qt.ControlModifier) mods.push("CTRL")
            if (event.modifiers & Qt.AltModifier)     mods.push("ALT")
            
            if (event.key === Qt.Key_Control || 
                event.key === Qt.Key_Shift || 
                event.key === Qt.Key_Alt || 
                event.key === Qt.Key_Meta || 
                event.key === Qt.Key_Super) {
                root.recMods = mods
                event.accepted = true
                return
            }
            
            let keyStr = Qt.keyToString(event.key)
            if (keyStr) {
                root.recMods = mods
                root.recKeyName = normalizeKey(keyStr)
                root.recComplete = true
            }
            event.accepted = true
        }
        
        function normalizeKey(keyStr) {
            if (keyStr.length === 1) {
                return keyStr.toLowerCase();
            }
            switch (keyStr) {
                case "Left": return "left";
                case "Right": return "right";
                case "Up": return "up";
                case "Down": return "down";
                case "Esc": return "escape";
                default: return keyStr;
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
            width: parent.width
            anchors.top: parent.top
            anchors.topMargin: 8
            spacing: 20

            // Page Title with count badge
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Text {
                    text: "Keyboard Shortcuts"
                    font.pixelSize: 14
                    font.bold: true
                    color: Theme.fg
                    font.family: Theme.fontFamily
                }

                Rectangle {
                    visible: root.loaded && !root.errorState
                    implicitWidth: countText.implicitWidth + 14
                    height: 20
                    radius: 10
                    color: Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    Text {
                        id: countText
                        anchors.centerIn: parent
                        text: root.totalBinds
                        font.pixelSize: 10
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }
                }

                Item { Layout.fillWidth: true }
            }

            // Search / Filter
            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 10
                color: Theme.bgTertiary
                border.color: searchInput.activeFocus ? Theme.red : Theme.border
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: ""
                        font.pixelSize: 14
                        color: Theme.fgMuted
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        font.pixelSize: 12
                        font.family: Theme.fontFamily
                        color: Theme.fg
                        clip: true
                        selectByMouse: true
                        selectedTextColor: Theme.fg
                        selectionColor: Theme.red
                        onTextChanged: {
                            root.searchText = text
                            root.rebuildGroups()
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !searchInput.text && !searchInput.activeFocus
                            text: "Filter by key, modifier, dispatcher, or argument..."
                            font.pixelSize: 12
                            font.family: Theme.fontFamily
                            color: Theme.fgDark
                        }
                    }

                    // Clear button
                    Rectangle {
                        visible: searchInput.text !== ""
                        width: 20; height: 20; radius: 10
                        color: Theme.bgSecondary
                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.pixelSize: 10
                            color: Theme.fgMuted
                        }
                        TapHandler {
                            onTapped: {
                                searchInput.text = ""
                            }
                        }
                    }
                }
            }

            // Error / Empty state
            Rectangle {
                Layout.fillWidth: true
                height: 120
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.loaded && (root.errorState || root.allBinds.length === 0)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰌌"
                        font.pixelSize: 32
                        color: Theme.fgMuted
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.errorState ? "hyprctl not available" : "No keybinds configured"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.errorState
                            ? "Make sure Hyprland is running and hyprctl is in your PATH."
                            : "Add keybinds to your hyprland.lua to see them here."
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }
                }
            }

            // Loading indicator
            Rectangle {
                Layout.fillWidth: true
                height: 60
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: !root.loaded

                Text {
                    anchors.centerIn: parent
                    text: "Loading keybinds..."
                    font.pixelSize: 12
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }
            }

            // No results for filter
            Rectangle {
                Layout.fillWidth: true
                height: 80
                radius: 10
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.loaded && !root.errorState && root.allBinds.length > 0 && root.totalBinds === 0

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No matches"
                        font.pixelSize: 12
                        font.bold: true
                        color: Theme.fgMuted
                        font.family: Theme.fontFamily
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No keybinds match \"" + root.searchText + "\""
                        font.pixelSize: 10
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }
                }
            }

            // Bind groups
            Repeater {
                model: bindModel

                Loader {
                    Layout.fillWidth: true
                    sourceComponent: model.itemType === "header" ? headerComponent : bindCardComponent

                    property string p_category: model.category
                    property int p_catCount: model.catCount
                    property int p_modmask: model.modmask
                    property string p_key: model.key
                    property string p_dispatcher: model.dispatcher
                    property string p_arg: model.arg
                }
            }

            Item { height: 20 }
        }
    }

    // Section header component
    Component {
        id: headerComponent

        RowLayout {
            spacing: 8
            Layout.fillWidth: true

            Text {
                text: p_category
                font.pixelSize: 12
                font.bold: true
                color: Theme.fgMuted
                font.family: Theme.fontFamily
            }

            Rectangle {
                implicitWidth: headerCountText.implicitWidth + 10
                height: 16
                radius: 8
                color: Theme.bgSecondary
                border.color: Theme.border
                border.width: 1

                Text {
                    id: headerCountText
                    anchors.centerIn: parent
                    text: p_catCount
                    font.pixelSize: 9
                    font.bold: true
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                }
            }
        }
    }

    // Bind card component
    Component {
        id: bindCardComponent

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: bindCardRow.implicitHeight + 24
            radius: 10
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1

            RowLayout {
                id: bindCardRow
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                // Modifier pills + key
                RowLayout {
                    spacing: 4

                    Repeater {
                        model: root.decodeMods(p_modmask)

                        Rectangle {
                            implicitWidth: modPillText.implicitWidth + 12
                            height: 22
                            radius: 11
                            color: root.modBgColor(modelData)
                            border.color: root.modColor(modelData)
                            border.width: 1

                            Text {
                                id: modPillText
                                anchors.centerIn: parent
                                text: modelData
                                font.pixelSize: 9
                                font.bold: true
                                color: root.modColor(modelData)
                                font.family: Theme.fontFamily
                            }
                        }
                    }

                    // Plus sign between mods and key
                    Text {
                        visible: root.decodeMods(p_modmask).length > 0
                        text: "+"
                        font.pixelSize: 11
                        font.bold: true
                        color: Theme.fgDark
                        font.family: Theme.fontFamily
                    }

                    // Key badge
                    Rectangle {
                        width: Math.max(keyLabel.implicitWidth + 16, 36)
                        height: 26
                        radius: 6
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1

                        Text {
                            id: keyLabel
                            anchors.centerIn: parent
                            text: p_key
                            font.pixelSize: 12
                            font.bold: true
                            font.family: "monospace"
                            color: Theme.fg
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Dispatcher label
                Rectangle {
                    implicitWidth: dispatcherLabel.implicitWidth + 14
                    height: 22
                    radius: 6
                    color: Theme.redBg
                    border.color: Theme.red
                    border.width: 1

                    Text {
                        id: dispatcherLabel
                        anchors.centerIn: parent
                        text: p_dispatcher
                        font.pixelSize: 9
                        font.bold: true
                        color: Theme.red
                        font.family: Theme.fontFamily
                    }
                }

                // Argument / command
                Text {
                    visible: p_arg !== ""
                    text: p_arg
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: "monospace"
                    elide: Text.ElideRight
                    Layout.maximumWidth: 260
                }

                // Edit Keybind Button
                Rectangle {
                    width: 24; height: 24; radius: 5
                    color: editMouse.containsMouse ? Theme.redBg : Theme.bgSecondary
                    border.color: editMouse.containsMouse ? Theme.red : Theme.border
                    border.width: 1
                    
                    Text {
                        anchors.centerIn: parent
                        text: "󰏫"
                        font.pixelSize: 11
                        color: editMouse.containsMouse ? Theme.red : Theme.fgMuted
                    }
                    
                    MouseArea {
                        id: editMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.openRecorder(p_dispatcher, p_arg, p_key, p_modmask)
                        }
                    }
                }
            }
        }
    }

    // Smooth Scrollbar with coordinate-mapping drag physics


    Scrollbar {
        target: pageFlickable
        topMargin: 80
    }

    // Key Recorder Modal Overlay
    Rectangle {
        visible: root.recorderVisible
        anchors.fill: parent
        color: "#d0000000" // 80% opacity black overlay
        z: 100 // draw on top of everything
        
        MouseArea { anchors.fill: parent }
        
        Rectangle {
            anchors.centerIn: parent
            width: 420
            height: 280
            radius: 12
            color: Theme.bgSecondary
            border.color: Theme.red
            border.width: 1
            
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 24
                spacing: 20
                
                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Edit Keyboard Shortcut"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.fg
                        font.family: Theme.fontFamily
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "✕"
                        font.pixelSize: 12
                        color: Theme.fgMuted
                        font.bold: true
                        
                        TapHandler {
                            onTapped: root.recorderVisible = false
                            cursorShape: Qt.PointingHandCursor
                        }
                    }
                }
                
                // Description
                Text {
                    text: "Modifying keybind for action:\n<b>" + root.recDispatcher + "</b> " + root.recArg
                    font.pixelSize: 11
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                
                // Main Recording display area
                Rectangle {
                    Layout.fillWidth: true
                    height: 80
                    radius: 10
                    color: Theme.bgTertiary
                    border.color: root.recComplete ? Theme.green : Theme.border
                    border.width: 1
                    
                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: 8
                        
                        Text {
                            text: root.recComplete ? "Shortcut Recorded!" : "Press key combination..."
                            font.pixelSize: 10
                            font.bold: true
                            color: root.recComplete ? Theme.green : Theme.red
                            font.family: Theme.fontFamily
                            Layout.alignment: Qt.AlignHCenter
                        }
                        
                        // Recorded combination pills
                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6
                            
                            // Mods
                            Repeater {
                                model: root.recMods
                                delegate: Rectangle {
                                    implicitWidth: pillText.implicitWidth + 12
                                    height: 22
                                    radius: 11
                                    color: root.modBgColor(modelData)
                                    border.color: root.modColor(modelData)
                                    border.width: 1
                                    
                                    Text {
                                        id: pillText
                                        anchors.centerIn: parent
                                        text: modelData
                                        font.pixelSize: 9
                                        font.bold: true
                                        color: root.modColor(modelData)
                                        font.family: Theme.fontFamily
                                    }
                                }
                            }
                            
                            Text {
                                visible: root.recMods.length > 0 && root.recKeyName !== ""
                                text: "+"
                                font.pixelSize: 12
                                font.bold: true
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }
                            
                            // Key Name
                            Rectangle {
                                visible: root.recKeyName !== ""
                                width: Math.max(keyText.implicitWidth + 16, 36)
                                height: 26
                                radius: 6
                                color: Theme.bgSecondary
                                border.color: Theme.border
                                border.width: 1
                                
                                Text {
                                    id: keyText
                                    anchors.centerIn: parent
                                    text: root.recKeyName
                                    font.pixelSize: 11
                                    font.bold: true
                                    font.family: "monospace"
                                    color: Theme.fg
                                }
                            }
                            
                            // Empty state if nothing pressed yet
                            Text {
                                visible: root.recMods.length === 0 && root.recKeyName === ""
                                text: "Waiting for input..."
                                font.pixelSize: 12
                                color: Theme.fgDark
                                font.family: Theme.fontFamily
                            }
                        }
                    }
                }
                
                // Action Buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    
                    // Reset/Re-record button
                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: Theme.bgSecondary
                        border.color: Theme.border
                        border.width: 1
                        
                        Text {
                            anchors.centerIn: parent
                            text: "Clear / Retry"
                            font.pixelSize: 11
                            color: Theme.fg
                            font.family: Theme.fontFamily
                        }
                        
                        TapHandler {
                            onTapped: {
                                root.recMods = []
                                root.recKeyName = ""
                                root.recComplete = false
                                recorderFocusItem.focus = true
                            }
                        }
                    }
                    
                    // Save Button
                    Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 8
                        color: root.recComplete ? Theme.redBg : Theme.bgSecondary
                        border.color: root.recComplete ? Theme.red : Theme.border
                        border.width: 1
                        opacity: root.recComplete ? 1.0 : 0.5
                        
                        Text {
                            anchors.centerIn: parent
                            text: "Save Shortcut"
                            font.pixelSize: 11
                            font.bold: true
                            color: root.recComplete ? Theme.red : Theme.fgMuted
                            font.family: Theme.fontFamily
                        }
                        
                        TapHandler {
                            enabled: root.recComplete
                            onTapped: {
                                root.saveNewKeybind()
                            }
                        }
                    }
                }
            }
        }
    }
}
