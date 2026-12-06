import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "favorites"
    allowedOrientations: Orientation.All

    property var artists: []
    property var albums: []
    property var songs: []
    property var entries: []
    property bool loading: false
    property bool loaded: false
    property string errorText: ""

    function rebuild() {
        var out = []
        var i
        if (artists.length > 0) {
            out.push({ kind: "header", text: qsTr("Artists") })
            for (i = 0; i < artists.length; ++i)
                out.push({ kind: "artist", item: artists[i] })
        }
        if (albums.length > 0) {
            out.push({ kind: "header", text: qsTr("Albums") })
            for (i = 0; i < albums.length; ++i)
                out.push({ kind: "album", item: albums[i] })
        }
        if (songs.length > 0) {
            out.push({ kind: "header", text: qsTr("Songs") })
            for (i = 0; i < songs.length; ++i)
                out.push({ kind: "song", item: songs[i] })
        }
        entries = out
    }

    function load(force) {
        if (loading || !nd.ready)
            return
        if (loaded && force !== true)
            return
        loading = true
        errorText = ""
        nd.getStarred(function(error, data) {
            page.loading = false
            page.loaded = true
            if (error) {
                page.errorText = error
                return
            }
            page.artists = data.artists
            page.albums = data.albums
            page.songs = data.songs
            page.rebuild()
        })
    }

    function openArtist(artist) {
        pageStack.push(Qt.resolvedUrl("ArtistPage.qml"), {
            artistId: artist.id,
            artistName: artist.name,
            artistImageUrl: artist.imageUrl,
            artistCoverId: artist.coverId
        })
    }

    function openAlbum(album) {
        pageStack.push(Qt.resolvedUrl("AlbumPage.qml"), {
            albumId: album.id,
            albumName: album.name,
            albumArtist: album.artist,
            albumCoverId: album.coverId
        })
    }

    function playSong(song) {
        var index = 0
        for (var i = 0; i < songs.length; ++i) {
            if (songs[i].id === song.id) {
                index = i
                break
            }
        }
        nd.playSongs(songs, index, nd.shuffle)
        pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
    }

    Component.onCompleted: load(false)

    SilicaListView {
        anchors.fill: parent
        model: page.entries

        header: PageHeader { title: qsTr("Favourites") }

        delegate: EntryDelegate {
            entry: modelData
            onArtistActivated: page.openArtist(artist)
            onAlbumActivated: page.openAlbum(album)
            onSongActivated: page.playSong(song)
        }

        footer: Item {
            width: parent.width
            height: {
                if (page.loading)
                    return Theme.itemSizeMedium
                if (page.errorText.length > 0)
                    return Theme.itemSizeLarge
                if (page.loaded && page.entries.length === 0)
                    return Theme.itemSizeLarge
                return 0
            }

            BusyIndicator {
                anchors.centerIn: parent
                running: page.loading
                visible: running
                size: BusyIndicatorSize.Medium
            }

            Label {
                anchors.centerIn: parent
                visible: page.loaded && page.entries.length === 0
                         && page.errorText.length === 0
                width: page.width - 2 * Theme.horizontalPageMargin
                text: qsTr("No favourites yet. Star artists, albums or songs on the server.")
                color: Theme.secondaryColor
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            Column {
                anchors.centerIn: parent
                visible: page.errorText.length > 0
                spacing: Theme.paddingSmall

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: page.width - 2 * Theme.horizontalPageMargin
                    text: page.errorText
                    color: Theme.errorColor
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Theme.fontSizeExtraSmall
                }

                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Retry")
                    onClicked: page.load(true)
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
