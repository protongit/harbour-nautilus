#ifndef NAVIDROMECLIENT_H
#define NAVIDROMECLIENT_H

#include <QJSValue>
#include <QJSEngine>
#include <QMediaPlayer>
#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

#include <functional>

// Thin asynchronous client for the Subsonic / OpenSubsonic API exposed by
// Navidrome. All network activity happens on the main thread (Sailfish
// requirement: never create a QNetworkAccessManager in a worker thread).
class NavidromeClient : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString defaultServerUrl READ defaultServerUrl CONSTANT)
    Q_PROPERTY(QString serverUrl READ serverUrl NOTIFY sessionChanged)
    Q_PROPERTY(QString username READ username NOTIFY sessionChanged)
    Q_PROPERTY(QString serverName READ serverName NOTIFY sessionChanged)
    Q_PROPERTY(QString serverVersion READ serverVersion NOTIFY sessionChanged)
    Q_PROPERTY(QString serverType READ serverType NOTIFY sessionChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY sessionChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString version READ version CONSTANT)
    Q_PROPERTY(int maxBitRate READ maxBitRate WRITE setMaxBitRate NOTIFY maxBitRateChanged)

    // Global audio session: keeps playing across pages and while covered.
    Q_PROPERTY(QString audioId READ audioId NOTIFY audioMetaChanged)
    Q_PROPERTY(QString audioTitle READ audioTitle NOTIFY audioMetaChanged)
    Q_PROPERTY(QString audioArtist READ audioArtist NOTIFY audioMetaChanged)
    Q_PROPERTY(QString audioAlbum READ audioAlbum NOTIFY audioMetaChanged)
    Q_PROPERTY(QString audioAlbumId READ audioAlbumId NOTIFY audioMetaChanged)
    Q_PROPERTY(QString audioArtistId READ audioArtistId NOTIFY audioMetaChanged)
    Q_PROPERTY(QString audioCoverId READ audioCoverId NOTIFY audioMetaChanged)
    Q_PROPERTY(bool audioStarred READ audioStarred NOTIFY audioMetaChanged)
    Q_PROPERTY(bool audioActive READ audioActive NOTIFY audioMetaChanged)
    Q_PROPERTY(int audioState READ audioState NOTIFY audioStateChanged)
    Q_PROPERTY(qint64 audioPosition READ audioPosition NOTIFY audioPositionChanged)
    Q_PROPERTY(qint64 audioDuration READ audioDuration NOTIFY audioDurationChanged)
    Q_PROPERTY(int audioQueueIndex READ audioQueueIndex NOTIFY audioQueueChanged)
    Q_PROPERTY(int audioQueueLength READ audioQueueLength NOTIFY audioQueueChanged)
    Q_PROPERTY(bool shuffle READ shuffle NOTIFY shuffleChanged)
    Q_PROPERTY(int repeatMode READ repeatMode NOTIFY repeatModeChanged)
    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(QString audioErrorText READ audioErrorText NOTIFY audioError)

