import QtQuick
import QtQuick.Layouts
import "."

Rectangle {
    id: root
    property string title: ""
    property string statusText: ""
    property bool active: false
    property string icon: ""
    property bool available: true
    signal toggled()

    Layout.fillWidth: true
    height: 80
    radius: 12
    color: Theme.bgTertiary
    border.color: !root.available ? Theme.border : (root.active ? (root.title === "UFW Firewall" ? Theme.green : Theme.red) : Theme.border)
    border.width: 1
    opacity: root.available ? 1.0 : 0.4

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 16

        Rectangle {
            width: 44
            height: 44
            radius: 22
            color: root.active ? Theme.redBg : Theme.bgSecondary
            
            Text {
                anchors.centerIn: parent
                text: root.icon
                font.pixelSize: 20
                color: root.active ? Theme.red : Theme.fgMuted
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text { 
                text: root.title
                font.pixelSize: 13
                font.bold: true
                color: Theme.fg
                font.family: "Outfit"
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text { 
                text: root.statusText
                font.pixelSize: 10
                font.bold: true
                color: root.active ? (root.title === "UFW Firewall" ? Theme.green : Theme.fg) : Theme.fgMuted
                font.family: "Outfit" 
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        // Toggle Switch
        Rectangle {
            width: 40
            height: 20
            radius: 10
            color: root.active ? Theme.redBg : Theme.bgSecondary
            border.color: root.active ? Theme.red : Theme.border
            border.width: 1

            Rectangle {
                x: root.active ? 22 : 2
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                radius: 8
                color: root.active ? Theme.red : Theme.fgDark
                Behavior on x { NumberAnimation { duration: 150 } }
            }
        }
    }

    TapHandler {
        enabled: root.available
        onTapped: root.toggled()
    }
}
