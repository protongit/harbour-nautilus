import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "playlist"
    allowedOrientations: Orientation.All

    property string playlistId
    property string playlistName
    property string playlistComment
    property string playlistCoverId

    property var playlist: ({})
    property var songs: []
    property bool loading: false
    property bool loaded: false
    property string errorText: ""

    function load(force) {
        if (loading || !nd.ready || playlistId.length === 0)
            return
        if (loaded && force !== true)
            return
        loading = true
        errorText = ""
        nd.getPlaylist(playlistId, function(error, data) {
            page.loading = false
            page.loaded = true
            if (error) {
                page.errorText = error
                return
            }
            page.playlist = data.playlist
            page.songs = data.songs
            page.playlistName = data.playlist.name
            page.playlistComment = data.playlist.comment
            page.playlistCoverId = data.playlist.coverId
        })
    }

    function play(index, shuffle) {
        if (page.songs.length === 0)
            return
        nd.playSongs(page.songs, index, shuffle === true)
        pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
    }

    Component.onCompleted: load(false)

    SilicaListView {
        anchors.fill: parent
        model: page.songs

        header: Column {
            width: page.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: page.playlistName
                description: page.playlistComment.length > 0
                             ? page.playlistComment
                             : (page.songs.length === 1
                                ? qsTr("1 track")
                                : qsTr("%1 tracks").arg(page.songs.length))
            }

            CoverArt {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(page.width - 2 * Theme.horizontalPageMargin, 300)
                height: width
                coverId: page.playlistCoverId
                requestedSize: 500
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
