import QtQuick
import QtQuick.Controls.Basic
import "../../Modules"

// Reusable scrollable wrapper for settings pages.
// Usage: place all page content as children of this item.
// The scrollbar only appears when content exceeds the visible area.
Flickable {
    id: scrollablePage
    anchors.fill: parent
    contentHeight: contentColumn.childrenRect.height + 40
    contentWidth: width
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickDeceleration: 4000     // faster, snappier scrolling
    maximumFlickVelocity: 5000

    // Wheel scroll multiplier for faster feel
    WheelHandler {
        onWheel: (event) => {
            let delta = event.angleDelta.y / 8  // degrees
            scrollablePage.contentY = Math.max(0,
                Math.min(scrollablePage.contentY - delta * 3,
                         scrollablePage.contentHeight - scrollablePage.height))
        }
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    // Content container — all children are placed here
    Item {
        id: contentColumn
        width: parent.width
        height: childrenRect.height
    }

    // Styled scrollbar
    ScrollBar.vertical: ScrollBar {
        id: vbar
        policy: scrollablePage.contentHeight > scrollablePage.height
                ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        width: 5

        contentItem: Rectangle {
            radius: 3
            color: vbar.pressed ? "#dc2626" : (vbar.hovered ? "#ef4444" : "#7f1d1d")
            opacity: vbar.active ? 1.0 : 0.6
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        background: Rectangle {
            radius: 3
            color: "#1a1a1a"
            opacity: 0.6
        }
    }

    default property alias content: contentColumn.data
}
