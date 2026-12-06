import QtQuick 2.2
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    objectName: "songs"
    allowedOrientations: Orientation.All

    property var songs: []
    property bool loading: false
    property bool moreAvailable: true
    property string errorText: ""

    readonly property int pageSize: 100

    function load(reset) {
        if (loading || !nd.ready)
            return
        if (reset) {
            songs = []
            moreAvailable = true
            errorText = ""
        }
        if (!moreAvailable)
            return
        loading = true
        errorText = ""
        var offset = reset ? 0 : songs.length
        nd.getAllSongs(pageSize, offset, function(error, result) {
            page.loading = false
            if (error) {
                page.errorText = error
                return
            }
            page.songs = reset ? result : page.songs.concat(result)
            page.moreAvailable = result.length === page.pageSize
        })
    }

    function play(index, shuffle) {
        if (page.songs.length === 0)
            return
        nd.playSongs(page.songs, index, shuffle === true)
        pageStack.push(Qt.resolvedUrl("PlayerPage.qml"))
    }

    Component.onCompleted: load(true)

    SilicaListView {
        anchors.fill: parent
        model: page.songs
        cacheBuffer: 2000

        header: PageHeader {
            title: qsTr("Songs")
            description: page.songs.length === 1
                         ? qsTr("1 track")
                         : qsTr("%1 tracks").arg(page.songs.length)
        }

        delegate: TrackDelegate {
            song: modelData
            showNumber: true
            onActivated: page.play(index, nd.shuffle)
        }

        footer: Item {
            width: parent.width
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
