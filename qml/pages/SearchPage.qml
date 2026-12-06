import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "search"
    allowedOrientations: Orientation.All

    property var artists: []
    property var albums: []
    property var songs: []
    property var entries: []
    property bool searching: false
    property bool searched: false
    property string errorText: ""

    function clearResults() {
        artists = []
        albums = []
        songs = []
        entries = []
        searched = false
        errorText = ""
    }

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

    function runSearch() {
        var query = searchField.text.trim()
        if (query.length === 0) {
            clearResults()
            return
        }
        searching = true
        errorText = ""
        nd.search(query, function(error, data) {
            page.searching = false
            page.searched = true
            if (error) {
                page.errorText = error
                page.entries = []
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

    Timer {
        id: searchTimer
        interval: 400
        onTriggered: page.runSearch()
    }

    Column {
        id: top
        width: parent.width
        spacing: Theme.paddingMedium

        PageHeader { title: qsTr("Search") }

        SearchField {
            id: searchField
            width: parent.width
            placeholderText: qsTr("Artists, albums and songs")
            EnterKey.iconSource: "image://theme/icon-m-search"
            EnterKey.onClicked: {
                searchTimer.stop()
                page.runSearch()
            }
            onTextChanged: {
                if (text.length === 0) {
                    searchTimer.stop()
                    page.clearResults()
                } else {
                    searchTimer.restart()
                }
            }
        }
    }

    SilicaListView {
        anchors.top: top.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        model: page.entries

        delegate: EntryDelegate {
            entry: modelData
            onArtistActivated: page.openArtist(artist)
            onAlbumActivated: page.openAlbum(album)
            onSongActivated: page.playSong(song)
        }

        footer: Item {
            width: parent.width
            height: {
                if (page.searching)
                    return Theme.itemSizeMedium
                if (page.errorText.length > 0)
                    return Theme.itemSizeLarge
                if (page.searched && page.entries.length === 0)
                    return Theme.itemSizeLarge
                if (!page.searched && searchField.text.length === 0)
                    return Theme.itemSizeLarge
                return 0
            }

            BusyIndicator {
                anchors.centerIn: parent
                running: page.searching
                visible: running
                size: BusyIndicatorSize.Medium
            }

            Label {
                anchors.centerIn: parent
                visible: !page.searched && searchField.text.length === 0
                width: page.width - 2 * Theme.horizontalPageMargin
                text: qsTr("Search artists, albums and songs in your library.")
                color: Theme.secondaryColor
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }

            Label {
                anchors.centerIn: parent
                visible: page.searched && page.entries.length === 0
                         && page.errorText.length === 0 && !page.searching
                width: page.width - 2 * Theme.horizontalPageMargin
                text: qsTr("No results.")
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
                    onClicked: page.runSearch()
                }
            }
        }

        VerticalScrollDecorator {}
    }
}
