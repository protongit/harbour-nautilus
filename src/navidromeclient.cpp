#include "navidromeclient.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusPendingCall>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMediaContent>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSettings>
#include <QStandardPaths>
#include <QUrlQuery>
#include <QUuid>

#include <algorithm>

namespace {

const char *kClientName = "Nautilus for Sailfish";
const char *kClientVersion = "0.1.0";
const char *kApiVersion = "1.16.1";
const char *kDefaultServer = "http://cine.viewdns.net:4533";

// Sailjail whitelists the AppDataLocation directory, not Qt's default
// ~/.config/<org>/<app>.conf, so always use an explicit path inside it.
QString settingsPath()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dir);
    return dir + QStringLiteral("/settings.ini");
}

QVariantList asList(const QVariant &value)
{
    if (!value.isValid() || value.isNull())
        return QVariantList();
    if (value.type() == QVariant::List)
        return value.toList();
    return QVariantList() << value;
}

void shuffleList(QVariantList &list)
{
    // Qt 5.6 has no QRandomGenerator; qrand is good enough for a play queue.
    for (int i = list.size() - 1; i > 0; --i) {
        const int j = qrand() % (i + 1);
        list.swap(i, j);
    }
}

} // namespace

NavidromeClient::NavidromeClient(QObject *parent)
    : QObject(parent)
    , m_nam(new QNetworkAccessManager(this))
    , m_audio(new QMediaPlayer(this, QMediaPlayer::StreamPlayback))
    , m_progressTimer(new QTimer(this))
{
    QSettings settings(settingsPath(), QSettings::IniFormat);
    m_maxBitRate = settings.value(QStringLiteral("maxBitRate"), 0).toInt();
    m_shuffle = settings.value(QStringLiteral("shuffle"), false).toBool();
    m_repeatMode = qBound(0, settings.value(QStringLiteral("repeatMode"), 0).toInt(), 2);

    qsrand(static_cast<uint>(QDateTime::currentMSecsSinceEpoch() & 0xffffffff));

    m_audio->setNotifyInterval(500);
    m_progressTimer->setInterval(10000);
    connect(m_progressTimer, &QTimer::timeout, this, [this]() {
        if (audioActive() && m_audio->state() == QMediaPlayer::PlayingState
                && !m_scrobbled && m_audio->duration() > 0
                && m_audio->position() >= m_audio->duration() / 2) {
            scrobbleCurrent(true);
            m_scrobbled = true;
        }
    });

    connect(m_audio, &QMediaPlayer::stateChanged, this, [this](QMediaPlayer::State state) {
        if (state == QMediaPlayer::PlayingState) {
            m_progressTimer->start();
            if (!m_scrobbleStarted && audioActive()) {
                m_scrobbleStarted = true;
                scrobbleCurrent(false);
            }
        } else {
            m_progressTimer->stop();
        }
        emit audioStateChanged();
    });
    connect(m_audio, &QMediaPlayer::positionChanged, this, [this]() {
        if (!m_scrobbled && m_audio->duration() > 0
                && m_audio->position() >= m_audio->duration() / 2) {
            scrobbleCurrent(true);
            m_scrobbled = true;
        }
        emit audioPositionChanged();
    });
    connect(m_audio, &QMediaPlayer::durationChanged, this, [this]() {
        emit audioDurationChanged();
    });
    connect(m_audio, &QMediaPlayer::volumeChanged, this, [this](int) {
        emit volumeChanged();
    });
    connect(m_audio, &QMediaPlayer::mediaStatusChanged, this, [this](QMediaPlayer::MediaStatus status) {
        if (status != QMediaPlayer::EndOfMedia || !audioActive())
            return;
        if (!m_scrobbled) {
            scrobbleCurrent(true);
            m_scrobbled = true;
        }
        if (m_repeatMode == 2) {
            m_scrobbled = false;
            m_audio->setPosition(0);
            m_audio->play();
            return;
        }
        if (m_queueIndex + 1 < m_queue.size()) {
            playQueueIndex(m_queueIndex + 1);
        } else if (m_repeatMode == 1 && !m_queue.isEmpty()) {
            playQueueIndex(0);
        } else {
            m_audio->stop();
            emit audioStateChanged();
        }
    });
    connect(m_audio, static_cast<void (QMediaPlayer::*)(QMediaPlayer::Error)>(&QMediaPlayer::error),
            this, [this](QMediaPlayer::Error) {
        m_audioErrorText = m_audio->errorString();
        emit audioError(m_audioErrorText);
    });
    connect(qApp, &QCoreApplication::aboutToQuit, this, [this]() {
        if (audioActive())
            stopAudio();
    });
}

QString NavidromeClient::defaultServerUrl() const
{
    return QString::fromLatin1(kDefaultServer);
}

QString NavidromeClient::version() const
{
    return QString::fromLatin1(kClientVersion);
}

