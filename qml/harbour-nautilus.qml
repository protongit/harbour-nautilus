import QtQuick 2.2
import Sailfish.Silica 1.0
import Amber.Mpris 1.0
import "pages"

ApplicationWindow {
    id: app
    objectName: "appWindow"
    initialPage: Component { LoginPage { } }
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    allowedOrientations: defaultAllowedOrientations

    // Publish the global player over MPRIS so Sailfish media controls, the
    // lock screen and smartwatch bridges (harbour-amazfish / Garmin) can see
    // the current track and send play/pause/next/previous commands.
    MprisPlayer {
        id: mpris
        serviceName: "Nautilus"
        identity: qsTr("Nautilus")
        desktopEntry: "harbour-nautilus"

        canControl: true
        canPlay: true
        canPause: true
        canGoNext: nd.audioActive
        canGoPrevious: nd.audioActive
        canSeek: nd.audioActive
        canQuit: false
        canRaise: false
        canSetFullscreen: false
        hasShuffle: true
        hasLoopStatus: true

        maximumRate: 1.0
        minimumRate: 1.0
        rate: 1.0
        shuffle: nd.shuffle
        loopStatus: nd.repeatMode === 2 ? Mpris.LoopTrack
                    : (nd.repeatMode === 1 ? Mpris.LoopPlaylist : Mpris.LoopNone)
        volume: nd.volume / 100.0
        playbackStatus: nd.audioState === 1 ? Mpris.Playing
                        : (nd.audioState === 2 ? Mpris.Paused : Mpris.Stopped)

        supportedUriSchemes: ["http", "https"]
        supportedMimeTypes: ["audio/mpeg", "audio/flac", "audio/ogg",
                             "audio/aac", "audio/mp4"]

        function trackPath(id) {
            var clean = id.replace(/[^A-Za-z0-9_]/g, "_")
            return "/org/nautilus/track/" + (clean.length > 0 ? clean : "none")
        }

        function syncMetadata() {
            if (!nd.audioActive) {
                metaData.title = ""
                metaData.albumTitle = ""
                metaData.albumArtist = []
                metaData.contributingArtist = []
                metaData.artUrl = ""
                metaData.duration = 0
                metaData.trackId = "/org/mpris/MediaPlayer2/TrackList/NoTrack"
                return
            }
            metaData.title = nd.audioTitle
            metaData.albumTitle = nd.audioAlbum
            metaData.albumArtist = nd.audioArtist.length > 0 ? [nd.audioArtist] : []
            metaData.contributingArtist = nd.audioArtist.length > 0 ? [nd.audioArtist] : []
            metaData.artUrl = nd.audioCoverId.length > 0
                    ? nd.coverUrl(nd.audioCoverId, 600) : ""
            metaData.duration = nd.audioDuration
            metaData.trackId = trackPath(nd.audioId)
        }

        function syncDuration() {
            if (nd.audioActive)
                metaData.duration = nd.audioDuration
        }

        onPlayRequested: nd.playAudio()
        onPauseRequested: nd.pauseAudio()
        onPlayPauseRequested: nd.toggleAudio()
        onStopRequested: nd.stopAudio()
        onNextRequested: nd.nextAudio()
        onPreviousRequested: nd.previousAudio()
        onSeekRequested: {
            var target = nd.audioPosition + offset
            if (target < 0)
                target = 0
            if (nd.audioDuration > 0 && target > nd.audioDuration)
                target = nd.audioDuration
            nd.seekAudio(target)
        }
        onSetPositionRequested: {
            if (String(metaData.trackId) === trackId)
                nd.seekAudio(position)
        }
        onShuffleRequested: nd.setShuffle(shuffle)
        onLoopStatusRequested: nd.setRepeatMode(
                                   loopStatus === Mpris.LoopTrack ? 2
                                   : (loopStatus === Mpris.LoopPlaylist ? 1 : 0))
        onVolumeRequested: nd.volume = Math.round(volume * 100)
        onPositionRequested: position = nd.audioPosition

        Component.onCompleted: syncMetadata()
    }

    Connections {
        target: nd
        onAudioMetaChanged: {
            mpris.syncMetadata()
            mpris.position = 0
        }
        onAudioDurationChanged: mpris.syncDuration()
        onAudioSeeked: mpris.seeked(position)
    }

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
}
