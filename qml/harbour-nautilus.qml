import QtQuick 2.2
import Sailfish.Silica 1.0
import "pages"

ApplicationWindow {
    id: app
    objectName: "appWindow"
    initialPage: Component { LoginPage { } }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: defaultAllowedOrientations

    function navigate() {
        if (pageStack.busy) {
            navTimer.restart()
            return
        }

        var current = pageStack.currentPage ? pageStack.currentPage.objectName : ""
        if (nd.ready && current !== "home") {
            pageStack.replace(Qt.resolvedUrl("pages/HomePage.qml"))
        } else if (!nd.ready && !nd.busy && current !== "login") {
            pageStack.replace(Qt.resolvedUrl("pages/LoginPage.qml"))
        }
    }

    Timer { id: startTimer; interval: 0; onTriggered: nd.restoreSession() }
    Timer { id: navTimer; interval: 0; onTriggered: app.navigate() }

    Component.onCompleted: startTimer.start()

    Connections {
        target: nd
        onSessionChanged: navTimer.restart()
    }
}
