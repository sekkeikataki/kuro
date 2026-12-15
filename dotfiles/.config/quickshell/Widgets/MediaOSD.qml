import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire
import "../Modules"
import "../Services"

PanelWindow {
    id: mediaOsd

    anchors {
        bottom: true
    }
    margins {
        bottom: 64
    }
    implicitWidth: 280
    implicitHeight: 62

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-osd"

    visible: ShellState.osdVisible
    color: "transparent"

    // Track PipeWire default sink natively for instant zero-lag volume OSD
    property bool initialized: false
    property real lastVol: -1
    property bool lastMuted: false

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sinkAudio: Pipewire.defaultAudioSink ? Pipewire.defaultAudioSink.audio : null

    Connections {
        target: mediaOsd.sinkAudio
        function onVolumeChanged() {
            if (!mediaOsd.sinkAudio) return
            var v = mediaOsd.sinkAudio.volume
            if (!mediaOsd.initialized) {
                mediaOsd.lastVol = v
                mediaOsd.initialized = true
                return
            }
            if (Math.abs(v - mediaOsd.lastVol) > 0.005) {
                mediaOsd.lastVol = v
                var muted = mediaOsd.sinkAudio.muted
                var icon = muted ? "󰖁" : (v > 0.65 ? "󰕾" : (v > 0.25 ? "󰖀" : "󰕿"))
                ShellState.showOsd(icon, "Volume", v, muted)
            }
        }
        function onMutedChanged() {
            if (!mediaOsd.sinkAudio) return
            var m = mediaOsd.sinkAudio.muted
            if (!mediaOsd.initialized) {
                mediaOsd.lastMuted = m
                mediaOsd.initialized = true
                return
            }
            if (m !== mediaOsd.lastMuted) {
                mediaOsd.lastMuted = m
                var v = mediaOsd.sinkAudio.volume
                ShellState.showOsd(m ? "󰖁" : "󰕾", m ? "Muted" : "Volume", v, m)
            }
        }
    }

    Timer {
        interval: 1200
        running: true
        onTriggered: {
            if (mediaOsd.sinkAudio) {
                mediaOsd.lastVol = mediaOsd.sinkAudio.volume
                mediaOsd.lastMuted = mediaOsd.sinkAudio.muted
            }
            mediaOsd.initialized = true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.surfaceBg
        border.color: ShellState.osdMuted ? Theme.fgDark : Theme.accentGlow
        border.width: Theme.borderWidth

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            spacing: 14

            Rectangle {
                width: 34
                height: 34
                radius: Theme.radiusSmall
                color: ShellState.osdMuted ? Theme.surfaceTertiary : Theme.redBg
                border.color: ShellState.osdMuted ? Theme.border : Theme.red
                border.width: 1

                Text {
                    anchors.centerIn: parent
                    text: ShellState.osdIcon
                    font.pixelSize: 17
                    font.family: Theme.monoFont
                    color: ShellState.osdMuted ? Theme.fgMuted : Theme.red
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: ShellState.osdLabel
                        font.pixelSize: 11
                        font.bold: true
                        font.family: Theme.fontFamily
                        color: Theme.fg
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: ShellState.osdMuted ? "MUTED" : Math.round(ShellState.osdValue * 100) + "%"
                        font.pixelSize: 11
                        font.bold: true
                        font.family: Theme.monoFont
                        color: ShellState.osdMuted ? Theme.fgMuted : Theme.red
                    }
                }

                // Smooth progress bar
                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: Theme.surfaceTertiary
                    clip: true

                    Rectangle {
                        height: parent.height
                        width: Math.max(0, Math.min(parent.width, parent.width * Math.min(1.0, ShellState.osdValue)))
                        radius: 3
                        color: ShellState.osdMuted ? Theme.fgDark : Theme.red

                        Behavior on width {
                            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                        }
                    }
                }
            }
        }
    }
}
