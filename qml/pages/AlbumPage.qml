import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "album"
    allowedOrientations: Orientation.All

    property string albumId
    property string albumName
    property string albumArtist
    property string albumCoverId

    property var album: ({})
    property var songs: []
    property bool loading: false
    property bool loaded: false
    property bool albumStarred: false
    property string errorText: ""

    function load(force) {
        if (loading || !nd.ready || albumId.length === 0)
            return
        if (loaded && force !== true)
            return
        loading = true
        errorText = ""
        nd.getAlbum(albumId, function(error, data) {
            page.loading = false
            page.loaded = true
            if (error) {
                page.errorText = error
                return
            }
            page.album = data.album
            page.songs = data.songs
            page.albumName = data.album.name
            page.albumArtist = data.album.artist
            page.albumCoverId = data.album.coverId
            page.albumStarred = data.album.starred
        })
    }

    function play(index, shuffle) {
        if (page.songs.length === 0)
            return
        nd.playSongs(page.songs, index, shuffle === true)
        pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
    }

    function toggleStar() {
        nd.setStar(page.albumId, !page.albumStarred, function(error) {
            if (!error)
                page.albumStarred = !page.albumStarred
        })
    }

    Component.onCompleted: load(false)

    SilicaListView {
        anchors.fill: parent
        model: page.songs

        header: Column {
            width: page.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: page.albumName
                description: page.albumArtist
            }

            CoverArt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(page.width - 2 * Theme.horizontalPageMargin, 340)
                height: width
                coverId: page.albumCoverId
                requestedSize: 600
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingMedium

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: {
                        var parts = []
                        if (page.album.year > 0)
                            parts.push(page.album.year)
                        parts.push(page.songs.length === 1
                                   ? qsTr("1 track")
                                   : qsTr("%1 tracks").arg(page.songs.length))
                        if (page.album.duration > 0)
                            parts.push(nd.formatTime(page.album.duration))
                        return parts.join(" · ")
                    }
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                }

                IconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon.source: page.albumStarred
                                 ? "image://theme/icon-m-favorite-selected"
                                 : "image://theme/icon-m-favorite"
                    onClicked: page.toggleStar()
                }
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingLarge

                Button {
                    text: qsTr("Play all")
                    enabled: page.songs.length > 0
                    onClicked: page.play(0, false)
                }

                Button {
                    text: qsTr("Shuffle")
                    enabled: page.songs.length > 0
                    onClicked: page.play(0, true)
                }
            }

            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: page.loading
                visible: running
                size: BusyIndicatorSize.Medium
            }

            Column {
                width: parent.width
                visible: page.errorText.length > 0
                spacing: Theme.paddingSmall

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: page.errorText
                    color: Theme.errorColor
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.fontSizeSmall
                }

                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Retry")
                    onClicked: page.load(true)
                }
            }

            SectionHeader {
                text: qsTr("Tracks")
                visible: page.songs.length > 0
            }
        }

        delegate: TrackDelegate {
            song: modelData
            showNumber: true
            onActivated: page.play(index, nd.shuffle)
        }

        PullDownMenu {
            MenuItem {
                text: qsTr("Refresh")
                onClicked: page.load(true)
            }
            MenuItem {
                text: qsTr("Shuffle all")
                onClicked: page.play(0, true)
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
