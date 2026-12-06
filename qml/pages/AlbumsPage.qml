import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "albums"
    allowedOrientations: Orientation.All

    property string pageTitle: qsTr("Albums")
    property string sortType: "alphabeticalByName"
    property string sortLabel: qsTr("Alphabetical")
    property var albums: []
    property bool loading: false
    property bool moreAvailable: true
    property string errorText: ""

    readonly property int pageSize: 100

    function sortName(type) {
        if (type === "newest")
            return qsTr("Newest")
        if (type === "recent")
            return qsTr("Recently played")
        if (type === "frequent")
            return qsTr("Most played")
        if (type === "random")
            return qsTr("Random")
        if (type === "starred")
            return qsTr("Favourites")
        if (type === "alphabeticalByArtist")
            return qsTr("By artist")
        return qsTr("Alphabetical")
    }

    function setSort(type) {
        if (sortType === type) {
            page.load(true)
            return
        }
        sortType = type
        sortLabel = sortName(type)
        page.load(true)
    }

    function load(reset) {
        if (loading || !nd.ready)
            return
        if (reset) {
            albums = []
            moreAvailable = true
            errorText = ""
        }
        if (!moreAvailable)
            return
        loading = true
        errorText = ""
        var offset = reset ? 0 : albums.length
        nd.getAlbums(sortType, pageSize, offset, function(error, result) {
            page.loading = false
            if (error) {
                page.errorText = error
                return
            }
            var list = reset ? result : page.albums.concat(result)
            page.albums = list
            page.moreAvailable = result.length === page.pageSize
        })
    }

    Component.onCompleted: {
        sortLabel = sortName(sortType)
        load(true)
    }

    SilicaGridView {
        id: grid
        anchors.fill: parent
        model: page.albums
        cellWidth: width / 2
        cellHeight: cellWidth + Theme.fontSizeExtraSmall * 3 + Theme.paddingSmall * 2
        cacheBuffer: 1000

        header: PageHeader {
            title: page.pageTitle
            description: page.sortLabel
        }

        delegate: AlbumGridDelegate {
            album: modelData
            height: grid.cellHeight
        }

        footer: Item {
            width: grid.width
            height: page.loading ? Theme.itemSizeMedium
                                 : (page.errorText.length > 0 ? Theme.itemSizeLarge : 0)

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

        onAtYEndChanged: {
            if (atYEnd && page.moreAvailable && !page.loading)
                page.load(false)
        }

        PullDownMenu {
            MenuItem {
                text: qsTr("Now playing")
                visible: nd.audioActive
                onClicked: pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
            }
            MenuItem {
                text: qsTr("Alphabetical")
                onClicked: page.setSort("alphabeticalByName")
            }
            MenuItem {
                text: qsTr("By artist")
                onClicked: page.setSort("alphabeticalByArtist")
            }
            MenuItem {
                text: qsTr("Favourites")
                onClicked: page.setSort("starred")
            }
            MenuItem {
                text: qsTr("Random")
                onClicked: page.setSort("random")
            }
            MenuItem {
                text: qsTr("Most played")
                onClicked: page.setSort("frequent")
            }
            MenuItem {
                text: qsTr("Recently played")
                onClicked: page.setSort("recent")
            }
            MenuItem {
                text: qsTr("Newest")
                onClicked: page.setSort("newest")
            }
        }

        VerticalScrollDecorator {}
    }
}
