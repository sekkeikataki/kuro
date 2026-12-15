import QtQuick
import "."

Item {
    id: sliderRoot
    implicitHeight: 24
    implicitWidth: 200

    property real from: 0.0
    property real to: 1.0
    property real value: 0.0
    
    signal moved(real val)

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 6
        radius: 3
        color: Theme.bgSecondary
        
        Rectangle {
            height: parent.height
            width: sliderRoot.to === sliderRoot.from ? 0 : Math.max(0, Math.min(parent.width, ((sliderRoot.value - sliderRoot.from) / (sliderRoot.to - sliderRoot.from)) * parent.width))
            color: Theme.red
            radius: 3
        }
    }
    
    Rectangle {
        id: handle
        anchors.verticalCenter: parent.verticalCenter
        x: sliderRoot.to === sliderRoot.from ? 0 : Math.max(0, Math.min(parent.width - width, ((sliderRoot.value - sliderRoot.from) / (sliderRoot.to - sliderRoot.from)) * parent.width - width / 2))
        width: 16
        height: 16
        radius: 8
        color: "white"
        border.color: Theme.border
        border.width: 1
    }
    
    MouseArea {
        anchors.fill: parent
        preventStealing: true
        
        function handleMouse(mouse) {
            let pos = Math.max(0, Math.min(1, mouse.x / width))
            let val = sliderRoot.from + pos * (sliderRoot.to - sliderRoot.from)
            sliderRoot.moved(val)
        }
        
        onPressed: (mouse) => handleMouse(mouse)
        onPositionChanged: (mouse) => handleMouse(mouse)
    }
}
