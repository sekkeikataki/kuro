pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property int cpu: 0
    property int ram: 0
    property int cpuTemp: 0
    property int gpu: 0
    property int gpuTemp: 0
    property int gpuHotspot: 0
    property int battery: 0
    property bool batteryCharging: false

    property Process monitorProcess: Process {
        command: ["sh", "-c", "exec \"$HOME/.config/quickshell/scripts/sys_monitor.sh\""]
        running: true
        
        stdout: SplitParser {
            onRead: data => {
                var line = data.trim()
                if (line === "") return
                try {
                    var obj = JSON.parse(line)
                    root.cpu = obj.cpu
                    root.ram = obj.ram
                    root.cpuTemp = obj.cpu_temp
                    root.gpu = obj.gpu
                    root.gpuTemp = obj.gpu_temp
                    root.gpuHotspot = obj.gpu_hotspot ?? 0
                    root.battery = obj.battery ?? 0
                    root.batteryCharging = (obj.battery_charging === 1)
                } catch (e) {}
            }
        }
    }
}
