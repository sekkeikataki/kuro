import QtQuick
import QtQuick.Layouts
import "../../Modules"
import "../../Services"

Item {
    id: root

    Flickable {
        id: pageFlickable
        anchors.fill: parent
        contentHeight: pageCol.implicitHeight + 40
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        maximumFlickVelocity: 6000

        ColumnLayout {
            id: pageCol
            width: parent.width
            anchors.topMargin: 8
            anchors.top: parent.top
            spacing: 24

        Text {
            text: "Shell Components"
            font.pixelSize: 14
            font.bold: true
            color: Theme.fg
            font.family: Theme.fontFamily
        }

        // Toggle Bar
        Rectangle {
            Layout.fillWidth: true
            height: 60
            radius: 10
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                
                Column {
                    Layout.fillWidth: true
                    Text { text: "Main Desktop Bar"; font.pixelSize: 13; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Toggle the visibility of the top status bar"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                }

                Rectangle {
                    width: 44
                    height: 24
                    radius: 12
                    color: ShellState.barVisible ? Theme.redBg : Theme.bgSecondary
                    border.color: ShellState.barVisible ? Theme.red : Theme.border
                    border.width: 1

                    Rectangle {
                        x: ShellState.barVisible ? 22 : 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20
                        radius: 10
                        color: ShellState.barVisible ? Theme.red : Theme.fgDark
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }

                    TapHandler { onTapped: ShellState.barVisible = !ShellState.barVisible }
                }
            }
        }

        // YOLO Mode Toggle
        Rectangle {
            Layout.fillWidth: true
            height: 60
            radius: 10
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.margins: 16
                
                Column {
                    Layout.fillWidth: true
                    Text { text: "AI YOLO Mode"; font.pixelSize: 13; font.bold: true; color: Theme.fg; font.family: Theme.fontFamily }
                    Text { text: "Enable autonomous AI decision making"; font.pixelSize: 10; color: Theme.fgMuted; font.family: Theme.fontFamily }
                }

                Rectangle {
                    width: 44
                    height: 24
                    radius: 12
                    color: ShellState.aiAutonomous ? Theme.redBg : Theme.bgSecondary
                    border.color: ShellState.aiAutonomous ? Theme.red : Theme.border
                    border.width: 1

                    Rectangle {
                        x: ShellState.aiAutonomous ? 22 : 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20
                        height: 20
                        radius: 10
                        color: ShellState.aiAutonomous ? Theme.red : Theme.fgDark
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }

                    TapHandler { onTapped: ShellState.aiAutonomous = !ShellState.aiAutonomous }
                }
            }
        }

        Item { height: 20 }
        }
    }
    // Smooth Scrollbar with coordinate-mapping drag physics

    Scrollbar {

        target: pageFlickable

        topMargin: 80

    }
}
