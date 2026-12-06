import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "home"
    allowedOrientations: Orientation.All

    property var recentAlbums: []
    property var recentlyPlayed: []
    property bool loading: false
    property bool loaded: false
    property string errorText: ""

    function load(force) {
        if (loading || !nd.ready)
            return
        if (loaded && force !== true)
            return
        loading = true
        errorText = ""
        nd.getAlbums("newest", 12, 0, function(error, albums) {
            if (error) {
                page.loading = false
                page.loaded = true
                page.errorText = error
                return
            }
            page.recentAlbums = albums
            nd.getAlbums("recent", 12, 0, function(error2, albums2) {
                page.loading = false
                page.loaded = true
                if (error2) {
                    page.errorText = error2
                    return
                }
                page.recentlyPlayed = albums2
            })
        })
    }

    function openKind(kind) {
        if (kind === "random")
            page.playRandom()
        else if (kind === "artists")
            pageStack.push(Qt.resolvedUrl("ArtistsPage.qml"))
        else if (kind === "albums")
            pageStack.push(Qt.resolvedUrl("AlbumsPage.qml"), { pageTitle: qsTr("Albums") })
        else if (kind === "songs")
            pageStack.push(Qt.resolvedUrl("SongsPage.qml"))
        else if (kind === "playlists")
            pageStack.push(Qt.resolvedUrl("PlaylistsPage.qml"))
        else if (kind === "favorites")
            pageStack.push(Qt.resolvedUrl("FavoritesPage.qml"))
    }

    function playRandom() {
        nd.getRandomSongs(100, function(error, songs) {
            if (error || !songs || songs.length === 0) {
                page.errorText = error
                return
            }
            nd.playSongs(songs, 0, true)
            pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
        })
    }

    Component.onCompleted: load(false)

    onStatusChanged: {
        if (status === PageStatus.Active && nd.ready)
            load(false)
    }

    SilicaFlickable {
        anchors.fill: parent
        anchors.bottomMargin: nowPlaying.height
        contentHeight: content.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("Refresh")
                onClicked: page.load(true)
            }
            MenuItem {
                text: qsTr("Search")
                onClicked: pageStack.push(Qt.resolvedUrl("SearchPage.qml"))
            }
            MenuItem {
                text: qsTr("Artists")
                onClicked: page.openKind("artists")
            }
            MenuItem {
                text: qsTr("Albums")
                onClicked: page.openKind("albums")
            }
            MenuItem {
                text: qsTr("Songs")
                onClicked: page.openKind("songs")
            }
            MenuItem {
                text: qsTr("Playlists")
                onClicked: page.openKind("playlists")
            }
            MenuItem {
                text: qsTr("Favourites")
                onClicked: page.openKind("favorites")
            }
            MenuItem {
                text: qsTr("Shuffle random songs")
                onClicked: page.playRandom()
            }
            MenuItem {
                text: qsTr("Now playing")
                visible: nd.audioActive
                onClicked: pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
            }
            MenuItem {
                text: qsTr("Settings")
                onClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
            }
            MenuItem {
                text: qsTr("Log out")
                onClicked: nd.logout()
            }
        }

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader {
                title: qsTr("Navidrome")
                description: nd.serverName.length > 0
                             ? nd.serverName + " · " + nd.username
                             : nd.serverUrl
            }

            Grid {
                id: grid
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                columns: 2
                spacing: Theme.paddingSmall

                Repeater {
                    model: [
                        { label: qsTr("Artists"), icon: "image://theme/icon-m-media-artists",
                          kind: "artists" },
                        { label: qsTr("Albums"), icon: "image://theme/icon-m-media-albums",
                          kind: "albums" },
                        { label: qsTr("Songs"), icon: "image://theme/icon-m-media-songs",
                          kind: "songs" },
                        { label: qsTr("Playlists"), icon: "image://theme/icon-m-media-playlists",
                          kind: "playlists" },
                        { label: qsTr("Favourites"), icon: "image://theme/icon-m-favorite",
                          kind: "favorites" },
                        { label: qsTr("Random"), icon: "image://theme/icon-m-shuffle",
                          kind: "random" }
                    ]

                    delegate: BackgroundItem {
                        width: (grid.width - grid.spacing) / 2
                        height: Theme.itemSizeMedium

                        Row {
                            x: Theme.paddingMedium
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.paddingMedium

                            Image {
                                anchors.verticalCenter: parent.verticalCenter
                                source: modelData.icon
                                width: Theme.iconSizeSmall
                                height: width
                            }

                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.primaryColor
                            }
                        }

                        onClicked: page.openKind(modelData.kind)
                    }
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

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: page.errorText
                    color: Theme.errorColor
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                }

                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Retry")
                    onClicked: page.load(true)
                }
            }

            SectionHeader {
                text: qsTr("Recently added")
                visible: page.recentAlbums.length > 0
            }

            ListView {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: Theme.itemSizeExtraLarge + Theme.fontSizeExtraSmall * 3
                        + Theme.paddingMedium
                visible: page.recentAlbums.length > 0
                orientation: ListView.Horizontal
                spacing: Theme.paddingMedium
                model: page.recentAlbums
                delegate: AlbumTile { album: modelData }
            }

            SectionHeader {
                text: qsTr("Recently played")
                visible: page.recentlyPlayed.length > 0
            }

            ListView {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: Theme.itemSizeExtraLarge + Theme.fontSizeExtraSmall * 3
                        + Theme.paddingMedium
                visible: page.recentlyPlayed.length > 0
                orientation: ListView.Horizontal
                spacing: Theme.paddingMedium
                model: page.recentlyPlayed
                delegate: AlbumTile { album: modelData }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !page.loading && page.loaded && page.errorText.length === 0
                         && page.recentAlbums.length === 0
                text: qsTr("Your library is empty or has not been scanned yet.")
                color: Theme.secondaryColor
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        VerticalScrollDecorator {}
    }

    NowPlayingBar {
        id: nowPlaying
        anchors.bottom: parent.bottom
    }
}
