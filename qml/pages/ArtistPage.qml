import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "artist"
    allowedOrientations: Orientation.All

    property string artistId
    property string artistName
    property string artistImageUrl
    property string artistCoverId

    property var artist: ({})
    property var albums: []
    property bool loading: false
    property bool loaded: false
    property string errorText: ""

    function load(force) {
        if (loading || !nd.ready || artistId.length === 0)
            return
        if (loaded && force !== true)
            return
        loading = true
        errorText = ""
        nd.getArtist(artistId, function(error, data) {
            page.loading = false
            page.loaded = true
            if (error) {
                page.errorText = error
                return
            }
            page.artist = data.artist
            page.albums = data.albums
            if (data.artist && data.artist.name.length > 0)
                page.artistName = data.artist.name
            if (data.artist && data.artist.imageUrl.length > 0)
                page.artistImageUrl = data.artist.imageUrl
            if (data.artist && data.artist.coverId.length > 0)
                page.artistCoverId = data.artist.coverId
        })
    }

    Component.onCompleted: load(false)

    SilicaListView {
        anchors.fill: parent
        model: page.albums

        header: Column {
            width: page.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: page.artistName
                description: page.albums.length === 1
                             ? qsTr("1 album")
                             : qsTr("%1 albums").arg(page.albums.length)
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(page.width - 2 * Theme.horizontalPageMargin, 300)
                height: width

                CoverArt {
                    anchors.fill: parent
                    coverId: page.artistCoverId
                    requestedSize: 500
                }

                Image {
                    anchors.fill: parent
                    source: page.artistImageUrl.length > 0 ? page.artistImageUrl : ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    sourceSize.width: 500
                    sourceSize.height: 500
                }
            }

            SectionHeader {
                text: qsTr("Albums")
                visible: page.albums.length > 0
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: page.errorText.length > 0
                text: page.errorText
                color: Theme.errorColor
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: page.errorText.length > 0
                text: qsTr("Retry")
                onClicked: page.load(true)
            }

            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: page.loading
                visible: running
                size: BusyIndicatorSize.Medium
            }
        }

        delegate: ListItem {
            contentHeight: Theme.itemSizeMedium
            onClicked: pageStack.push(Qt.resolvedUrl("AlbumPage.qml"), {
                albumId: modelData.id,
                albumName: modelData.name,
                albumArtist: modelData.artist,
                albumCoverId: modelData.coverId
            })

            CoverArt {
                id: albumCover
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.itemSizeSmall
                height: width
                coverId: modelData.coverId
                requestedSize: 160
            }

            Column {
                anchors.left: albumCover.right
                anchors.leftMargin: Theme.paddingMedium
                anchors.right: parent.right
                anchors.rightMargin: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter

                Label {
                    width: parent.width
                    text: modelData.name
                    truncationMode: TruncationMode.Fade
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primaryColor
                }

                Label {
                    width: parent.width
                    text: modelData.year > 0
                          ? modelData.year + " · " + (modelData.songCount === 1
                                                      ? qsTr("1 track")
                                                      : qsTr("%1 tracks").arg(modelData.songCount))
                          : (modelData.songCount === 1
                             ? qsTr("1 track")
                             : qsTr("%1 tracks").arg(modelData.songCount))
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                }
            }
        }

        PullDownMenu {
            MenuItem {
                text: qsTr("Refresh")
                onClicked: page.load(true)
            }
            MenuItem {
                text: qsTr("Now playing")
                visible: nd.audioActive
                onClicked: pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
            }
        }

        VerticalScrollDecorator {}
    }
}
