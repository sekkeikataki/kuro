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
    Launcher {
        id: launcherWidget
    }
    WallpaperPicker {}
    WindowOverview {}
    Dock {}
    NotificationOSD {}
    MediaOSD {}
    NotificationCenter {}
    SessionMenu {}
    SystemMonitor {}

    IpcHandler {
        target: "shell"

        function reload_now(): void {
            Quickshell.reload(true);
        }

        function toggleLauncher(): void {
            ShellState.launcherVisible = !ShellState.launcherVisible;
        }

        function openLauncherApps(): void {
            ShellState.launcherVisible = true;
            launcherWidget.activeTab = "app";
            launcherWidget.filterResults();
        }

        function toggleSystemMonitor(): void {
            ShellState.systemMonitorVisible = !ShellState.systemMonitorVisible;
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

        function toggleSettings(): void {
            ShellState.settingsVisible = !ShellState.settingsVisible;
        }

        function toggleWallpaperPicker(): void {
            ShellState.wallpaperPickerVisible = !ShellState.wallpaperPickerVisible;
        }

        function toggleWindowOverview(): void {
            ShellState.windowOverviewVisible = !ShellState.windowOverviewVisible;
        }

        function setSettingsPage(pageName: string): void {
            ShellState.settingsVisible = true;
            settingsWindow.navigateTo(pageName);
        }

        function showOsd(icon: string, label: string, value: real, muted: bool): void {
            ShellState.showOsd(icon, label, value, muted);
        }

        function closeAll(): void {
            ShellState.controlCenterVisible = false;
            ShellState.launcherVisible = false;
            ShellState.sessionMenuVisible = false;
            ShellState.notificationCenterVisible = false;
            ShellState.settingsVisible = false;
            ShellState.systemMonitorVisible = false;
            ShellState.wallpaperPickerVisible = false;
            ShellState.windowOverviewVisible = false;
        }
    }
}
