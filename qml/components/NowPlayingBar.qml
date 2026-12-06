import QtQuick 2.2
import Sailfish.Silica 1.0

Item {
    id: bar
    width: parent.width
    height: nd.audioActive ? Theme.itemSizeMedium : 0
    visible: nd.audioActive

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.backgroundColor, 0.94)
    }

    Rectangle {
        anchors.top: parent.top
        width: parent.width
        height: 1
        color: Theme.rgba(Theme.primaryColor, 0.2)
    }

    MouseArea {
        anchors.fill: parent
        onClicked: pageStack.push(Qt.resolvedUrl("../pages/PlayerPage.qml"))
    }

    CoverArt {
        id: cover
        x: Theme.paddingMedium
        anchors.verticalCenter: parent.verticalCenter
        width: parent.height - Theme.paddingMedium
        height: width
        coverId: nd.audioCoverId
        requestedSize: 160
    }

    Column {
        anchors.left: cover.right
        anchors.leftMargin: Theme.paddingMedium
        anchors.right: playButton.left
        anchors.rightMargin: Theme.paddingMedium
        anchors.verticalCenter: parent.verticalCenter

        Label {
            width: parent.width
            text: nd.audioTitle
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.primaryColor
        }

        Label {
            width: parent.width
            text: nd.audioArtist
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }

    IconButton {
        id: playButton
        anchors.right: parent.right
        anchors.rightMargin: Theme.paddingSmall
        anchors.verticalCenter: parent.verticalCenter
        icon.source: nd.audioState === 1 ? "image://theme/icon-m-pause"
                                         : "image://theme/icon-m-play"
        onClicked: nd.toggleAudio()
    }
}
