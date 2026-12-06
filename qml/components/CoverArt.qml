import QtQuick 2.2
import Sailfish.Silica 1.0

Item {
    id: root
    property string coverId: ""
    property int requestedSize: 300

    Image {
        id: art
        anchors.fill: parent
        source: root.coverId.length > 0 ? nd.coverUrl(root.coverId, root.requestedSize) : ""
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: root.requestedSize
        sourceSize.height: root.requestedSize
        visible: status === Image.Ready
    }

    Image {
        anchors.fill: parent
        source: "../images/cover-placeholder.png"
        fillMode: Image.PreserveAspectCrop
        visible: art.status !== Image.Ready
    }
}