public:
    explicit NavidromeClient(QObject *parent = nullptr);

    QString defaultServerUrl() const;
    QString serverUrl() const { return m_serverUrl; }
    QString username() const { return m_username; }
    QString serverName() const { return m_serverName; }
    QString serverVersion() const { return m_serverVersion; }
    QString serverType() const { return m_serverType; }
    bool ready() const { return !m_token.isEmpty() && !m_salt.isEmpty() && !m_serverUrl.isEmpty(); }
    bool busy() const { return m_busy; }
    QString version() const;
    int maxBitRate() const { return m_maxBitRate; }
    void setMaxBitRate(int value);

    void setEngine(QJSEngine *engine) { m_engine = engine; }

    Q_INVOKABLE void login(const QString &serverUrl, const QString &username, const QString &password);
    Q_INVOKABLE void logout();
    Q_INVOKABLE void restoreSession();

    // Library (callbacks receive (error, data), like the Jellyfin client).
    Q_INVOKABLE void ping(const QJSValue &callback);
    Q_INVOKABLE void getArtists(const QJSValue &callback);
    Q_INVOKABLE void getArtist(const QString &id, const QJSValue &callback);
    Q_INVOKABLE void getAlbums(const QString &type, int size, int offset, const QJSValue &callback);
    Q_INVOKABLE void getAlbum(const QString &id, const QJSValue &callback);
    Q_INVOKABLE void getPlaylists(const QJSValue &callback);
    Q_INVOKABLE void getPlaylist(const QString &id, const QJSValue &callback);
    Q_INVOKABLE void getStarred(const QJSValue &callback);
    Q_INVOKABLE void search(const QString &query, const QJSValue &callback);
    Q_INVOKABLE void getRandomSongs(int size, const QJSValue &callback);
    Q_INVOKABLE void getAllSongs(int size, int offset, const QJSValue &callback);
    Q_INVOKABLE void setStar(const QString &id, bool starred, const QJSValue &callback);

    Q_INVOKABLE QString coverUrl(const QString &coverId, int size) const;
    Q_INVOKABLE QString streamUrl(const QString &songId) const;
    Q_INVOKABLE QString formatTime(int seconds) const;

    // Playback. The queue is a list of normalized song maps.
    Q_INVOKABLE void playSongs(const QVariantList &songs, int index, bool shuffle);
    Q_INVOKABLE void playAudio();
    Q_INVOKABLE void pauseAudio();
    Q_INVOKABLE void toggleAudio();
    Q_INVOKABLE void stopAudio();
    Q_INVOKABLE void nextAudio();
    Q_INVOKABLE void previousAudio();
    Q_INVOKABLE void seekAudio(qint64 positionMs);
    Q_INVOKABLE void setShuffle(bool value);
    Q_INVOKABLE void toggleShuffle();
    Q_INVOKABLE void setRepeatMode(int mode);
    Q_INVOKABLE void cycleRepeat();
    Q_INVOKABLE void toggleStarCurrent();

    QString audioId() const;
    QString audioTitle() const;
    QString audioArtist() const;
    QString audioAlbum() const;
    QString audioAlbumId() const;
    QString audioArtistId() const;
    QString audioCoverId() const;
    bool audioStarred() const;
    bool audioActive() const;
    int audioState() const;
    qint64 audioPosition() const;
    qint64 audioDuration() const;
    int audioQueueIndex() const;
    int audioQueueLength() const;
    bool shuffle() const;
    int repeatMode() const;
    int volume() const { return m_audio->volume(); }
    void setVolume(int value);
    QString audioErrorText() const { return m_audioErrorText; }

    // C++ request used by the selftest.
    void requestJson(const QString &endpoint, const QVariantMap &params,
                     std::function<void(const QString &, const QVariantMap &)> done);

    Q_INVOKABLE void setDisplayBlanking(bool prevent);

signals:
    void sessionChanged();
    void busyChanged();
    void loginSucceeded();
    void loginFailed(const QString &message);
    void maxBitRateChanged();
    void audioMetaChanged();
    void audioStateChanged();
    void audioPositionChanged();
    void audioDurationChanged();
    void audioQueueChanged();
    void shuffleChanged();
    void repeatModeChanged();
    void volumeChanged();
    void audioSeeked(qint64 position);
    void audioError(const QString &message);

private:
    void setBusy(bool value);
    void callCallback(const QJSValue &callback, const QString &error, const QVariant &data);
    void loadQueueIndex(int index, qint64 startMs = 0);
    void playQueueIndex(int index, qint64 startMs = 0);
    void rebuildQueueForShuffle();
    void scrobbleCurrent(bool submission);
    void saveSession();
    void clearSession();
    void saveSetting(const QString &key, const QVariant &value);

    QVariantMap normalizeSong(const QVariantMap &raw) const;
    QVariantMap normalizeAlbum(const QVariantMap &raw) const;
    QVariantMap normalizeArtist(const QVariantMap &raw) const;
    QVariantMap normalizePlaylist(const QVariantMap &raw) const;
    QVariantMap currentSong() const;

    QNetworkAccessManager *m_nam;
    QJSEngine *m_engine = nullptr;
    QMediaPlayer *m_audio;
    QTimer *m_progressTimer;

    QString m_serverUrl;
    QString m_username;
    QString m_serverName;
    QString m_serverVersion = QStringLiteral("0.65.0");
    QString m_serverType = QStringLiteral("navidrome");
    QString m_salt;
    QString m_token;
    bool m_busy = false;
    int m_maxBitRate = 0;

    QVariantList m_queue;
    QVariantList m_baseQueue;
    int m_queueIndex = -1;
    bool m_shuffle = false;
    int m_repeatMode = 0;
    bool m_scrobbled = false;
    bool m_scrobbleStarted = false;
    QString m_audioErrorText;
};

#endif // NAVIDROMECLIENT_H