void NavidromeClient::setMaxBitRate(int value)
{
    value = qBound(0, value, 320);
    if (m_maxBitRate == value)
        return;
    m_maxBitRate = value;
    saveSetting(QStringLiteral("maxBitRate"), m_maxBitRate);
    emit maxBitRateChanged();
}

void NavidromeClient::saveSetting(const QString &key, const QVariant &value)
{
    QSettings settings(settingsPath(), QSettings::IniFormat);
    settings.setValue(key, value);
    settings.sync();
}

void NavidromeClient::saveSession()
{
    QSettings settings(settingsPath(), QSettings::IniFormat);
    settings.setValue(QStringLiteral("serverUrl"), m_serverUrl);
    settings.setValue(QStringLiteral("username"), m_username);
    settings.setValue(QStringLiteral("salt"), m_salt);
    settings.setValue(QStringLiteral("token"), m_token);
    settings.sync();
}

void NavidromeClient::clearSession()
{
    QSettings settings(settingsPath(), QSettings::IniFormat);
    settings.remove(QStringLiteral("serverUrl"));
    settings.remove(QStringLiteral("username"));
    settings.remove(QStringLiteral("salt"));
    settings.remove(QStringLiteral("token"));
    settings.sync();
    m_serverUrl.clear();
    m_username.clear();
    m_salt.clear();
    m_token.clear();
    m_serverName.clear();
}

void NavidromeClient::setBusy(bool value)
{
    if (m_busy == value)
        return;
    m_busy = value;
    emit busyChanged();
}

void NavidromeClient::callCallback(const QJSValue &callback, const QString &error, const QVariant &data)
{
    if (!callback.isCallable())
        return;
    QJSValue errorValue = error.isEmpty() ? QJSValue(QJSValue::NullValue) : QJSValue(error);
    QJSValue dataValue = m_engine ? m_engine->toScriptValue(data) : QJSValue();
    QJSValue cb = callback;
    cb.call(QJSValueList() << errorValue << dataValue);
}

