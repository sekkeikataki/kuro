pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: aiService

    readonly property string orchestratorPath: "/home/sekkei/.config/quickshell/scripts/ai/orchestrator.py";

    // Store Timer as a property because QtObject doesn't have a default property for children
    property Timer restartTimer: Timer {
        interval: 1000
        onTriggered: backendProcess.running = true
    }

    property Process backend: Process {
        id: backendProcess
        command: ["python3", aiService.orchestratorPath]
        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: data => {
                if (!data.trim()) return;
                try {
                    console.error("DEBUG: Raw data from backend:", data); var msg = JSON.parse(data);
                    aiService.handleResponse(msg);
                } catch(e) {
                    console.error("AiService: failed to parse backend response:", data);
                }
            }
        }
        
        onRunningChanged: if (!running) restartTimer.start()
    }

    property var ollamaModels: []
    property var geminiModels: ["auto-gemini-3", "gemini-3-flash-preview", "gemini-3.1-pro", "gemini-3.1-flash", "gemini-2.5-flash"]

    signal chunkReceived(string session, string content)
    signal agentEventReceived(string session, var event)
    signal responseComplete(string session)
    signal sessionListReceived(var sessions)
    signal sessionDataReceived(var sessionData)
    signal userMessageAdded(string session, string text)
    signal errorOccurred(string message)
    signal backendReady()
    signal usageStatsReceived(var stats)

    function handleResponse(msg: var): void {
        var t = msg.type;
        if (t === "ready") {
            backendReady();
            requestModelList();
            requestSessionList();
            loadSession(ShellState.activeAiSession);
        } else if (t === "agent_event") {
            agentEventReceived(msg.session, msg.event);
            var evs = ShellState.agentEvents;
            evs.push(msg.event);
            if (evs.length > 500) evs.shift();
            ShellState.agentEvents = evs.slice();
        } else if (t === "chunk") {
            chunkReceived(msg.session, msg.content);
        } else if (t === "done") {
            responseComplete(msg.session);
            if (msg.stats) usageStatsReceived(msg.stats);
        } else if (t === "session_list") {
            sessionListReceived(msg.sessions);
        } else if (t === "session_data") {
            sessionDataReceived(msg.session);
            if (msg.session && msg.session.stats) {
                usageStatsReceived(msg.session.stats);
            }
        } else if (t === "usage_stats") {
            if (msg.stats) usageStatsReceived(msg.stats);
        } else if (t === "model_list") {
            aiService.ollamaModels = msg.ollama || [];
            aiService.geminiModels = msg.gemini;
        } else if (t === "error") {
            errorOccurred(msg.message);
        } else if (t === "session_created") {
            requestSessionList();
        }
    }

    function sendRequest(obj: var): void {
        if (backendProcess.running) backendProcess.write(JSON.stringify(obj) + "\n");
    }

    function sendChat(session: string, model: string, message: string, attachments: var): void {
        ShellState.agentEvents = [];
        sendRequest({
            type: "chat",
            session: session,
            model: model,
            message: message, attachments: attachments,
            autonomous: ShellState.aiAutonomous
        });
    }

    function requestSessionList(): void {
        sendRequest({type: "session", action: "list"});
    }

    function createSession(name: string, model: string): void {
        sendRequest({type: "session", action: "create", name: name, model: model});
    }

    function loadSession(name: string): void {
        sendRequest({type: "session", action: "load", name: name});
    }

    function requestStats(name: string): void {
        sendRequest({type: "session", action: "stats", name: name});
    }

    function requestModelList(): void {
        sendRequest({type: "session", action: "models"});
    }
}
