import QtQuick
import QtQuick.Controls

Popup {
    id: spotifyPopup
    width: 300
    height: 200
    // The parent is the overlay, so center it.
    x: (parent.width - width) / 2
    y: (parent.height - height) / 2
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    background: Rectangle {
        color: Theme.bg // Assuming Theme is imported or accessible globally
        radius: 8
        border.color: Theme.border
        border.width: 1
    }

    Column {
        anchors.fill: parent
        padding: 10
        spacing: 10

        Text {
            text: "Mini Spotify App"
            font.pixelSize: 16
            font.bold: true
            color: Theme.fg
        }

        Text {
            text: "This is a placeholder for the mini Spotify application."
            font.pixelSize: 12
            color: Theme.fgMuted
            wrapMode: Text.WordWrap
        }

        Button {
            text: "Close"
            onClicked: spotifyPopup.close()
        }
    }
}
