pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property bool enabled: false
    property var bars: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    property Process cavaProc: Process {
        running: root.enabled
        command: [
            "bash", "-c",
            "command -v cava >/dev/null 2>&1 || exit 0; " +
            "CFG=$(mktemp /tmp/qs-cava.XXXXXX); " +
            "trap 'rm -f \"$CFG\"' EXIT; " +
            "cat > \"$CFG\" <<'EOF'\n" +
            "[general]\nframerate = 30\nbars = 10\nsensitivity = 100\nautosens = 1\n" +
            "[input]\nmethod = pipewire\nsource = auto\n" +
            "[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = 100\nbar_delimiter = 59\n" +
            "[smoothing]\nnoise_reduction = 55\n" +
            "EOF\n" +
            "exec cava -p \"$CFG\""
        ]
        stdout: SplitParser {
            onRead: (line) => {
                var parts = line.trim().split(";")
                if (parts.length >= 10) {
                    var next = []
                    for (var i = 0; i < 10; i++) {
                        var v = parseInt(parts[i])
                        next.push(isNaN(v) ? 0 : Math.max(0, Math.min(100, v)))
                    }
                    root.bars = next
                }
            }
        }
    }
}
