import QtQuick 2.2
import Sailfish.Silica 1.0

ListItem {
    id: delegate
    property var song
    property bool showCover: false
    property bool showNumber: false
    signal activated(var song, int index)

    contentHeight: showCover ? Theme.itemSizeSmall + Theme.paddingLarge : Theme.itemSizeSmall
    onClicked: delegate.activated(delegate.song, index)

    Row {
        id: row
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * x
        height: parent.height
        spacing: Theme.paddingMedium

        Label {
            visible: delegate.showNumber
            width: visible ? Theme.fontSizeSmall * 1.6 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: delegate.song ? (delegate.song.track > 0 ? delegate.song.track : index + 1) : ""
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
            horizontalAlignment: Text.AlignRight
        }

        CoverArt {
            id: cover
            visible: delegate.showCover
            width: visible ? Theme.itemSizeSmall - Theme.paddingSmall : 0
            height: width
            anchors.verticalCenter: parent.verticalCenter
            coverId: delegate.song ? delegate.song.coverId : ""
            requestedSize: 160
        }

        Column {
            id: textColumn
            width: parent.width - (delegate.showCover ? cover.width : 0)
                   - (delegate.showNumber ? Theme.fontSizeSmall * 1.6 : 0)
                   - starIcon.width - durationLabel.width - parent.spacing * 3
            anchors.verticalCenter: parent.verticalCenter

            Label {
                width: parent.width
                text: delegate.song ? delegate.song.title : ""
                truncationMode: TruncationMode.Fade
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.primaryColor
            }

            Label {
                width: parent.width
                text: delegate.song
                      ? (delegate.song.artist
                         + (delegate.song.album ? " · " + delegate.song.album : ""))
                      : ""
                truncationMode: TruncationMode.Fade
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }

        Image {
            id: starIcon
            visible: delegate.song ? delegate.song.starred === true : false
            width: visible ? Theme.fontSizeSmall : 0
            height: width
            anchors.verticalCenter: parent.verticalCenter
            source: "image://theme/icon-m-favorite-selected"
            opacity: 0.8
        }

        Label {
            id: durationLabel
            anchors.verticalCenter: parent.verticalCenter
            text: delegate.song ? nd.formatTime(delegate.song.duration) : ""
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
        }
    }
}
