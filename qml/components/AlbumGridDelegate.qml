import QtQuick 2.2
import Sailfish.Silica 1.0

BackgroundItem {
    id: cell
    property var album
    width: GridView.view ? GridView.view.cellWidth : Theme.itemSizeHuge
    height: content.height + Theme.paddingSmall * 2

    Column {
        id: content
        x: Theme.paddingSmall
        y: Theme.paddingSmall
        width: parent.width - 2 * Theme.paddingSmall
        spacing: Theme.paddingSmall

        CoverArt {
            width: parent.width
            height: width
            coverId: cell.album ? cell.album.coverId : ""
            requestedSize: 400
        }

        Label {
            width: parent.width
            text: cell.album ? cell.album.name : ""
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
        }

        Label {
            width: parent.width
            text: cell.album ? cell.album.artist : ""
            truncationMode: TruncationMode.Fade
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryColor
        }
    }

    onClicked: {
        if (!cell.album)
            return
        pageStack.push(Qt.resolvedUrl("../pages/AlbumPage.qml"), {
            albumId: cell.album.id,
            albumName: cell.album.name,
            albumArtist: cell.album.artist,
            albumCoverId: cell.album.coverId
        })
    }
}
