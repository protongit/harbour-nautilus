import QtQuick 2.2
import Sailfish.Silica 1.0

CoverBackground {
    id: cover

    Image {
        anchors.fill: parent
        source: nd.audioActive && nd.audioCoverId.length > 0
                ? nd.coverUrl(nd.audioCoverId, 600) : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        visible: status === Image.Ready
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.backgroundColor, 0.78)
    }

    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.paddingLarge
        spacing: Theme.paddingSmall

        Label {
            width: parent.width
            text: nd.audioActive ? nd.audioTitle : qsTr("Nautilus")
            truncationMode: TruncationMode.Fade
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.fontSizeMedium
            color: Theme.primaryColor
        }

        Label {
            width: parent.width
            text: nd.audioActive ? nd.audioArtist
                                 : (nd.serverName.length > 0 ? nd.serverName : qsTr("Navidrome"))
            truncationMode: TruncationMode.Fade
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }

        Label {
            width: parent.width
            visible: nd.audioActive
            text: qsTr("%1 of %2").arg(nd.audioQueueIndex + 1)
                                  .arg(nd.audioQueueLength)
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }

    CoverActionList {
        enabled: nd.audioActive

        CoverAction {
            iconSource: nd.audioState === 1 ? "image://theme/icon-cover-pause"
                                            : "image://theme/icon-cover-play"
            onTriggered: nd.toggleAudio()
        }

        CoverAction {
            iconSource: "image://theme/icon-cover-next-song"
            onTriggered: nd.nextAudio()
        }
    }
}
