import QtQuick
import QtQuick.Controls.Basic
import "../../Modules"

// Styled vertical ScrollBar for Settings pages.
// Usage: attach as ScrollBar.vertical to a ListView or Flickable.
ScrollBar {
    id: control
    policy: ScrollBar.AsNeeded
    width: 6
    minimumSize: 0.05

    contentItem: Rectangle {
        radius: 3
        color: control.pressed ? "#dc2626"
             : control.hovered ? "#ef4444"
             :                   "#7f1d1d"
        opacity: control.active ? 1.0 : 0.55
        Behavior on color   { ColorAnimation  { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    background: Rectangle {
        radius: 3
        color: "#111111"
        opacity: 0.5
    }
}
