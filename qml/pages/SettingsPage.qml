import QtQuick 2.2
import Sailfish.Silica 1.0

Page {
    id: page
    objectName: "settings"
    allowedOrientations: Orientation.All

    readonly property var bitrates: [0, 320, 192, 128, 96]

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: qsTr("Settings") }

            SectionHeader { text: qsTr("Account") }

            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                spacing: Theme.paddingSmall

                Label {
                    width: parent.width
                    text: qsTr("Server")
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                }

                Label {
                    width: parent.width
                    text: nd.serverUrl
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primaryColor
                }

                Label {
                    width: parent.width
                    text: nd.username
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.primaryColor
                }

                Label {
                    width: parent.width
                    text: (nd.serverType.length > 0 ? nd.serverType : qsTr("Server"))
                          + (nd.serverVersion.length > 0 ? " · " + nd.serverVersion : "")
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                }
            }

            SectionHeader { text: qsTr("Streaming") }

            ComboBox {
                id: qualityCombo
                label: qsTr("Quality")
                currentIndex: page.bitrates.indexOf(nd.maxBitRate)
                menu: ContextMenu {
                    MenuItem { text: qsTr("Original") }
                    MenuItem { text: "320 kbps" }
                    MenuItem { text: "192 kbps" }
                    MenuItem { text: "128 kbps" }
                    MenuItem { text: "96 kbps" }
                }
                onCurrentIndexChanged: {
                    if (currentIndex >= 0
                            && page.bitrates[currentIndex] !== nd.maxBitRate)
                        nd.maxBitRate = page.bitrates[currentIndex]
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: qsTr("Original streams the file as stored on the server. A lower quality asks Navidrome to transcode to MP3, which is useful on slow connections.")
                color: Theme.secondaryColor
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
            }

            SectionHeader { text: qsTr("About") }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: qsTr("Nautilus %1 · Subsonic API 1.16.1").arg(nd.version)
                color: Theme.secondaryColor
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Log out")
                onClicked: nd.logout()
            }
        }

        VerticalScrollDecorator {}
    }
}
