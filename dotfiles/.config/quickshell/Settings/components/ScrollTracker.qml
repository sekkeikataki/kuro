import QtQuick

// Pure QtQuick scrollbar that attaches to a Flickable.
// Usage:
//   ScrollTracker {
//       target: myFlickable
//   }
// Place this INSIDE the same parent as the Flickable (sibling, anchored right edge).
Item {
    id: scrollBar

    // The Flickable this scrollbar controls
    property Flickable target: null

    visible: target && target.contentHeight > target.height
    width: 6

    anchors.top: target ? target.top : undefined
    anchors.bottom: target ? target.bottom : undefined
    anchors.right: target ? target.right : undefined

    // Track (background)
    Rectangle {
        anchors.fill: parent
        radius: 3
        color: "#111111"
        opacity: 0.5
    }

    // Thumb
    Rectangle {
        id: thumb
        width: parent.width
        radius: 3

        property real ratio: target
            ? Math.min(1.0, target.height / target.contentHeight)
            : 1.0

        height: Math.max(24, scrollBar.height * ratio)

        y: target && target.contentHeight > target.height
            ? (target.contentY / (target.contentHeight - target.height)) * (scrollBar.height - height)
            : 0

        color: dragArea.pressed ? "#dc2626"
             : dragArea.containsMouse ? "#ef4444"
             :                          "#7f1d1d"
        opacity: dragArea.containsMouse || dragArea.pressed ? 1.0 : 0.6

        Behavior on color   { ColorAnimation  { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor

            property real startY: 0
            property real startContentY: 0

            onPressed: (mouse) => {
                startY = mapToItem(scrollBar, mouse.x, mouse.y).y
                startContentY = target.contentY
            }

            onPositionChanged: (mouse) => {
                if (!pressed || !target) return
                let trackRange = scrollBar.height - thumb.height
                if (trackRange <= 0) return
                let currentY = mapToItem(scrollBar, mouse.x, mouse.y).y
                let delta = currentY - startY
                let scrollRange = target.contentHeight - target.height
                let newContentY = startContentY + delta * (scrollRange / trackRange)
                target.contentY = Math.max(0, Math.min(scrollRange, newContentY))
            }
        }
    }
}
