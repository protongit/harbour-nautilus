import QtQuick 2.2
import Sailfish.Silica 1.0

Page {
    id: page
    objectName: "login"
    allowedOrientations: Orientation.All

    function doLogin() {
        errorLabel.text = ""
        nd.login(serverField.text, userField.text, passField.text)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge * 2

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: qsTr("Nautilus") }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: qsTr("Connect to your Navidrome or Subsonic server to stream your music.")
                color: Theme.secondaryColor
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
            }

            TextField {
                id: serverField
                width: parent.width
                label: qsTr("Server address")
                placeholderText: "http://music.example.org:4533"
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                                  | Qt.ImhNoPredictiveText
                text: nd.serverUrl.length > 0 ? nd.serverUrl : nd.defaultServerUrl
                Keys.onReturnPressed: userField.forceActiveFocus()
            }

            TextField {
                id: userField
                width: parent.width
                label: qsTr("Username")
                text: nd.username
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                Keys.onReturnPressed: passField.forceActiveFocus()
            }

            TextField {
                id: passField
                width: parent.width
                label: qsTr("Password")
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                Keys.onReturnPressed: page.doLogin()
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: qsTr("Sign in")
                enabled: !nd.busy && serverField.text.length > 0 && userField.text.length > 0
                onClicked: page.doLogin()
            }

            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                running: nd.busy
                visible: running
                size: BusyIndicatorSize.Medium
            }

            Label {
                id: errorLabel
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text.length > 0
                color: Theme.errorColor
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: qsTr("Your password is used only to derive an authentication token; it is not stored on the device.")
                color: Theme.secondaryColor
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
            }
        }

        VerticalScrollDecorator {}
    }

    Connections {
        target: nd
        onLoginFailed: errorLabel.text = message
    }
}
