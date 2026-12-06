import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "player"
    allowedOrientations: Orientation.All

    Component.onCompleted: nd.setDisplayBlanking(true)
    Component.onDestruction: nd.setDisplayBlanking(false)

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("Stop playback")
                enabled: nd.audioActive
                onClicked: nd.stopAudio()
            }
            MenuItem {
                text: qsTr("Go to album")
                visible: nd.audioActive && nd.audioAlbumId.length > 0
                onClicked: pageStack.push(Qt.resolvedUrl("AlbumPage.qml"), {
                    albumId: nd.audioAlbumId,
                    albumName: nd.audioAlbum,
                    albumArtist: nd.audioArtist,
                    albumCoverId: nd.audioCoverId
                })
            }
            MenuItem {
                text: qsTr("Next track")
                visible: nd.audioActive
                onClicked: nd.nextAudio()
            }
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: qsTr("Now playing") }

            Column {
                width: parent.width
                spacing: Theme.paddingLarge
                visible: nd.audioActive

                CoverArt {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(page.width - 2 * Theme.horizontalPageMargin, 360)
                    height: width
                    coverId: nd.audioCoverId
                    requestedSize: 700
                }

                Item {
                    width: parent.width
                    height: titleColumn.height

                    Column {
                        id: titleColumn
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * Theme.horizontalPageMargin
                               - starButton.width
                        spacing: Theme.paddingSmall

                        Label {
                            width: parent.width
                            text: nd.audioTitle
                            truncationMode: TruncationMode.Fade
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Theme.fontSizeLarge
                            color: Theme.primaryColor
                        }

                        Label {
                            width: parent.width
                            text: nd.audioArtist
                            truncationMode: TruncationMode.Fade
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.secondaryColor
                        }

                        Label {
                            width: parent.width
                            text: nd.audioAlbum
                            truncationMode: TruncationMode.Fade
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryColor
                        }
                    }

                    IconButton {
                        id: starButton
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.paddingSmall
                        anchors.verticalCenter: parent.verticalCenter
                        icon.source: nd.audioStarred
                                     ? "image://theme/icon-m-favorite-selected"
                                     : "image://theme/icon-m-favorite"
                        onClicked: nd.toggleStarCurrent()
                    }
                }

                Slider {
                    id: seekSlider
                    width: parent.width
                    minimumValue: 0
                    maximumValue: Math.max(1, nd.audioDuration)
                    value: nd.audioPosition
                    enabled: nd.audioActive
                    onDownChanged: {
                        if (!down)
                            nd.seekAudio(value)
                    }
                }

                Item {
                    width: parent.width
                    height: Math.max(currentTime.height, totalTime.height)

                    Label {
                        id: currentTime
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        text: nd.formatTime(Math.floor(nd.audioPosition / 1000))
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }

                    Label {
                        id: totalTime
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        text: nd.formatTime(Math.floor(nd.audioDuration / 1000))
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                }

                Row {
                    width: parent.width
                    height: Theme.itemSizeLarge

                    IconButton {
                        width: parent.width / 5
                        height: parent.height
                        anchors.verticalCenter: parent.verticalCenter
                        opacity: nd.shuffle ? 1.0 : 0.4
                        icon.source: "image://theme/icon-m-shuffle"
                        icon.width: Theme.iconSizeMedium
                        icon.height: Theme.iconSizeMedium
                        onClicked: nd.toggleShuffle()
                    }

                    IconButton {
                        width: parent.width / 5
                        height: parent.height
                        icon.source: "image://theme/icon-m-previous"
                        icon.width: Theme.iconSizeMedium
                        icon.height: Theme.iconSizeMedium
                        onClicked: nd.previousAudio()
                    }

                    IconButton {
                        width: parent.width / 5
                        height: parent.height
                        icon.source: nd.audioState === 1 ? "image://theme/icon-m-pause"
                                                         : "image://theme/icon-m-play"
                        icon.width: Theme.iconSizeLarge
                        icon.height: Theme.iconSizeLarge
                        onClicked: nd.toggleAudio()
                    }

                    IconButton {
                        width: parent.width / 5
                        height: parent.height
                        icon.source: "image://theme/icon-m-next"
                        icon.width: Theme.iconSizeMedium
                        icon.height: Theme.iconSizeMedium
                        onClicked: nd.nextAudio()
                    }

                    IconButton {
                        width: parent.width / 5
                        height: parent.height
                        opacity: nd.repeatMode === 0 ? 0.4 : 1.0
                        icon.source: nd.repeatMode === 2
                                     ? "image://theme/icon-m-repeat-single"
                                     : "image://theme/icon-m-repeat"
                        icon.width: Theme.iconSizeMedium
                        icon.height: Theme.iconSizeMedium
                        onClicked: nd.cycleRepeat()
                    }
                }

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("%1 of %2").arg(nd.audioQueueIndex + 1)
                                          .arg(nd.audioQueueLength)
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                }

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: nd.audioErrorText
                    visible: text.length > 0
                    color: Theme.errorColor
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.fontSizeExtraSmall
                }
            }

            Column {
                width: parent.width
                visible: !nd.audioActive
                spacing: Theme.paddingLarge

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Nothing is playing.")
                    color: Theme.secondaryColor
                }

                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Back")
                    onClicked: pageStack.pop()
                }
            }
        }

        VerticalScrollDecorator {}
    }

    Connections {
        target: nd
        onAudioPositionChanged: {
            if (!seekSlider.down)
                seekSlider.value = nd.audioPosition
        }
        onAudioDurationChanged: {
            if (!seekSlider.down)
                seekSlider.value = nd.audioPosition
        }
    }
}
