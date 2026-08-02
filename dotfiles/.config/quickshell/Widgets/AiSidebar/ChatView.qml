import QtQuick
import QtQuick.Layouts
import "../../Services"
import "../../Modules"

Rectangle {
    id: chatViewRoot
    color: "transparent"
    property var messages: []
    property string streamingContent: ""
    property var currentToolCalls: []
    property bool isStreaming: false

    Connections {
        target: AiService
        function onUserMessageAdded(session, text) { if (session === ShellState.activeAiSession) addUserMessage(text) }
        function onAgentEventReceived(session, event) {
            if (session !== ShellState.activeAiSession) return;
            chatViewRoot.isStreaming = true;
            if (event.type === "text") chatViewRoot.streamingContent += event.content;
            else if (event.type === "tool_call") {
                var tc = chatViewRoot.currentToolCalls.slice();
                tc.push({id: event.id, name: event.name, params: event.params, status: "running", output: ""});
                chatViewRoot.currentToolCalls = tc;
            } else if (event.type === "tool_result") {
                var tc = chatViewRoot.currentToolCalls.slice();
                for (var i = 0; i < tc.length; i++) {
                    if (tc[i].id === event.id) {
                        tc[i].status = event.status;
                        tc[i].output = (event.output || "Success").toString();
                        break;
                    }
                }
                chatViewRoot.currentToolCalls = tc;
            }
            scrollToBottom();
        }
        function onResponseComplete(session) {
            if (session !== ShellState.activeAiSession) return;
            if (chatViewRoot.streamingContent.trim() !== "" || chatViewRoot.currentToolCalls.length > 0) {
                var newMsgs = chatViewRoot.messages.slice();
                newMsgs.push({role: "assistant", content: chatViewRoot.streamingContent, tool_calls: chatViewRoot.currentToolCalls});
                chatViewRoot.messages = newMsgs;
            }
            chatViewRoot.streamingContent = "";
            chatViewRoot.currentToolCalls = [];
            chatViewRoot.isStreaming = false;
            scrollToBottom();
        }
        function onSessionDataReceived(sessionData) {
            if (sessionData.name === ShellState.activeAiSession) {
                chatViewRoot.messages = sessionData.messages || [];
                chatViewRoot.streamingContent = "";
                chatViewRoot.currentToolCalls = [];
                chatViewRoot.isStreaming = false;
                scrollToBottom();
            }
        }
        function onErrorOccurred(message) {
            var newMsgs = chatViewRoot.messages.slice();
            newMsgs.push({role: "error", content: message});
            chatViewRoot.messages = newMsgs;
            chatViewRoot.isStreaming = false;
            scrollToBottom();
        }
    }

    function addUserMessage(text) {
        var newMsgs = chatViewRoot.messages.slice();
        newMsgs.push({role: "user", content: text});
        chatViewRoot.messages = newMsgs;
        scrollToBottom();
    }

    function scrollToBottom() { Qt.callLater(() => chatFlickable.contentY = Math.max(0, chatFlickable.contentHeight - chatFlickable.height)) }

    Flickable {
        id: chatFlickable; anchors.fill: parent; anchors.margins: 10; contentHeight: messageColumn.height; clip: true
        flickableDirection: Flickable.VerticalFlick; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: messageColumn; width: parent.width; spacing: 12
            Repeater {
                model: chatViewRoot.messages
                MessageBubble {
                    required property var modelData; required property int index
                    width: messageColumn.width; role: modelData.role; content: modelData.content; toolCalls: modelData.tool_calls || []
                }
            }
            MessageBubble {
                visible: chatViewRoot.isStreaming; width: messageColumn.width; role: "assistant"
                content: chatViewRoot.streamingContent; toolCalls: chatViewRoot.currentToolCalls; isStreaming: true
            }
        }
    }
}
