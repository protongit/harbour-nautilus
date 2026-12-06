import QtQuick 2.2
import Sailfish.Silica 1.0

BackgroundItem {
    id: tile
    property var album
    width: Theme.itemSizeExtraLarge
    height: art.height + titleLabel.height + artistLabel.height + Theme.paddingSmall * 2

    CoverArt {
        id: art
        width: parent.width
        height: width
        coverId: tile.album ? tile.album.coverId : ""
        requestedSize: 300
    }

    Label {
        id: titleLabel
        anchors.top: art.bottom
        anchors.topMargin: Theme.paddingSmall
        width: parent.width
        text: tile.album ? tile.album.name : ""
        truncationMode: TruncationMode.Fade
        font.pixelSize: Theme.fontSizeExtraSmall
        color: Theme.primaryColor
    }

    Label {
        id: artistLabel
        anchors.top: titleLabel.bottom
        width: parent.width
        text: tile.album ? tile.album.artist : ""
        truncationMode: TruncationMode.Fade
        font.pixelSize: Theme.fontSizeExtraSmall
        color: Theme.secondaryColor
    }

    onClicked: {
        if (!tile.album)
            return
        pageStack.push(Qt.resolvedUrl("../pages/AlbumPage.qml"), {
            albumId: tile.album.id,
            albumName: tile.album.name,
            albumArtist: tile.album.artist,
            albumCoverId: tile.album.coverId
        })
    }
}
