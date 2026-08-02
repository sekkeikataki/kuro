import QtQuick
import QtQuick.Layouts
import "../../Modules"

// Individual chat message bubble with WhatsApp-style alignment
Item {
    id: bubbleRoot

    property string role: "user"
    property string content: ""
    property var toolCalls: []
    property bool isStreaming: false

    width: parent ? parent.width : 0
    implicitHeight: bubbleContainer.implicitHeight + 4

    Rectangle {
        id: bubbleContainer
        
        anchors.right: role === "user" ? parent.right : undefined
        anchors.left: role !== "user" ? parent.left : undefined
        
        width: Math.min(parent.width * 0.85, bubbleLayout.implicitWidth + 32)
        implicitHeight: bubbleLayout.implicitHeight + 24
        
        radius: 12
        color: {
            if (role === "user") return Theme.bgTertiary;
            if (role === "error") return "#2d0a0a";
            return Theme.bgSecondary;
        }
        
        border.color: {
            if (role === "user") return "#333";
            if (role === "error") return Theme.red;
            return Theme.border;
        }
        border.width: 1

        ColumnLayout {
            id: bubbleLayout
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Role label
            Text {
                text: {
                    if (role === "user") return "YOU";
                    if (role === "error") return "ERROR";
                    return "AI";
                }
                font.pixelSize: 8
                font.bold: true
                font.family: "Outfit"
                font.letterSpacing: 1.0
                color: (role === "user") ? Theme.fgMuted : Theme.red
                horizontalAlignment: role === "user" ? Text.AlignRight : Text.AlignLeft
                Layout.fillWidth: true
            }

            // Tool Calls Section
            Column {
                Layout.fillWidth: true
                spacing: 6
                visible: bubbleRoot.toolCalls && bubbleRoot.toolCalls.length > 0

                Repeater {
                    model: bubbleRoot.toolCalls

                    Rectangle {
                        id: toolCallItem
                        width: parent.width
                        implicitHeight: toolHeader.height + (expanded ? toolDetails.implicitHeight + 10 : 0)
                        color: Theme.bgTertiary
                        border.color: Theme.border
                        border.width: 1
                        radius: 6
                        clip: true

                        property bool expanded: false

                        Column {
                            width: parent.width
                            spacing: 0

                            // Header
                            Rectangle {
                                id: toolHeader
                                width: parent.width
                                height: 32
                                color: "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 6

                                    Text {
                                        text: {
                                            var n = modelData.name || "";
                                            if (n.indexOf("file") !== -1) return "📄";
                                            if (n.indexOf("dir") !== -1 || n.indexOf("list") !== -1) return "📁";
                                            if (n.indexOf("search") !== -1 || n.indexOf("grep") !== -1) return "🔍";
                                            if (n.indexOf("command") !== -1 || n.indexOf("run") !== -1) return "💻";
                                            return "🛠️";
                                        }
                                        font.pixelSize: 12
                                    }

                                    Text {
                                        text: modelData.name || "Using Tool"
                                        font.pixelSize: 11
                                        font.family: "Outfit"
                                        font.bold: true
                                        color: Theme.fg
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: toolCallItem.expanded ? "▲" : "▼"
                                        font.pixelSize: 8
                                        color: Theme.fgMuted
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: toolCallItem.expanded = !toolCallItem.expanded
                                }
                            }

                            // Details
                            Column {
                                id: toolDetails
                                width: parent.width
                                visible: toolCallItem.expanded
                                padding: 8
                                spacing: 6

                                Rectangle { width: parent.width; height: 1; color: Theme.border }

                                Text {
                                    width: parent.width - 16
                                    text: JSON.stringify(modelData.params, null, 2)
                                    font.pixelSize: 9
                                    font.family: "JetBrains Mono"
                                    color: Theme.fgMuted
                                    wrapMode: Text.Wrap
                                }

                                Column {
                                    width: parent.width
                                    visible: !!modelData.output
                                    spacing: 4
                                    Text {
                                        width: parent.width - 16
                                        text: (modelData.output || "").toString()
                                        font.pixelSize: 9
                                        font.family: "JetBrains Mono"
                                        color: Theme.fg
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 10
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Message content
            Text {
                Layout.fillWidth: true
                text: bubbleRoot.content || (bubbleRoot.isStreaming ? "" : "...")
                font.pixelSize: 12
                font.family: "Outfit"
                color: role === "error" ? Theme.red : Theme.fg
                wrapMode: Text.WordWrap
                textFormat: Text.MarkdownText
                lineHeight: 1.3
                horizontalAlignment: role === "user" ? Text.AlignRight : Text.AlignLeft
            }

            // Streaming indicator
            Row {
                visible: bubbleRoot.isStreaming
                spacing: 4
                Layout.alignment: role === "user" ? Qt.AlignRight : Qt.AlignLeft
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 4; height: 4; radius: 2
                        color: Theme.red
                        opacity: 0.3

                        SequentialAnimation on opacity {
                            running: bubbleRoot.isStreaming
                            loops: Animation.Infinite
                            PauseAnimation { duration: index * 150 }
                            NumberAnimation { to: 1.0; duration: 300 }
                            NumberAnimation { to: 0.3; duration: 300 }
                            PauseAnimation { duration: (2 - index) * 150 }
                        }
                    }
                }
            }
        }
    }
}
