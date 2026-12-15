import QtQuick
import "."

Item {
    id: root
    
    required property Flickable target
    property Item anchorItem: target
    property real topMargin: 0
    property real bottomMargin: 0
    property real rightMargin: 0

    visible: target.contentHeight > target.height
    width: 6
    anchors.right: anchorItem.right
    anchors.rightMargin: rightMargin
    anchors.top: anchorItem.top
    anchors.topMargin: topMargin
    anchors.bottom: anchorItem.bottom
    anchors.bottomMargin: bottomMargin
    z: 10

    // Subtle background track
    Rectangle {
        anchors.fill: parent
        radius: 3
        color: "#111111"
        opacity: 0.4
    }

    // Scrollbar Thumb
    Rectangle {
        id: thumb
        width: 6
        radius: 3
        
        property real ratio: target.height / Math.max(1, target.contentHeight)
        height: Math.max(24, parent.height * ratio)
        
        y: target.contentHeight > target.height
            ? (target.contentY / (target.contentHeight - target.height)) * (parent.height - height)
            : 0

        color: dragArea.pressed ? Theme.red : dragArea.containsMouse ? Qt.lighter(Theme.red, 1.2) : Theme.border
        opacity: dragArea.containsMouse || dragArea.pressed ? 1.0 : 0.65

        Behavior on color   { ColorAnimation  { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor
            
            property real startY: 0
            property real startCY: 0

            onPressed: (e) => {
                // Ensure we stop any active smooth wheel animation if the user grabs the thumb
                scrollAnimation.stop()
                startY = mapToItem(thumb.parent, e.x, e.y).y
                startCY = root.target.contentY
            }

            onPositionChanged: (e) => {
                if (!pressed) return
                let sr = root.target.contentHeight - root.target.height
                let tr = thumb.parent.height - thumb.height
                if (tr <= 0) return
                
                let currentY = mapToItem(thumb.parent, e.x, e.y).y
                root.target.contentY = Math.max(0, Math.min(sr, startCY + (currentY - startY) * (sr / tr)))
            }
        }
    }

    // Smooth browser-like mouse wheel scrolling animation
    NumberAnimation {
        id: scrollAnimation
        target: root.target ? root.target : null
        property: "contentY"
        duration: 200
        easing.type: Easing.OutQuad
    }

    // Dynamically-parented MouseArea that intercepts and smooths wheel scrolling
    MouseArea {
        id: smoothScrollArea
        parent: root.target ? root.target : null
        anchors.fill: parent
        
        // Disable intercepting any pointer clicks/presses so that children remain 100% responsive
        acceptedButtons: Qt.NoButton
        
        onWheel: (wheel) => {
            let step = 120 // standard web browser step (in pixels)
            
            // If the smooth scroll animation is already in flight, accumulate target from its end position
            let currentTarget = scrollAnimation.running ? scrollAnimation.to : root.target.contentY
            let newTarget = currentTarget - (wheel.angleDelta.y / 120) * step
            
            // Clamp target to valid boundaries
            let maxContentY = root.target.contentHeight - root.target.height
            newTarget = Math.max(0, Math.min(maxContentY, newTarget))
            
            // Trigger animation
            scrollAnimation.stop()
            scrollAnimation.to = newTarget
            scrollAnimation.start()
            
            // Consume the wheel event to bypass the default sluggish scroll physics
            wheel.accepted = true
        }
    }
}
