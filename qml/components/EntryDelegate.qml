import QtQuick 2.2
import Sailfish.Silica 1.0

// One flattened search/favourites row: a section header, an artist/album row
// or a track row. The parent page handles navigation through the signals.
Item {
    id: root
    property var entry
    signal artistActivated(var artist)
    signal albumActivated(var album)
    signal songActivated(var song)

    width: ListView.view ? ListView.view.width : 0
    height: {
        if (!entry)
            return 0
        if (entry.kind === "header")
            return headerItem.height
        if (entry.kind === "song")
            return songItem.height
        return rowItem.height
    }

    SectionHeader {
        id: headerItem
        width: root.width
        visible: root.entry && root.entry.kind === "header"
        text: root.entry ? root.entry.text : ""
    }

    ListItem {
        id: rowItem
        width: root.width
        visible: root.entry && (root.entry.kind === "artist" || root.entry.kind === "album")
        contentHeight: Theme.itemSizeMedium
        onClicked: {
            if (!root.entry)
                return
            if (root.entry.kind === "artist")
                root.artistActivated(root.entry.item)
            else
                root.albumActivated(root.entry.item)
        }

        Item {
            id: art
            x: Theme.horizontalPageMargin
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.itemSizeSmall
            height: width

            CoverArt {
                anchors.fill: parent
                coverId: root.entry ? root.entry.item.coverId : ""
                requestedSize: 160
            }

            Image {
                anchors.fill: parent
                source: root.entry && root.entry.kind === "artist"
                        && root.entry.item.imageUrl.length > 0
                        ? root.entry.item.imageUrl : ""
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
                sourceSize.width: 160
                sourceSize.height: 160
            }
        }

        Column {
            anchors.left: art.right
            anchors.leftMargin: Theme.paddingMedium
            anchors.right: parent.right
            anchors.rightMargin: Theme.horizontalPageMargin
            anchors.verticalCenter: parent.verticalCenter

            Label {
                width: parent.width
                text: root.entry ? root.entry.item.name : ""
                truncationMode: TruncationMode.Fade
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primaryColor
            }

            Label {
                width: parent.width
                text: {
                    if (!root.entry)
                        return ""
                    var it = root.entry.item
                    if (root.entry.kind === "artist") {
                        return it.albumCount === 1
                                ? qsTr("1 album")
                                : qsTr("%1 albums").arg(it.albumCount)
                    }
                    var parts = []
                    if (it.artist)
                        parts.push(it.artist)
                    if (it.year > 0)
                        parts.push(it.year)
                    return parts.join(" · ")
                }
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                truncationMode: TruncationMode.Fade
            }
        }
    }

    TrackDelegate {
        id: songItem
        width: root.width
        height: contentHeight
        visible: root.entry && root.entry.kind === "song"
        song: root.entry ? root.entry.item : null
        showNumber: true
        onActivated: root.songActivated(song)
    }
}
