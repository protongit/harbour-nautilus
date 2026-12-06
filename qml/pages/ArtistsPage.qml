import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "artists"
    allowedOrientations: Orientation.All

    property var artists: []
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
        nd.getArtists(function(error, artists) {
            page.loading = false
            page.loaded = true
            if (error) {
                page.errorText = error
                return
            }
            page.artists = artists
        })
    }

    Component.onCompleted: load(false)

    SilicaListView {
        anchors.fill: parent
        model: page.artists

        header: PageHeader { title: qsTr("Artists") }

        delegate: ListItem {
            id: artistItem
            contentHeight: Theme.itemSizeMedium
            onClicked: pageStack.push(Qt.resolvedUrl("ArtistPage.qml"), {
                artistId: modelData.id,
                artistName: modelData.name,
                artistImageUrl: modelData.imageUrl,
                artistCoverId: modelData.coverId
            })

            Item {
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.itemSizeSmall
                height: Theme.itemSizeSmall

                CoverArt {
                    anchors.fill: parent
                    coverId: modelData.coverId
                    requestedSize: 160
                }

                Image {
                    anchors.fill: parent
                    source: modelData.imageUrl.length > 0 ? modelData.imageUrl : ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                    sourceSize.width: 160
                    sourceSize.height: 160
                }
            }

            Column {
                anchors.left: parent.left
                anchors.leftMargin: Theme.horizontalPageMargin + Theme.itemSizeSmall
                                + Theme.paddingMedium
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
                    text: modelData.albumCount === 1
                          ? qsTr("1 album")
                          : qsTr("%1 albums").arg(modelData.albumCount)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                }
            }
        }

        footer: Item {
            width: parent.width
            height: page.loading ? Theme.itemSizeMedium : (page.errorText.length > 0 ? Theme.itemSizeLarge : 0)

            BusyIndicator {
                anchors.centerIn: parent
                running: page.loading
                visible: running
                size: BusyIndicatorSize.Medium
            }

            Column {
                anchors.centerIn: parent
                visible: page.errorText.length > 0
                spacing: Theme.paddingSmall

                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.errorText
                    color: Theme.errorColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                    width: page.width - 2 * Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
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
                text: qsTr("Search")
                onClicked: pageStack.push(Qt.resolvedUrl("SearchPage.qml"))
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
