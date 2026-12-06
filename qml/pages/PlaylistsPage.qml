import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "playlists"
    allowedOrientations: Orientation.All

    property var playlists: []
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
        nd.getPlaylists(function(error, playlists) {
            page.loading = false
            page.loaded = true
            if (error) {
                page.errorText = error
                return
            }
            page.playlists = playlists
        })
    }

    Component.onCompleted: load(false)

    SilicaListView {
        anchors.fill: parent
        model: page.playlists

        header: PageHeader { title: qsTr("Playlists") }

        delegate: ListItem {
            contentHeight: Theme.itemSizeMedium
            onClicked: pageStack.push(Qt.resolvedUrl("PlaylistPage.qml"), {
                playlistId: modelData.id,
                playlistName: modelData.name,
                playlistComment: modelData.comment,
                playlistCoverId: modelData.coverId
            })

            CoverArt {
                id: playlistCover
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.itemSizeSmall
                height: width
                coverId: modelData.coverId
                requestedSize: 160
            }

            Column {
                anchors.left: playlistCover.right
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
                    text: modelData.songCount === 1
                          ? qsTr("1 track")
                          : qsTr("%1 tracks").arg(modelData.songCount)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                }
            }
        }

        footer: Item {
            width: parent.width
            height: {
                if (page.loading)
                    return Theme.itemSizeMedium
                if (page.errorText.length > 0)
                    return Theme.itemSizeLarge
                if (page.loaded && page.playlists.length === 0)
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
                visible: page.loaded && page.playlists.length === 0
                         && page.errorText.length === 0
                width: page.width - 2 * Theme.horizontalPageMargin
                text: qsTr("No playlists found.")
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
