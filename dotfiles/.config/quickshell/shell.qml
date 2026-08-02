import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import "Widgets"
import "Settings"
import "Services"
import "Modules"

ShellRoot {
    Instantiator {
        model: Quickshell.screens
        delegate: Bar {
            screen: modelData
        }
    }
    ControlCenter {}
    SettingsWindow {
        id: settingsWindow
    }
    Launcher {}
    NotificationOSD {}
    NotificationCenter {}
    SessionMenu {}
    SystemMonitor {}
    AiSidebar {}

    IpcHandler {
        target: "shell"

        function reload_now(): void {
            Quickshell.reload(true);
        }

        function toggleLauncher(): void {
            ShellState.launcherVisible = !ShellState.launcherVisible;
        }

        function toggleControlCenter(): void {
            ShellState.controlCenterVisible = !ShellState.controlCenterVisible;
        }

        function toggleNotificationCenter(): void {
            ShellState.notificationCenterVisible = !ShellState.notificationCenterVisible;
        }

        function toggleSessionMenu(): void {
            ShellState.sessionMenuVisible = !ShellState.sessionMenuVisible;
        }

        function toggleAiSidebar(): void {
            ShellState.aiSidebarVisible = !ShellState.aiSidebarVisible;
        }

        function toggleSettings(): void {
            ShellState.settingsVisible = !ShellState.settingsVisible;
        }

        function setSettingsPage(pageName: string): void {
            ShellState.settingsVisible = true;
            settingsWindow.activePage = pageName;
        }

        function closeAll(): void {
            ShellState.controlCenterVisible = false;
            ShellState.launcherVisible = false;
            ShellState.sessionMenuVisible = false;
            ShellState.notificationCenterVisible = false;
            ShellState.aiSidebarVisible = false;
            ShellState.settingsVisible = false;
        }
    }
}
