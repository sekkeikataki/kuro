import QtQuick
import QtQuick.Layouts
import "."

Item {
    id: pickerRoot
    width: 250
    height: 250

    property color selectedColor: Qt.hsva(hue, saturation, value, 1.0)
    property real hue: 0.0
    property real saturation: 1.0
    property real value: 1.0
    
    // Internal flag to prevent recursive updates
    property bool _internalUpdate: false

    signal colorChanged(color clr)

    function setFromHex(hex) {
        if (_internalUpdate) return
        let c = Qt.color(hex)
        if (c.valid) {
            _internalUpdate = true
            hue = c.hsvHue
            saturation = c.hsvSaturation
            value = c.hsvValue
            _internalUpdate = false
            pickerRoot.colorChanged(selectedColor)
        }
    }

    // Keep hex field in sync when HSV changes externally (e.g. from wallpaper loader or clicks)
    onSelectedColorChanged: {
        if (!hexInputField.activeFocus && !_internalUpdate) {
            hexInputField.text = selectedColor.toString().substring(1).toUpperCase()
        }
    }

    Component.onCompleted: {
        hexInputField.text = selectedColor.toString().substring(1).toUpperCase()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 16

        // Side-by-side SV Plane & Vertical Hue Slider
        RowLayout {
            Layout.fillWidth: true
            height: 180
            spacing: 16

            // SV Plane (Saturation/Value)
            Rectangle {
                id: svPlane
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 8
                clip: true
                color: Qt.hsva(pickerRoot.hue, 1.0, 1.0, 1.0)

                // White to Transparent (Saturation)
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#ffffff" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // Transparent to Black (Value)
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: "#000000" }
                    }
                }

                // Selector Handle
                Rectangle {
                    x: (pickerRoot.saturation * svPlane.width) - 8
                    y: ((1.0 - pickerRoot.value) * svPlane.height) - 8
                    width: 16
                    height: 16
                    radius: 8
                    border.color: "white"
                    border.width: 2
                    color: "transparent"
                    
                    Rectangle {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        radius: 7
                        border.color: "black"
                        border.width: 1
                        color: "transparent"
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    function update(mouse) {
                        pickerRoot._internalUpdate = true
                        pickerRoot.saturation = Math.max(0, Math.min(1, mouse.x / width))
                        pickerRoot.value = 1.0 - Math.max(0, Math.min(1, mouse.y / height))
                        pickerRoot._internalUpdate = false
                        pickerRoot.colorChanged(pickerRoot.selectedColor)
                        
                        // Update hex field text dynamically while dragging
                        hexInputField.text = pickerRoot.selectedColor.toString().substring(1).toUpperCase()
                    }
                    onPressed: (mouse) => update(mouse)
                    onPositionChanged: (mouse) => update(mouse)
                }
            }

            // Vertical Hue Slider
            Rectangle {
                id: hueSlider
                width: 24
                Layout.fillHeight: true
                radius: 12
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: "#ff0000" }
                    GradientStop { position: 0.17; color: "#ff00ff" }
                    GradientStop { position: 0.33; color: "#0000ff" }
                    GradientStop { position: 0.5; color: "#00ffff" }
                    GradientStop { position: 0.67; color: "#00ff00" }
                    GradientStop { position: 0.83; color: "#ffff00" }
                    GradientStop { position: 1.0; color: "#ff0000" }
                }

                // Vertical Hue Handle
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (pickerRoot.hue * hueSlider.height) - 6
                    width: 28
                    height: 12
                    radius: 4
                    color: "white"
                    border.color: Theme.bg
                    border.width: 2
                    
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 2
                        color: pickerRoot.selectedColor
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    function update(mouse) {
                        pickerRoot._internalUpdate = true
                        pickerRoot.hue = Math.max(0, Math.min(1, mouse.y / height))
                        pickerRoot._internalUpdate = false
                        pickerRoot.colorChanged(pickerRoot.selectedColor)
                        
                        // Update hex field text dynamically while dragging
                        hexInputField.text = pickerRoot.selectedColor.toString().substring(1).toUpperCase()
                    }
                    onPressed: (mouse) => update(mouse)
                    onPositionChanged: (mouse) => update(mouse)
                }
            }
        }

        // Hex Input Field
        Rectangle {
            Layout.fillWidth: true
            height: 40
            radius: 8
            color: Theme.bgTertiary
            border.color: Theme.border
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                Text {
                    text: "#"
                    color: Theme.fgMuted
                    font.pixelSize: 13
                    font.family: "Outfit"
                }

                TextInput {
                    id: hexInputField
                    Layout.fillWidth: true
                    color: Theme.fg
                    font.pixelSize: 13
                    font.family: "Outfit"
                    font.bold: true
                    selectByMouse: true
                    
                    onTextChanged: {
                        if (activeFocus && text.length === 6) {
                            pickerRoot.setFromHex("#" + text)
                        }
                    }
                }
                
                // Color circle indicator
                Rectangle {
                    width: 20
                    height: 20
                    radius: 10
                    color: pickerRoot.selectedColor
                    border.color: Theme.border
                    border.width: 1
                }
            }
        }
    }
}
