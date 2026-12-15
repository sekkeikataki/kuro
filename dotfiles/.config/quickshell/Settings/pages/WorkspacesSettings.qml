import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../Modules"
import "../../Services"

Item {
    id: root

    property var monitorsList: []
    property var assignments: ({})
    property var monitorCards: ({})
    property string statusMessage: ""
    property int dragWorkspace: 0
    property point dragPosition: Qt.point(0, 0)
    property string dragTarget: ""

    function refresh() {
        query.running = false
        query.running = true
    }

    function assign(workspace, monitor) {
        setter.running = false
        setter.command = ["python3", "/home/sekkei/.config/quickshell/scripts/workspace_router.py", "set", workspace.toString(), monitor]
        setter.running = true
        statusMessage = monitor ? "Workspace " + workspace + " locked to " + monitor : "Workspace " + workspace + " unlocked"
    }

    function targetAt(position) {
        for (var i = 0; i < monitorsList.length; i++) {
            var name = monitorsList[i].name
            var card = monitorCards[name]
            if (card) {
                var local = card.mapFromItem(root, position.x, position.y)
                if (local.x >= 0 && local.x <= card.width && local.y >= 0 && local.y <= card.height)
                    return name
            }
        }
        var free = unassignedCard.mapFromItem(root, position.x, position.y)
        if (free.x >= 0 && free.x <= unassignedCard.width && free.y >= 0 && free.y <= unassignedCard.height)
            return ""
        return null
    }

    function updateDrag(mouseArea, x, y) {
        dragPosition = mouseArea.mapToItem(root, x, y)
        dragTarget = targetAt(dragPosition)
    }

    function finishDrag(position) {
        var target = targetAt(position)
        if (target !== null)
            assign(dragWorkspace, target)
    }

    Process {
        id: query
        command: ["python3", "/home/sekkei/.config/quickshell/scripts/workspace_router.py", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(text)
                    root.monitorsList = data.monitors
                    root.assignments = data.assignments
                } catch (error) {
                    root.statusMessage = "Could not read monitor assignments"
                }
            }
        }
    }

    Process {
        id: setter
        onRunningChanged: if (!running) refreshTimer.restart()
    }

    Timer {
        id: refreshTimer
        interval: 150
        onTriggered: root.refresh()
    }

    Timer {
        interval: 3000
        running: root.statusMessage !== ""
        onTriggered: root.statusMessage = ""
    }

    Component {
        id: workspaceChip

        Rectangle {
            id: chip
            property int workspaceId: 1
            property bool assigned: root.assignments[workspaceId.toString()] !== undefined
            width: 42
            height: 36
            radius: 7
            color: assigned ? Theme.redBg : Theme.bgSecondary
            border.color: assigned ? Theme.red : Theme.border
            border.width: 1
            opacity: root.dragWorkspace === workspaceId ? 0.3 : 1

            Text {
                anchors.centerIn: parent
                text: chip.workspaceId
                color: chip.assigned ? Theme.fg : Theme.fgMuted
                font.family: Theme.fontFamily
                font.pixelSize: 13
                font.bold: true
            }

            MouseArea {
                id: chipMouse
                anchors.fill: parent
                preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: mouse => {
                    root.dragWorkspace = 0
                    root.dragPosition = mapToItem(root, mouse.x, mouse.y)
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return
                    if (root.dragWorkspace === 0)
                        root.dragWorkspace = chip.workspaceId
                    root.updateDrag(chipMouse, mouse.x, mouse.y)
                }
                onReleased: mouse => {
                    if (root.dragWorkspace !== 0)
                        root.finishDrag(mapToItem(root, mouse.x, mouse.y))
                    root.dragWorkspace = 0
                    root.dragTarget = ""
                }
                onCanceled: {
                    root.dragWorkspace = 0
                    root.dragTarget = ""
                }
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentHeight: pageColumn.implicitHeight + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: pageColumn
            width: parent.width
            spacing: 18

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text { text: "Workspace Monitor Locks"; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 16; font.bold: true }
                Text {
                    Layout.fillWidth: true
                    text: "Drag workspace numbers onto a monitor. Switching to a locked workspace always opens it there. Drag it back to Unassigned to restore normal behavior."
                    color: Theme.fgMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 40
                radius: 8
                color: Theme.bgTertiary
                border.color: Theme.border
                border.width: 1
                visible: root.statusMessage !== ""
                Text { anchors.centerIn: parent; text: root.statusMessage; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 11 }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 250
                spacing: 14

                Repeater {
                    model: root.monitorsList
                    delegate: Rectangle {
                        id: monitorCard
                        required property var modelData
                        readonly property string monitorName: modelData.name
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 12
                        color: root.dragTarget === monitorName ? Theme.redBg : Theme.bgTertiary
                        border.color: root.dragTarget === monitorName ? Theme.red : Theme.border
                        border.width: root.dragTarget === monitorName ? 2 : 1
                        Component.onCompleted: root.monitorCards[monitorName] = monitorCard

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 16
                            spacing: 10

                            Text { text: modelData.description || monitorName; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 13; font.bold: true; Layout.fillWidth: true; elide: Text.ElideRight }
                            Text { text: monitorName + "  •  " + modelData.width + "×" + modelData.height; color: Theme.fgMuted; font.family: Theme.fontFamily; font.pixelSize: 10 }
                            Text { text: "Currently: workspace " + (modelData.activeWorkspace ? modelData.activeWorkspace.id : "—"); color: Theme.red; font.family: Theme.fontFamily; font.pixelSize: 10 }

                            Flow {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 8
                                Repeater {
                                    model: 10
                                    delegate: Loader {
                                        property int workspaceNumber: index + 1
                                        active: root.assignments[workspaceNumber.toString()] === monitorName
                                        visible: active
                                        sourceComponent: workspaceChip
                                        onLoaded: item.workspaceId = workspaceNumber
                                    }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.dragTarget === monitorName ? "Release to lock here" : "Drop workspaces here"
                                color: root.dragTarget === monitorName ? Theme.red : Theme.fgMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: unassignedCard
                Layout.fillWidth: true
                Layout.preferredHeight: 130
                radius: 12
                color: root.dragWorkspace !== 0 && root.dragTarget === "" ? Theme.redBg : Theme.bgTertiary
                border.color: root.dragWorkspace !== 0 && root.dragTarget === "" ? Theme.red : Theme.border
                border.width: root.dragWorkspace !== 0 && root.dragTarget === "" ? 2 : 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10
                    Text { text: "Unassigned workspaces"; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 12; font.bold: true }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: 10
                            delegate: Loader {
                                property int workspaceNumber: index + 1
                                active: root.assignments[workspaceNumber.toString()] === undefined
                                visible: active
                                sourceComponent: workspaceChip
                                onLoaded: item.workspaceId = workspaceNumber
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 110
                    height: 34
                    radius: 7
                    color: clearMouse.containsMouse ? Theme.redBg : Theme.bgTertiary
                    border.color: Theme.border
                    Text { anchors.centerIn: parent; text: "Clear all locks"; color: Theme.fg; font.family: Theme.fontFamily; font.pixelSize: 11 }
                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            setter.running = false
                            setter.command = ["python3", "/home/sekkei/.config/quickshell/scripts/workspace_router.py", "clear"]
                            setter.running = true
                            root.statusMessage = "All workspace locks cleared"
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        x: root.dragPosition.x - width / 2
        y: root.dragPosition.y - height / 2
        width: 48
        height: 40
        radius: 8
        z: 100
        visible: root.dragWorkspace !== 0
        color: Theme.redBg
        border.color: Theme.red
        border.width: 2
        opacity: 0.95
        Text {
            anchors.centerIn: parent
            text: root.dragWorkspace
            color: Theme.fg
            font.family: Theme.fontFamily
            font.pixelSize: 14
            font.bold: true
        }
    }
}