void NavidromeClient::requestJson(const QString &endpoint, const QVariantMap &params,
                                  std::function<void(const QString &, const QVariantMap &)> done)
{
    if (m_serverUrl.isEmpty()) {
        if (done)
            done(QStringLiteral("No server configured"), QVariantMap());
        return;
    }

    QUrl url(m_serverUrl + QStringLiteral("/rest/") + endpoint + QStringLiteral(".view"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("u"), m_username);
    query.addQueryItem(QStringLiteral("t"), m_token);
    query.addQueryItem(QStringLiteral("s"), m_salt);
    query.addQueryItem(QStringLiteral("v"), QString::fromLatin1(kApiVersion));
    query.addQueryItem(QStringLiteral("c"), QString::fromLatin1(kClientName));
    query.addQueryItem(QStringLiteral("f"), QStringLiteral("json"));
    for (auto it = params.constBegin(); it != params.constEnd(); ++it)
        query.addQueryItem(it.key(), it.value().toString());
    url.setQuery(query);

    QNetworkRequest request;
    request.setUrl(url);
    request.setRawHeader(QByteArrayLiteral("Accept"), QByteArrayLiteral("application/json"));
    QNetworkReply *reply = m_nam->get(request);
    QTimer::singleShot(30000, reply, SLOT(abort()));

    connect(reply, &QNetworkReply::finished, this,
            [reply, done, endpoint]() {
        reply->deleteLater();
        const QByteArray raw = reply->readAll();
        QString error;
        QVariantMap result;

        if (reply->error() != QNetworkReply::NoError) {
            const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            error = reply->errorString();
            if (status > 0)
                error = QStringLiteral("HTTP %1: %2").arg(status).arg(error);
        }

        if (!raw.isEmpty()) {
            QJsonParseError parseError;
            const QJsonDocument doc = QJsonDocument::fromJson(raw, &parseError);
            if (parseError.error != QJsonParseError::NoError) {
                if (error.isEmpty())
                    error = QStringLiteral("Invalid server response");
            } else if (doc.isObject()) {
                const QVariantMap root = doc.object().toVariantMap();
                const QVariantMap response = root.value(QStringLiteral("subsonic-response")).toMap();
                if (!response.isEmpty()) {
                    if (response.value(QStringLiteral("status")).toString() != QStringLiteral("ok")) {
                        const QVariantMap apiError = response.value(QStringLiteral("error")).toMap();
                        QString message = apiError.value(QStringLiteral("message")).toString();
                        if (message.isEmpty())
                            message = endpoint + QStringLiteral(" failed");
                        const int code = apiError.value(QStringLiteral("code")).toInt();
                        error = code > 0 ? QStringLiteral("%1 (code %2)").arg(message).arg(code)
                                         : message;
                    } else {
                        result = response;
                    }
                } else if (error.isEmpty()) {
                    error = QStringLiteral("Unexpected server response");
                }
            } else if (error.isEmpty()) {
                error = QStringLiteral("Unexpected server response");
            }
        }

        if (done)
            done(error, result);
    });
}

void NavidromeClient::login(const QString &serverUrl, const QString &username, const QString &password)
{
    QString url = serverUrl.trimmed();
    while (url.endsWith(QLatin1Char('/')))
        url.chop(1);
    if (!url.startsWith(QStringLiteral("http://")) && !url.startsWith(QStringLiteral("https://")))
        url.prepend(QStringLiteral("http://"));

    m_serverUrl = url;
    m_username = username;
    const QString salt = QUuid::createUuid().toString().remove(QLatin1Char('{'))
                             .remove(QLatin1Char('}')).remove(QLatin1Char('-'));
    m_salt = salt.left(16);
    m_token = QString::fromLatin1(QCryptographicHash::hash(
                                      (password + m_salt).toUtf8(),
                                      QCryptographicHash::Md5).toHex());
    setBusy(true);

    const QString normalizedUser = username;
    requestJson(QStringLiteral("ping"), QVariantMap(),
                [this, normalizedUser](const QString &error, const QVariantMap &data) {
        setBusy(false);
        if (!error.isEmpty()) {
            m_salt.clear();
            m_token.clear();
            emit loginFailed(error);
            return;
        }
        m_username = normalizedUser;
        m_serverVersion = data.value(QStringLiteral("serverVersion")).toString();
        m_serverType = data.value(QStringLiteral("type")).toString();
        if (m_serverType.isEmpty())
            m_serverType = QStringLiteral("subsonic");
        m_serverName = m_serverType;
        if (m_serverName.compare(QStringLiteral("navidrome"), Qt::CaseInsensitive) == 0)
            m_serverName = QStringLiteral("Navidrome");
        else if (!m_serverName.isEmpty())
            m_serverName[0] = m_serverName.at(0).toUpper();

        saveSession();
        emit sessionChanged();
        emit loginSucceeded();
    });
}

void NavidromeClient::logout()
{
    stopAudio();
    clearSession();
    emit sessionChanged();
}

void NavidromeClient::restoreSession()
{
    QSettings settings(settingsPath(), QSettings::IniFormat);
    m_serverUrl = settings.value(QStringLiteral("serverUrl")).toString();
    m_username = settings.value(QStringLiteral("username")).toString();
    m_salt = settings.value(QStringLiteral("salt")).toString();
    m_token = settings.value(QStringLiteral("token")).toString();

    if (!ready())
        return;

    setBusy(true);
    requestJson(QStringLiteral("ping"), QVariantMap(),
                [this](const QString &error, const QVariantMap &data) {
        setBusy(false);
        if (!error.isEmpty()) {
            if (error.contains(QStringLiteral("code 40"))
                    || error.contains(QStringLiteral("code 41"))
                    || error.contains(QStringLiteral("Wrong username or password"))) {
                clearSession();
                emit sessionChanged();
                return;
            }
            // Network failure: keep the stored session so the user can retry.
            emit sessionChanged();
            return;
        }
        m_serverVersion = data.value(QStringLiteral("serverVersion")).toString();
        m_serverType = data.value(QStringLiteral("type")).toString();
        if (m_serverType.isEmpty())
            m_serverType = QStringLiteral("subsonic");
        m_serverName = m_serverType;
        if (m_serverName.compare(QStringLiteral("navidrome"), Qt::CaseInsensitive) == 0)
            m_serverName = QStringLiteral("Navidrome");
        else if (!m_serverName.isEmpty())
            m_serverName[0] = m_serverName.at(0).toUpper();
        emit sessionChanged();
    });
}

void NavidromeClient::ping(const QJSValue &callback)
{
    const QJSValue cb = callback;
    requestJson(QStringLiteral("ping"), QVariantMap(),
                [this, cb](const QString &error, const QVariantMap &data) {
        callCallback(cb, error, data);
    });
}

// --- Normalization ---------------------------------------------------------

QVariantMap NavidromeClient::normalizeSong(const QVariantMap &raw) const
{
    QVariantMap song;
    const QString id = raw.value(QStringLiteral("id")).toString();
    const QString title = raw.value(QStringLiteral("title")).toString();
    const QString albumId = raw.value(QStringLiteral("albumId")).toString();

    song.insert(QStringLiteral("id"), id);
    song.insert(QStringLiteral("title"),
                title.isEmpty() ? raw.value(QStringLiteral("name")).toString() : title);
    song.insert(QStringLiteral("artist"), raw.value(QStringLiteral("artist")).toString());
    song.insert(QStringLiteral("album"), raw.value(QStringLiteral("album")).toString());
    song.insert(QStringLiteral("albumId"), albumId);
    song.insert(QStringLiteral("artistId"), raw.value(QStringLiteral("artistId")).toString());
    song.insert(QStringLiteral("track"), raw.value(QStringLiteral("track")).toInt());
    song.insert(QStringLiteral("discNumber"), raw.value(QStringLiteral("discNumber")).toInt());
    song.insert(QStringLiteral("year"), raw.value(QStringLiteral("year")).toInt());
    song.insert(QStringLiteral("duration"), raw.value(QStringLiteral("duration")).toInt());
    song.insert(QStringLiteral("suffix"), raw.value(QStringLiteral("suffix")).toString());
    song.insert(QStringLiteral("bitRate"), raw.value(QStringLiteral("bitRate")).toInt());
    song.insert(QStringLiteral("starred"), raw.contains(QStringLiteral("starred")));
    QString coverId = raw.value(QStringLiteral("coverArt")).toString();
    if (coverId.isEmpty())
        coverId = albumId;
    if (coverId.isEmpty())
        coverId = raw.value(QStringLiteral("artistId")).toString();
    song.insert(QStringLiteral("coverId"), coverId);
    return song;
}

QVariantMap NavidromeClient::normalizeAlbum(const QVariantMap &raw) const
{
    QVariantMap album;
    const QString id = raw.value(QStringLiteral("id")).toString();
    QString artist = raw.value(QStringLiteral("displayArtist")).toString();
    if (artist.isEmpty())
        artist = raw.value(QStringLiteral("artist")).toString();
    QString coverId = raw.value(QStringLiteral("coverArt")).toString();
    if (coverId.isEmpty())
        coverId = id;

    album.insert(QStringLiteral("id"), id);
    album.insert(QStringLiteral("name"), raw.value(QStringLiteral("name")).toString());
    album.insert(QStringLiteral("artist"), artist);
    album.insert(QStringLiteral("artistId"), raw.value(QStringLiteral("artistId")).toString());
    album.insert(QStringLiteral("coverId"), coverId);
    album.insert(QStringLiteral("songCount"), raw.value(QStringLiteral("songCount")).toInt());
    album.insert(QStringLiteral("duration"), raw.value(QStringLiteral("duration")).toInt());
    album.insert(QStringLiteral("year"), raw.value(QStringLiteral("year")).toInt());
    album.insert(QStringLiteral("starred"), raw.contains(QStringLiteral("starred")));
    return album;
}

QVariantMap NavidromeClient::normalizeArtist(const QVariantMap &raw) const
{
    QVariantMap artist;
    const QString id = raw.value(QStringLiteral("id")).toString();
    QString coverId = raw.value(QStringLiteral("coverArt")).toString();
    if (coverId.isEmpty())
        coverId = id;

    artist.insert(QStringLiteral("id"), id);
    artist.insert(QStringLiteral("name"), raw.value(QStringLiteral("name")).toString());
    artist.insert(QStringLiteral("coverId"), coverId);
    artist.insert(QStringLiteral("imageUrl"), raw.value(QStringLiteral("artistImageUrl")).toString());
    artist.insert(QStringLiteral("albumCount"), raw.value(QStringLiteral("albumCount")).toInt());
    artist.insert(QStringLiteral("starred"), raw.contains(QStringLiteral("starred")));
    return artist;
}

QVariantMap NavidromeClient::normalizePlaylist(const QVariantMap &raw) const
{
    QVariantMap playlist;
    const QString id = raw.value(QStringLiteral("id")).toString();
    QString coverId = raw.value(QStringLiteral("coverArt")).toString();
    if (coverId.isEmpty())
        coverId = id;

    playlist.insert(QStringLiteral("id"), id);
    playlist.insert(QStringLiteral("name"), raw.value(QStringLiteral("name")).toString());
    playlist.insert(QStringLiteral("comment"), raw.value(QStringLiteral("comment")).toString());
    playlist.insert(QStringLiteral("owner"), raw.value(QStringLiteral("owner")).toString());
    playlist.insert(QStringLiteral("coverId"), coverId);
    playlist.insert(QStringLiteral("songCount"), raw.value(QStringLiteral("songCount")).toInt());
    playlist.insert(QStringLiteral("duration"), raw.value(QStringLiteral("duration")).toInt());
    return playlist;
}

// --- Library methods -------------------------------------------------------

void NavidromeClient::getArtists(const QJSValue &callback)
{
    const QJSValue cb = callback;
    requestJson(QStringLiteral("getArtists"), QVariantMap(),
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        QVariantList out;
        const QVariantList indexes = asList(data.value(QStringLiteral("artists"))
                                                .toMap().value(QStringLiteral("index")));
        for (const QVariant &indexValue : indexes) {
            const QVariantList artists = asList(indexValue.toMap().value(QStringLiteral("artist")));
            for (const QVariant &artist : artists)
                out.append(normalizeArtist(artist.toMap()));
        }
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getArtist(const QString &id, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("id"), id);
    requestJson(QStringLiteral("getArtist"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        const QVariantMap rawArtist = data.value(QStringLiteral("artist")).toMap();
        QVariantList albums;
        const QVariantList rawAlbums = asList(rawArtist.value(QStringLiteral("album")));
        for (const QVariant &album : rawAlbums)
            albums.append(normalizeAlbum(album.toMap()));
        QVariantMap out;
        out.insert(QStringLiteral("artist"), normalizeArtist(rawArtist));
        out.insert(QStringLiteral("albums"), albums);
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getAlbums(const QString &type, int size, int offset, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("type"), type);
    params.insert(QStringLiteral("size"), qBound(1, size, 500));
    params.insert(QStringLiteral("offset"), qMax(0, offset));
    requestJson(QStringLiteral("getAlbumList2"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        QVariantList out;
        const QVariantList rawAlbums = asList(data.value(QStringLiteral("albumList2"))
                                                  .toMap().value(QStringLiteral("album")));
        for (const QVariant &album : rawAlbums)
            out.append(normalizeAlbum(album.toMap()));
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getAlbum(const QString &id, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("id"), id);
    requestJson(QStringLiteral("getAlbum"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        const QVariantMap rawAlbum = data.value(QStringLiteral("album")).toMap();
        QVariantList songs;
        const QVariantList rawSongs = asList(rawAlbum.value(QStringLiteral("song")));
        for (const QVariant &song : rawSongs)
            songs.append(normalizeSong(song.toMap()));
        QVariantMap out;
        out.insert(QStringLiteral("album"), normalizeAlbum(rawAlbum));
        out.insert(QStringLiteral("songs"), songs);
        out.insert(QStringLiteral("notes"), rawAlbum.value(QStringLiteral("notes")).toString());
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getPlaylists(const QJSValue &callback)
{
    const QJSValue cb = callback;
    requestJson(QStringLiteral("getPlaylists"), QVariantMap(),
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        QVariantList out;
        const QVariantList rawPlaylists = asList(data.value(QStringLiteral("playlists"))
                                                     .toMap().value(QStringLiteral("playlist")));
        for (const QVariant &playlist : rawPlaylists)
            out.append(normalizePlaylist(playlist.toMap()));
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getPlaylist(const QString &id, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("id"), id);
    requestJson(QStringLiteral("getPlaylist"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        const QVariantMap rawPlaylist = data.value(QStringLiteral("playlist")).toMap();
        QVariantList songs;
        const QVariantList rawSongs = asList(rawPlaylist.value(QStringLiteral("entry")));
        for (const QVariant &song : rawSongs)
            songs.append(normalizeSong(song.toMap()));
        QVariantMap out;
        out.insert(QStringLiteral("playlist"), normalizePlaylist(rawPlaylist));
        out.insert(QStringLiteral("songs"), songs);
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getStarred(const QJSValue &callback)
{
    const QJSValue cb = callback;
    requestJson(QStringLiteral("getStarred2"), QVariantMap(),
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        const QVariantMap starred = data.value(QStringLiteral("starred2")).toMap();
        QVariantList artists;
        QVariantList albums;
        QVariantList songs;
        for (const QVariant &artist : asList(starred.value(QStringLiteral("artist"))))
            artists.append(normalizeArtist(artist.toMap()));
        for (const QVariant &album : asList(starred.value(QStringLiteral("album"))))
            albums.append(normalizeAlbum(album.toMap()));
        for (const QVariant &song : asList(starred.value(QStringLiteral("song"))))
            songs.append(normalizeSong(song.toMap()));
        QVariantMap out;
        out.insert(QStringLiteral("artists"), artists);
        out.insert(QStringLiteral("albums"), albums);
        out.insert(QStringLiteral("songs"), songs);
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::search(const QString &query, const QJSValue &callback)
{
    const QJSValue cb = callback;
    if (query.trimmed().isEmpty()) {
        QVariantMap empty;
        empty.insert(QStringLiteral("artists"), QVariantList());
        empty.insert(QStringLiteral("albums"), QVariantList());
        empty.insert(QStringLiteral("songs"), QVariantList());
        callCallback(cb, QString(), empty);
        return;
    }
    QVariantMap params;
    params.insert(QStringLiteral("query"), query);
    params.insert(QStringLiteral("artistCount"), 20);
    params.insert(QStringLiteral("albumCount"), 20);
    params.insert(QStringLiteral("songCount"), 30);
    requestJson(QStringLiteral("search3"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        const QVariantMap result = data.value(QStringLiteral("searchResult3")).toMap();
        QVariantList artists;
        QVariantList albums;
        QVariantList songs;
        for (const QVariant &artist : asList(result.value(QStringLiteral("artist"))))
            artists.append(normalizeArtist(artist.toMap()));
        for (const QVariant &album : asList(result.value(QStringLiteral("album"))))
            albums.append(normalizeAlbum(album.toMap()));
        for (const QVariant &song : asList(result.value(QStringLiteral("song"))))
            songs.append(normalizeSong(song.toMap()));
        QVariantMap out;
        out.insert(QStringLiteral("artists"), artists);
        out.insert(QStringLiteral("albums"), albums);
        out.insert(QStringLiteral("songs"), songs);
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getRandomSongs(int size, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("size"), qBound(1, size, 500));
    requestJson(QStringLiteral("getRandomSongs"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        QVariantList out;
        for (const QVariant &song : asList(data.value(QStringLiteral("randomSongs"))
                                               .toMap().value(QStringLiteral("song"))))
            out.append(normalizeSong(song.toMap()));
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::getAllSongs(int size, int offset, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("query"), QString());
    params.insert(QStringLiteral("artistCount"), 0);
    params.insert(QStringLiteral("albumCount"), 0);
    params.insert(QStringLiteral("songCount"), qBound(1, size, 500));
    params.insert(QStringLiteral("songOffset"), qMax(0, offset));
    requestJson(QStringLiteral("search3"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        if (!error.isEmpty()) {
            callCallback(cb, error, QVariant());
            return;
        }
        QVariantList out;
        for (const QVariant &song : asList(data.value(QStringLiteral("searchResult3"))
                                               .toMap().value(QStringLiteral("song"))))
            out.append(normalizeSong(song.toMap()));
        callCallback(cb, QString(), out);
    });
}

void NavidromeClient::setStar(const QString &id, bool starred, const QJSValue &callback)
{
    const QJSValue cb = callback;
    QVariantMap params;
    params.insert(QStringLiteral("id"), id);
    requestJson(starred ? QStringLiteral("star") : QStringLiteral("unstar"), params,
                [this, cb](const QString &error, const QVariantMap &data) {
        callCallback(cb, error, data);
    });
}

// --- URLs ------------------------------------------------------------------

QString NavidromeClient::coverUrl(const QString &coverId, int size) const
{
    if (m_serverUrl.isEmpty() || coverId.isEmpty())
        return QString();
    QUrl url(m_serverUrl + QStringLiteral("/rest/getCoverArt.view"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("u"), m_username);
    query.addQueryItem(QStringLiteral("t"), m_token);
    query.addQueryItem(QStringLiteral("s"), m_salt);
    query.addQueryItem(QStringLiteral("v"), QString::fromLatin1(kApiVersion));
    query.addQueryItem(QStringLiteral("c"), QString::fromLatin1(kClientName));
    query.addQueryItem(QStringLiteral("id"), coverId);
    query.addQueryItem(QStringLiteral("size"), QString::number(qBound(32, size, 1200)));
    url.setQuery(query);
    return url.toString();
}

QString NavidromeClient::streamUrl(const QString &songId) const
{
    if (m_serverUrl.isEmpty() || songId.isEmpty())
        return QString();
    QUrl url(m_serverUrl + QStringLiteral("/rest/stream.view"));
    QUrlQuery query;
    query.addQueryItem(QStringLiteral("u"), m_username);
    query.addQueryItem(QStringLiteral("t"), m_token);
    query.addQueryItem(QStringLiteral("s"), m_salt);
    query.addQueryItem(QStringLiteral("v"), QString::fromLatin1(kApiVersion));
    query.addQueryItem(QStringLiteral("c"), QString::fromLatin1(kClientName));
    query.addQueryItem(QStringLiteral("id"), songId);
    if (m_maxBitRate > 0) {
        query.addQueryItem(QStringLiteral("maxBitRate"), QString::number(m_maxBitRate));
        query.addQueryItem(QStringLiteral("format"), QStringLiteral("mp3"));
    }
    url.setQuery(query);
    return url.toString();
}

QString NavidromeClient::formatTime(int seconds) const
{
    if (seconds < 0)
        seconds = 0;
    const int hours = seconds / 3600;
    const int minutes = (seconds % 3600) / 60;
    const int secs = seconds % 60;
    if (hours > 0) {
        return QStringLiteral("%1:%2:%3").arg(hours)
            .arg(minutes, 2, 10, QLatin1Char('0'))
            .arg(secs, 2, 10, QLatin1Char('0'));
    }
    return QStringLiteral("%1:%2").arg(minutes).arg(secs, 2, 10, QLatin1Char('0'));
}

// --- Playback --------------------------------------------------------------

QVariantMap NavidromeClient::currentSong() const
{
    if (m_queueIndex < 0 || m_queueIndex >= m_queue.size())
        return QVariantMap();
    return m_queue.at(m_queueIndex).toMap();
}

QString NavidromeClient::audioId() const
{
    return currentSong().value(QStringLiteral("id")).toString();
}

QString NavidromeClient::audioTitle() const
{
    return currentSong().value(QStringLiteral("title")).toString();
}

QString NavidromeClient::audioArtist() const
{
    return currentSong().value(QStringLiteral("artist")).toString();
}

QString NavidromeClient::audioAlbum() const
{
    return currentSong().value(QStringLiteral("album")).toString();
}

QString NavidromeClient::audioAlbumId() const
{
    return currentSong().value(QStringLiteral("albumId")).toString();
}

QString NavidromeClient::audioArtistId() const
{
    return currentSong().value(QStringLiteral("artistId")).toString();
}

QString NavidromeClient::audioCoverId() const
{
    return currentSong().value(QStringLiteral("coverId")).toString();
}

bool NavidromeClient::audioStarred() const
{
    return currentSong().value(QStringLiteral("starred")).toBool();
}

bool NavidromeClient::audioActive() const
{
    return m_queueIndex >= 0 && m_queueIndex < m_queue.size()
            && !currentSong().value(QStringLiteral("id")).toString().isEmpty();
}

int NavidromeClient::audioState() const
{
    switch (m_audio->state()) {
    case QMediaPlayer::PlayingState: return 1;
    case QMediaPlayer::PausedState: return 2;
    default: return 0;
    }
}

qint64 NavidromeClient::audioPosition() const
{
    return m_audio->position();
}

qint64 NavidromeClient::audioDuration() const
{
    // Before the stream reports its duration, fall back to the song metadata.
    if (m_audio->duration() > 0)
        return m_audio->duration();
    return currentSong().value(QStringLiteral("duration")).toInt() * 1000;
}

int NavidromeClient::audioQueueIndex() const
{
    return m_queueIndex;
}

int NavidromeClient::audioQueueLength() const
{
    return m_queue.size();
}

bool NavidromeClient::shuffle() const
{
    return m_shuffle;
}

int NavidromeClient::repeatMode() const
{
    return m_repeatMode;
}

void NavidromeClient::playSongs(const QVariantList &songs, int index, bool shuffle)
{
    if (songs.isEmpty())
        return;

    QVariantList base;
    for (const QVariant &value : songs) {
        const QVariantMap song = normalizeSong(value.toMap());
        if (!song.value(QStringLiteral("id")).toString().isEmpty())
            base.append(song);
    }
    if (base.isEmpty())
        return;

    m_baseQueue = base;
    m_queue = base;
    m_queueIndex = qBound(0, index, m_queue.size() - 1);
    m_shuffle = shuffle;
    saveSetting(QStringLiteral("shuffle"), m_shuffle);
    emit shuffleChanged();

    rebuildQueueForShuffle();
    emit audioQueueChanged();
    loadQueueIndex(m_queueIndex);
}

void NavidromeClient::rebuildQueueForShuffle()
{
    if (m_queue.isEmpty() || m_queueIndex < 0 || m_queueIndex >= m_queue.size())
        return;
    const QVariantMap current = m_queue.at(m_queueIndex).toMap();
    const QString currentId = current.value(QStringLiteral("id")).toString();

    if (m_shuffle) {
        QVariantList rest;
        for (int i = 0; i < m_queue.size(); ++i) {
            if (i == m_queueIndex)
                continue;
            rest.append(m_queue.at(i));
        }
        shuffleList(rest);
        m_queue.clear();
        m_queue.append(current);
        for (const QVariant &song : rest)
            m_queue.append(song);
        m_queueIndex = 0;
    } else {
        if (m_baseQueue.isEmpty())
            return;
        m_queue = m_baseQueue;
        int found = -1;
        for (int i = 0; i < m_queue.size(); ++i) {
            if (m_queue.at(i).toMap().value(QStringLiteral("id")).toString() == currentId) {
                found = i;
                break;
            }
        }
        m_queueIndex = found >= 0 ? found : 0;
    }
    emit audioQueueChanged();
}

void NavidromeClient::loadQueueIndex(int index, qint64 startMs)
{
    Q_UNUSED(startMs)
    if (index < 0 || index >= m_queue.size())
        return;
    m_queueIndex = index;
    m_scrobbled = false;
    m_scrobbleStarted = false;
    m_audioErrorText.clear();
    emit audioMetaChanged();
    emit audioQueueChanged();

    const QString id = audioId();
    if (id.isEmpty())
        return;
    m_audio->setMedia(QMediaContent(QUrl(streamUrl(id))));
    m_audio->play();
    if (!m_scrobbleStarted) {
        m_scrobbleStarted = true;
        scrobbleCurrent(false);
    }
}

void NavidromeClient::playQueueIndex(int index, qint64 startMs)
{
    loadQueueIndex(index, startMs);
}

void NavidromeClient::playAudio()
{
    if (audioActive() && m_audio->state() != QMediaPlayer::PlayingState)
        m_audio->play();
}

void NavidromeClient::pauseAudio()
{
    if (audioActive() && m_audio->state() == QMediaPlayer::PlayingState)
        m_audio->pause();
}

void NavidromeClient::toggleAudio()
{
    if (!audioActive())
        return;
    if (m_audio->state() == QMediaPlayer::PlayingState)
        m_audio->pause();
    else
        m_audio->play();
}

void NavidromeClient::stopAudio()
{
    m_progressTimer->stop();
    m_audio->stop();
    m_audio->setMedia(QMediaContent());
    m_queue.clear();
    m_baseQueue.clear();
    m_queueIndex = -1;
    m_scrobbled = false;
    m_scrobbleStarted = false;
    emit audioMetaChanged();
    emit audioStateChanged();
    emit audioQueueChanged();
}

void NavidromeClient::nextAudio()
{
    if (m_queue.isEmpty())
        return;
    if (m_queueIndex + 1 < m_queue.size())
        loadQueueIndex(m_queueIndex + 1);
    else if (m_repeatMode == 1)
        loadQueueIndex(0);
}

void NavidromeClient::previousAudio()
{
    if (m_queue.isEmpty())
        return;
    if (m_audio->position() > 3000) {
        m_audio->setPosition(0);
        emit audioSeeked(0);
        return;
    }
    if (m_queueIndex > 0)
        loadQueueIndex(m_queueIndex - 1);
    else if (m_repeatMode == 1)
        loadQueueIndex(m_queue.size() - 1);
    else {
        m_audio->setPosition(0);
        emit audioSeeked(0);
    }
}

void NavidromeClient::seekAudio(qint64 positionMs)
{
    if (!audioActive())
        return;
    m_audio->setPosition(positionMs);
    emit audioSeeked(positionMs);
}

void NavidromeClient::setVolume(int value)
{
    value = qBound(0, value, 100);
    if (m_audio->volume() == value)
        return;
    m_audio->setVolume(value);
}

void NavidromeClient::setShuffle(bool value)
{
    if (m_shuffle != value)
        toggleShuffle();
}

void NavidromeClient::toggleShuffle()
{
    m_shuffle = !m_shuffle;
    rebuildQueueForShuffle();
    saveSetting(QStringLiteral("shuffle"), m_shuffle);
    emit shuffleChanged();
}

void NavidromeClient::cycleRepeat()
{
    m_repeatMode = (m_repeatMode + 1) % 3;
    saveSetting(QStringLiteral("repeatMode"), m_repeatMode);
    emit repeatModeChanged();
}

void NavidromeClient::setRepeatMode(int mode)
{
    mode = qBound(0, mode, 2);
    if (m_repeatMode == mode)
        return;
    m_repeatMode = mode;
    saveSetting(QStringLiteral("repeatMode"), m_repeatMode);
    emit repeatModeChanged();
}

void NavidromeClient::toggleStarCurrent()
{
    const QVariantMap song = currentSong();
    const QString id = song.value(QStringLiteral("id")).toString();
    if (id.isEmpty())
        return;
    const bool starred = !song.value(QStringLiteral("starred")).toBool();
    setStar(id, starred, QJSValue());
    for (int i = 0; i < m_queue.size(); ++i) {
        QVariantMap entry = m_queue.at(i).toMap();
        if (entry.value(QStringLiteral("id")).toString() == id) {
            entry.insert(QStringLiteral("starred"), starred);
            m_queue[i] = entry;
        }
    }
    for (int i = 0; i < m_baseQueue.size(); ++i) {
        QVariantMap entry = m_baseQueue.at(i).toMap();
        if (entry.value(QStringLiteral("id")).toString() == id) {
            entry.insert(QStringLiteral("starred"), starred);
            m_baseQueue[i] = entry;
        }
    }
    emit audioMetaChanged();
    emit audioQueueChanged();
}

void NavidromeClient::scrobbleCurrent(bool submission)
{
    if (!ready())
        return;
    const QString id = audioId();
    if (id.isEmpty())
        return;
    QVariantMap params;
    params.insert(QStringLiteral("id"), id);
    params.insert(QStringLiteral("submission"), submission ? QStringLiteral("true")
                                                          : QStringLiteral("false"));
    if (submission)
        params.insert(QStringLiteral("time"), QDateTime::currentMSecsSinceEpoch());
    requestJson(QStringLiteral("scrobble"), params, nullptr);
}

void NavidromeClient::setDisplayBlanking(bool prevent)
{
    QDBusInterface mce(QStringLiteral("com.nokia.mce"),
                       QStringLiteral("/com/nokia/mce/request"),
                       QStringLiteral("com.nokia.mce.request"),
                       QDBusConnection::systemBus(), this);
    mce.asyncCall(prevent ? QStringLiteral("req_display_blanking_pause")
                          : QStringLiteral("req_display_cancel_blanking_pause"));
}
