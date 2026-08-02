import QtQuick
import QtQuick.Layouts
import "../../Services"
import Quickshell.Io
import "../../Modules"

// Text input + model selector for sending messages
Rectangle {
    id: inputBarRoot
    color: Theme.bgSecondary
    radius: 12

    // Square off top corners
    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 12
        color: Theme.bgSecondary
    }

    // Model selector state
    property var ollamaModels: AiService.ollamaModels
    property var attachments: []

    Process {
        id: pastePicker
        command: ["/home/sekkei/.config/quickshell/scripts/ai/paste_handler.sh"]
        stdout: SplitParser {
            onRead: path => {
                var current = inputBarRoot.attachments;
                if (path.trim() && !current.includes(path.trim())) {
                    current.push(path.trim());
                    inputBarRoot.attachments = current.slice();
                }
            }
        }
    }



    Process {
        id: filePicker
        command: ["zenity", "--file-selection", "--multiple", "--separator=\n"]
        stdout: SplitParser {
            onRead: path => {
                var current = inputBarRoot.attachments;
                if (!current.includes(path)) {
                    current.push(path);
                    inputBarRoot.attachments = current.slice();
                }
            }
        }
    }

    property var geminiModels: AiService.geminiModels
    property bool modelDropdownVisible: false


    Timer {
        id: statsPoller
        interval: 60000
        running: ShellState.aiSidebarVisible
        repeat: true
        onTriggered: {
            if (ShellState.activeAiSession) {
                AiService.requestStats(ShellState.activeAiSession);
            }
        }
    }

    // Active session duration timer
    Timer {
        id: elapsedTimer
        interval: 1000
        running: ShellState.aiSidebarVisible
        repeat: true
        onTriggered: {
            ShellState.sessionElapsedSeconds++;
            var m = Math.floor(ShellState.sessionElapsedSeconds / 60);
            var s = ShellState.sessionElapsedSeconds % 60;
            var mStr = m < 10 ? "0" + m : m;
            var sStr = s < 10 ? "0" + s : s;
            ShellState.sessionElapsedText = mStr + "m " + sStr + "s";
        }
    }

    Connections {
        target: AiService
        function onUsageStatsReceived(stats) {
            if (stats) {
                ShellState.activeUserEmail = stats.user_email || "lejusterino@gmail.com";
                ShellState.activeUserTier = stats.tier || "Developer Pay-as-you-go";
                ShellState.sessionInputTokens = stats.input_tokens || 0;
                ShellState.sessionOutputTokens = stats.output_tokens || 0;
                ShellState.sessionTotalTokens = stats.total_tokens || 0;
                ShellState.sessionRemainingTokens = stats.remaining || 5000000;
                ShellState.sessionLimit = stats.limit || 5000000;
                
                if (stats.model_usage) { console.error("DEBUG: Updating ShellState.modelUsage");
                    console.error("DEBUG: Updating modelUsage with", JSON.stringify(stats.model_usage));
                    ShellState.modelUsage = stats.model_usage;
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 6

        // Text input row
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            // Add Attachment button
            Rectangle {
                width: 36; height: 36; radius: 8
                color: addHover.hovered ? Theme.bgTertiary : Theme.bg
                border.color: Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    font.pixelSize: 20
                    font.family: "Outfit"
                    color: Theme.fgMuted
                }

                HoverHandler { id: addHover }
                TapHandler { onTapped: filePicker.running = true }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                color: Theme.bg
                border.color: inputField.activeFocus ? Theme.red : Theme.border
                border.width: 1

                Behavior on border.color { ColorAnimation { duration: 150 } }

                TextEdit {
                    id: inputField
                    anchors.fill: parent
                    anchors.margins: 8
                    font.pixelSize: 12
                    font.family: "Outfit"
                    color: Theme.fg
                    wrapMode: TextEdit.Wrap
                    clip: true
                    focus: ShellState.aiSidebarVisible

                    // Placeholder
                    Text {
                        visible: !inputField.text && !inputField.activeFocus
                        text: "Type a message..."
                        font.pixelSize: 12
                        font.family: "Outfit"
                        color: Theme.fgDark
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Keys.onReturnPressed: event => {
                        if (event.modifiers & Qt.ShiftModifier) {
                            // Allow newline with Shift+Enter
                            inputField.insert(inputField.cursorPosition, "\n");
                        } else {
                            inputBarRoot.sendMessage();
                            event.accepted = true;
                        }
                    }
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_V && (event.modifiers & Qt.ControlModifier)) {
                            pastePicker.running = true;
                            // We don't accept it to allow text paste as well if the script doesn't find a file
                        }
                    }
                }
            }

            // Send button
            Rectangle {
                width: 36; height: 36; radius: 8
                color: sendHover.hovered ? Theme.red : Theme.redBg
                border.color: Theme.red
                border.width: 1

                Behavior on color { ColorAnimation { duration: 120 } }

                Text {
                    anchors.centerIn: parent
                    text: "→"
                    font.pixelSize: 16
                    font.family: "Outfit"
                    color: sendHover.hovered ? Theme.bg : Theme.red
                }

                HoverHandler { id: sendHover }
                TapHandler { onTapped: inputBarRoot.sendMessage() }
            }
        }

        // Attachment chips
        RowLayout {
            Layout.fillWidth: true
            visible: inputBarRoot.attachments.length > 0
            spacing: 6
            Repeater {
                model: inputBarRoot.attachments
                Rectangle {
                    required property string modelData
                    required property int index
                    height: 24; width: Math.min(150, nameText.implicitWidth + 30)
                    radius: 6; color: Theme.bgTertiary
                    border.color: Theme.border; border.width: 1

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                        Text {
                            id: nameText; Layout.fillWidth: true
                            text: { var parts = modelData.split("/"); return parts[parts.length-1]; }
                            font.pixelSize: 10; color: Theme.fg; elide: Text.ElideMiddle
                        }
                        Text {
                            text: "✕"; font.pixelSize: 10; color: Theme.fgMuted
                            TapHandler {
                                onTapped: {
                                    var current = inputBarRoot.attachments;
                                    current.splice(index, 1);
                                    inputBarRoot.attachments = current.slice();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Attachment chips
        RowLayout {
            Layout.fillWidth: true
            visible: inputBarRoot.attachments.length > 0
            spacing: 6
            Repeater {
                model: inputBarRoot.attachments
                Rectangle {
                    required property string modelData
                    required property int index
                    height: 24; width: Math.min(150, nameText.implicitWidth + 30)
                    radius: 6; color: Theme.bgTertiary
                    border.color: Theme.border; border.width: 1

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                        Text {
                            id: nameText; Layout.fillWidth: true
                            text: { var parts = modelData.split("/"); return parts[parts.length-1]; }
                            font.pixelSize: 10; color: Theme.fg; elide: Text.ElideMiddle
                        }
                        Text {
                            text: "✕"; font.pixelSize: 10; color: Theme.fgMuted
                            TapHandler {
                                onTapped: {
                                    var current = inputBarRoot.attachments;
                                    current.splice(index, 1);
                                    inputBarRoot.attachments = current.slice();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Attachment chips
        RowLayout {
            Layout.fillWidth: true
            visible: inputBarRoot.attachments.length > 0
            spacing: 6
            Repeater {
                model: inputBarRoot.attachments
                Rectangle {
                    required property string modelData
                    required property int index
                    height: 24; width: Math.min(150, nameText.implicitWidth + 30)
                    radius: 6; color: Theme.bgTertiary
                    border.color: Theme.border; border.width: 1

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                        Text {
                            id: nameText; Layout.fillWidth: true
                            text: { var parts = modelData.split("/"); return parts[parts.length-1]; }
                            font.pixelSize: 10; color: Theme.fg; elide: Text.ElideMiddle
                        }
                        Text {
                            text: "✕"; font.pixelSize: 10; color: Theme.fgMuted
                            TapHandler {
                                onTapped: {
                                    var current = inputBarRoot.attachments;
                                    current.splice(index, 1);
                                    inputBarRoot.attachments = current.slice();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Attachment chips
        RowLayout {
            Layout.fillWidth: true
            visible: inputBarRoot.attachments.length > 0
            spacing: 6
            Repeater {
                model: inputBarRoot.attachments
                Rectangle {
                    required property string modelData
                    required property int index
                    height: 24; width: Math.min(150, nameText.implicitWidth + 30)
                    radius: 6; color: Theme.bgTertiary
                    border.color: Theme.border; border.width: 1

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                        Text {
                            id: nameText; Layout.fillWidth: true
                            text: { var parts = modelData.split("/"); return parts[parts.length-1]; }
                            font.pixelSize: 10; color: Theme.fg; elide: Text.ElideMiddle
                        }
                        Text {
                            text: "✕"; font.pixelSize: 10; color: Theme.fgMuted
                            TapHandler {
                                onTapped: {
                                    var current = inputBarRoot.attachments;
                                    current.splice(index, 1);
                                    inputBarRoot.attachments = current.slice();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Attachment chips
        RowLayout {
            Layout.fillWidth: true
            visible: inputBarRoot.attachments.length > 0
            spacing: 6
            Repeater {
                model: inputBarRoot.attachments
                Rectangle {
                    required property string modelData
                    required property int index
                    height: 24; width: Math.min(150, nameText.implicitWidth + 30)
                    radius: 6; color: Theme.bgTertiary
                    border.color: Theme.border; border.width: 1

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                        Text {
                            id: nameText; Layout.fillWidth: true
                            text: { var parts = modelData.split("/"); return parts[parts.length-1]; }
                            font.pixelSize: 10; color: Theme.fg; elide: Text.ElideMiddle
                        }
                        Text {
                            text: "✕"; font.pixelSize: 10; color: Theme.fgMuted
                            TapHandler {
                                onTapped: {
                                    var current = inputBarRoot.attachments;
                                    current.splice(index, 1);
                                    inputBarRoot.attachments = current.slice();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Attachment chips
        RowLayout {
            Layout.fillWidth: true
            visible: inputBarRoot.attachments.length > 0
            spacing: 6
            Repeater {
                model: inputBarRoot.attachments
                Rectangle {
                    required property string modelData
                    required property int index
                    height: 24; width: Math.min(150, nameText.implicitWidth + 30)
                    radius: 6; color: Theme.bgTertiary
                    border.color: Theme.border; border.width: 1

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 4
                        Text {
                            id: nameText; Layout.fillWidth: true
                            text: { var parts = modelData.split("/"); return parts[parts.length-1]; }
                            font.pixelSize: 10; color: Theme.fg; elide: Text.ElideMiddle
                        }
                        Text {
                            text: "✕"; font.pixelSize: 10; color: Theme.fgMuted
                            TapHandler {
                                onTapped: {
                                    var current = inputBarRoot.attachments;
                                    current.splice(index, 1);
                                    inputBarRoot.attachments = current.slice();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Model selector row
        RowLayout {
            id: modelSelectorRow
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "MODEL"
                font.pixelSize: 9
                font.bold: true
                font.family: "Outfit"
                font.letterSpacing: 1.0
                color: Theme.fgDark
            }

            Rectangle {
                Layout.fillWidth: true
                height: 24
                radius: 4
                color: modelSelectorHover.hovered ? Theme.bgTertiary : Theme.bg
                border.color: Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: {
                        var m = ShellState.activeAiModel;
                        if (m === "gemini:auto-gemini-3") return "Auto (Gemini 3)";
                        return m;
                    }
                    font.pixelSize: 10
                    font.family: "Outfit"
                    color: Theme.fgMuted
                    elide: Text.ElideMiddle
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                }

                HoverHandler { id: modelSelectorHover }
                TapHandler {
                    onTapped: inputBarRoot.modelDropdownVisible = !inputBarRoot.modelDropdownVisible
                }
            }
        }

        // Autonomous Agent Row
        RowLayout {
            id: autonomousRow
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "AGENT"
                font.pixelSize: 9
                font.bold: true
                font.family: "Outfit"
                font.letterSpacing: 1.0
                color: Theme.fgDark
            }

            Text {
                text: ShellState.aiAutonomous ? "⚡ YOLO AUTO-AGENT" : "🛡️ READ-ONLY/SAFE"
                font.pixelSize: 9
                font.bold: true
                font.family: "Outfit"
                color: ShellState.aiAutonomous ? Theme.red : Theme.fgDark
                Layout.fillWidth: true
            }

            // Beautiful Switch slider component
            Rectangle {
                width: 32
                height: 18
                radius: 9
                color: ShellState.aiAutonomous ? Theme.redBg : Theme.bg
                border.color: ShellState.aiAutonomous ? Theme.red : Theme.border
                border.width: 1

                Behavior on color { ColorAnimation { duration: 150 } }
                Behavior on border.color { ColorAnimation { duration: 150 } }

                // The handle knob
                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    color: ShellState.aiAutonomous ? Theme.red : Theme.fgMuted
                    anchors.verticalCenter: parent.verticalCenter
                    x: ShellState.aiAutonomous ? 17 : 3

                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.InOutQuad } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                HoverHandler { id: switchHover }
                TapHandler {
                    onTapped: ShellState.aiAutonomous = !ShellState.aiAutonomous
                }
            }
        }

        // Usage Row
        RowLayout {
            id: usageToggleRow
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "USAGE"
                font.pixelSize: 9
                font.bold: true
                font.family: "Outfit"
                font.letterSpacing: 1.0
                color: Theme.fgDark
            }

            Text {
                text: ShellState.activeUserTier
                font.pixelSize: 9
                font.family: "Outfit"
                color: Theme.fgMuted
                Layout.fillWidth: true
            }

            // Beautiful mini button to toggle view
            Rectangle {
                width: 50
                height: 18
                radius: 4
                color: usageToggleHover.hovered ? Theme.bgTertiary : Theme.bg
                border.color: ShellState.aiUsageVisible ? Theme.red : Theme.border
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: ShellState.aiUsageVisible ? "HIDE ▲" : "SHOW ▼"
                    font.pixelSize: 8
                    font.bold: true
                    font.family: "Outfit"
                    color: ShellState.aiUsageVisible ? Theme.red : Theme.fgMuted
                }

                HoverHandler { id: usageToggleHover }
                TapHandler {
                    onTapped: ShellState.aiUsageVisible = !ShellState.aiUsageVisible
                }
            }
        }

        // Detailed Usage Stats Card (Model breakdown)
        Rectangle {
            id: usageCard
            Layout.fillWidth: true
            Layout.preferredHeight: usageListCol.implicitHeight + 40
            visible: ShellState.aiUsageVisible
            radius: 8
            color: Theme.bg
            border.color: Theme.border
            border.width: 1
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Model usage"
                        font.pixelSize: 11
                        font.bold: true
                        font.family: "Outfit"
                        color: Theme.fg
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "👤 " + ShellState.activeUserEmail
                        font.pixelSize: 9
                        font.family: "Outfit"
                        color: Theme.fgMuted
                    }
                }

                ColumnLayout {
                    id: usageListCol
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: ShellState.modelUsage
                        delegate: ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: modelData.name
                                    font.pixelSize: 10
                                    font.family: "Outfit"
                                    color: Theme.fg
                                    Layout.preferredWidth: 65
                                }

                                // Progress Bar
                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 4
                                    radius: 2
                                    color: Theme.bgSecondary

                                    Rectangle {
                                        height: 4
                                        radius: 2
                                        color: {
                                            var ratio = modelData.used / (modelData.limit || 100);
                                            if (ratio >= 1.0) return Theme.red;
                                            if (ratio >= 0.8) return Theme.yellow;
                                            return Theme.green;
                                        }
                                        anchors.left: parent.left
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(4, parent.width * (modelData.used / (modelData.limit || 100)))
                                        
                                        Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                    }
                                }

                                Text {
                                    text: Math.round((modelData.used / (modelData.limit || 100)) * 100) + "%"
                                    font.pixelSize: 10
                                    font.family: "Outfit"
                                    font.bold: true
                                    color: {
                                        var ratio = modelData.used / (modelData.limit || 100);
                                        if (ratio >= 1.0) return Theme.red;
                                        if (ratio >= 0.8) return Theme.yellow;
                                        return Theme.green;
                                    }
                                    Layout.preferredWidth: 45
                                    horizontalAlignment: Text.AlignRight
                                }

                                Text {
                                    text: "Resets: " + modelData.reset
                                    font.pixelSize: 8
                                    font.family: "Outfit"
                                    color: Theme.fgDark
                                    Layout.preferredWidth: 125
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }

                // Divider line
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                    Layout.topMargin: 4
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "SESSION: " + ShellState.sessionElapsedText
                        font.pixelSize: 9
                        font.family: "Outfit"
                        color: Theme.fgMuted
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: "TOKENS: " + (ShellState.sessionTotalTokens).toLocaleString(Qt.locale(), "f", 0)
                        font.pixelSize: 9
                        font.family: "Outfit"
                        color: Theme.fgMuted
                    }
                }
            }
        }
    } // End of ColumnLayout

    // Model dropdown (Absolute positioned to roll up)
    Rectangle {
        visible: inputBarRoot.modelDropdownVisible
        anchors.bottom: inputBarRoot.top
        anchors.bottomMargin: 8
        anchors.left: inputBarRoot.left
        anchors.right: inputBarRoot.right
        
        implicitHeight: modelDropdownCol.implicitHeight + 12
        radius: 6
        color: Theme.bg
        border.color: Theme.border
        border.width: 1

        Column {
            id: modelDropdownCol
            anchors.fill: parent
            anchors.margins: 6
            spacing: 2

            // Section: Gemini
            Text {
                text: "GEMINI"
                font.pixelSize: 8; font.bold: true; font.family: "Outfit"
                font.letterSpacing: 1.0; color: Theme.fgDark
                leftPadding: 4; topPadding: 2
            }

            Repeater {
                model: inputBarRoot.geminiModels
                Rectangle {
                    required property string modelData
                    width: modelDropdownCol.width
                    height: 22; radius: 4
                    color: geminiItemHover.hovered ? Theme.bgTertiary : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 8
                        text: {
                            if (modelData === "auto-gemini-3") return "Auto (Gemini 3)";
                            return modelData;
                        }
                        font.pixelSize: 10; font.family: "Outfit"
                        color: ShellState.activeAiModel === ("gemini:" + modelData) ? Theme.red : Theme.fg
                    }

                    HoverHandler { id: geminiItemHover }
                    TapHandler {
                        onTapped: {
                            ShellState.activeAiModel = "gemini:" + parent.modelData;
                            inputBarRoot.modelDropdownVisible = false;
                        }
                    }
                }
            }

            // Section: Ollama
            Text {
                text: "OLLAMA (LOCAL)"
                font.pixelSize: 8; font.bold: true; font.family: "Outfit"
                font.letterSpacing: 1.0; color: Theme.fgDark
                leftPadding: 4; topPadding: 4
            }

            Repeater {
                model: inputBarRoot.ollamaModels
                Rectangle {
                    required property string modelData
                    width: modelDropdownCol.width
                    height: 22; radius: 4
                    color: ollamaItemHover.hovered ? Theme.bgTertiary : "transparent"

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        leftPadding: 8
                        text: modelData
                        font.pixelSize: 10; font.family: "Outfit"
                        color: ShellState.activeAiModel === ("ollama:" + modelData) ? Theme.red : Theme.fg
                    }

                    HoverHandler { id: ollamaItemHover }
                    TapHandler {
                        onTapped: {
                            ShellState.activeAiModel = "ollama:" + parent.modelData;
                            inputBarRoot.modelDropdownVisible = false;
                        }
                    }
                }
            }

            // No models fallback
            Text {
                visible: inputBarRoot.ollamaModels.length === 0
                text: "No local models found"
                font.pixelSize: 9; font.family: "Outfit"; font.italic: true
                color: Theme.fgDark
                leftPadding: 8
            }
        }
    }

    function sendMessage(): void {
        var text = inputField.text.trim();
        if (!text && inputBarRoot.attachments.length === 0) return;

        // Decoupled communication using signals
        AiService.userMessageAdded(ShellState.activeAiSession, text + (inputBarRoot.attachments.length > 0 ? "\n(Attached " + inputBarRoot.attachments.length + " files)" : ""));
        AiService.sendChat(ShellState.activeAiSession, ShellState.activeAiModel, text, inputBarRoot.attachments);
        
        // Clear input
        inputField.text = "";
        inputBarRoot.attachments = [];
    }
}
