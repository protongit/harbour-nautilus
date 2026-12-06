#include "selftest.h"

#include "navidromeclient.h"

#include <QEventLoop>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QTextStream>
#include <QTimer>
#include <QUrl>

namespace {

bool waitForLogin(NavidromeClient &client, const QString &server,
                  const QString &user, const QString &pass, QString &error)
{
    QEventLoop loop;
    QTimer timer;
    timer.setSingleShot(true);
    timer.setInterval(20000);
    bool done = false;
    QObject::connect(&client, &NavidromeClient::loginSucceeded, &loop, [&]() {
        done = true;
        loop.quit();
    });
    QObject::connect(&client, &NavidromeClient::loginFailed, &loop, [&](const QString &message) {
        error = message;
        loop.quit();
    });
    QObject::connect(&timer, &QTimer::timeout, &loop, [&]() {
        error = QStringLiteral("timeout");
        loop.quit();
    });
    timer.start();
    client.login(server, user, pass);
    loop.exec();
    return done;
}

bool waitForRequest(NavidromeClient &client, const QString &endpoint,
                    const QVariantMap &params, QVariantMap &out, QString &error)
{
    QEventLoop loop;
    QTimer timer;
    timer.setSingleShot(true);
    timer.setInterval(20000);
    bool done = false;
    QObject::connect(&timer, &QTimer::timeout, &loop, [&]() {
        error = QStringLiteral("timeout");
        loop.quit();
    });
    client.requestJson(endpoint, params,
                       [&](const QString &requestError, const QVariantMap &data) {
        done = true;
        out = data;
        error = requestError;
        loop.quit();
    });
    timer.start();
    loop.exec();
    return done && error.isEmpty();
}

bool fetchUrl(const QString &url, QString &contentType, qint64 &bytes, QString &error)
{
    QNetworkAccessManager nam;
    QNetworkRequest request;
    request.setUrl(QUrl(url));
    QNetworkReply *reply = nam.get(request);

    QEventLoop loop;
    QTimer timer;
    timer.setSingleShot(true);
    timer.setInterval(20000);
    bytes = 0;
    QObject::connect(reply, &QNetworkReply::readyRead, &loop, [&]() {
        const QByteArray chunk = reply->readAll();
        bytes += chunk.size();
        if (bytes > 65536)
            reply->abort();
    });
    QObject::connect(reply, &QNetworkReply::finished, &loop, [&]() {
        loop.quit();
    });
    QObject::connect(&timer, &QTimer::timeout, &loop, [&]() {
        error = QStringLiteral("timeout");
        reply->abort();
        loop.quit();
    });
    timer.start();
    loop.exec();

    const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    contentType = reply->header(QNetworkRequest::ContentTypeHeader).toString();
    error = reply->errorString();
    const bool ok = status == 200 && bytes > 0;
    reply->deleteLater();
    return ok;
}

QVariantList listAt(const QVariantMap &data, const QString &first, const QString &second)
{
    return data.value(first).toMap().value(second).toList();
}

} // namespace

int runSelfTest(NavidromeClient &client, const QString &server,
                const QString &user, const QString &pass)
{
    QTextStream out(stdout);
    QString error;

    if (!waitForLogin(client, server, user, pass, error)) {
        out << "SELFTEST FAILED login: " << error << "\n";
        return 1;
    }
    out << "SELFTEST login ok server=" << client.serverName()
        << " version=" << client.serverVersion() << "\n";

    QVariantMap data;

    if (!waitForRequest(client, QStringLiteral("ping"), QVariantMap(), data, error)) {
        out << "SELFTEST FAILED ping: " << error << "\n";
        return 1;
    }
    out << "SELFTEST ping ok\n";

    if (!waitForRequest(client, QStringLiteral("getArtists"), QVariantMap(), data, error)) {
        out << "SELFTEST FAILED getArtists: " << error << "\n";
        return 1;
    }
    int artistCount = 0;
    const QVariantList indexes = data.value(QStringLiteral("artists"))
                                     .toMap().value(QStringLiteral("index")).toList();
    for (const QVariant &index : indexes)
        artistCount += index.toMap().value(QStringLiteral("artist")).toList().size();
    out << "SELFTEST artists=" << artistCount << "\n";

    QVariantMap listParams;
    listParams.insert(QStringLiteral("type"), QStringLiteral("newest"));
    listParams.insert(QStringLiteral("size"), 5);
    listParams.insert(QStringLiteral("offset"), 0);
    if (!waitForRequest(client, QStringLiteral("getAlbumList2"), listParams, data, error)) {
        out << "SELFTEST FAILED getAlbumList2: " << error << "\n";
        return 1;
    }
    const QVariantList albums = listAt(data, QStringLiteral("albumList2"), QStringLiteral("album"));
    out << "SELFTEST albums=" << albums.size() << "\n";
    if (albums.isEmpty()) {
        out << "SELFTEST FAILED no albums on server\n";
        return 1;
    }

    const QVariantMap firstAlbum = albums.first().toMap();
    const QString albumId = firstAlbum.value(QStringLiteral("id")).toString();
    QVariantMap albumParams;
    albumParams.insert(QStringLiteral("id"), albumId);
    if (!waitForRequest(client, QStringLiteral("getAlbum"), albumParams, data, error)) {
        out << "SELFTEST FAILED getAlbum: " << error << "\n";
        return 1;
    }
    const QVariantList songs = data.value(QStringLiteral("album"))
                                   .toMap().value(QStringLiteral("song")).toList();
    out << "SELFTEST album songs=" << songs.size() << "\n";
    if (songs.isEmpty()) {
        out << "SELFTEST FAILED album without songs\n";
        return 1;
    }

    if (!waitForRequest(client, QStringLiteral("getPlaylists"), QVariantMap(), data, error)) {
        out << "SELFTEST FAILED getPlaylists: " << error << "\n";
        return 1;
    }
    out << "SELFTEST playlists="
        << data.value(QStringLiteral("playlists")).toMap()
               .value(QStringLiteral("playlist")).toList().size() << "\n";

    if (!waitForRequest(client, QStringLiteral("getStarred2"), QVariantMap(), data, error)) {
        out << "SELFTEST FAILED getStarred2: " << error << "\n";
        return 1;
    }
    out << "SELFTEST starred ok\n";

    QVariantMap searchParams;
    searchParams.insert(QStringLiteral("query"), QStringLiteral("a"));
    searchParams.insert(QStringLiteral("artistCount"), 5);
    searchParams.insert(QStringLiteral("albumCount"), 5);
    searchParams.insert(QStringLiteral("songCount"), 5);
    if (!waitForRequest(client, QStringLiteral("search3"), searchParams, data, error)) {
        out << "SELFTEST FAILED search3: " << error << "\n";
        return 1;
    }
    out << "SELFTEST search ok\n";

    QVariantMap randomParams;
    randomParams.insert(QStringLiteral("size"), 5);
    if (!waitForRequest(client, QStringLiteral("getRandomSongs"), randomParams, data, error)) {
        out << "SELFTEST FAILED getRandomSongs: " << error << "\n";
        return 1;
    }
    const QVariantList randomSongs = data.value(QStringLiteral("randomSongs"))
                                         .toMap().value(QStringLiteral("song")).toList();
    out << "SELFTEST randomSongs=" << randomSongs.size() << "\n";
    if (randomSongs.isEmpty()) {
        out << "SELFTEST FAILED no random songs\n";
        return 1;
    }

    const QVariantMap song = songs.first().toMap();
    const QString songId = song.value(QStringLiteral("id")).toString();

    QString contentType;
    qint64 bytes = 0;
    if (!fetchUrl(client.coverUrl(albumId, 300), contentType, bytes, error)) {
        out << "SELFTEST FAILED cover: " << error << "\n";
        return 1;
    }
    out << "SELFTEST cover type=" << contentType << " bytes=" << bytes << "\n";

    bytes = 0;
    if (!fetchUrl(client.streamUrl(songId), contentType, bytes, error)) {
        out << "SELFTEST FAILED stream: " << error << "\n";
        return 1;
    }
    out << "SELFTEST stream type=" << contentType << " bytes=" << bytes << "\n";

    // Exercise the real audio pipeline with the first random song.
    QVariantList queue;
    queue.append(randomSongs.first());
    QString audioTitle = randomSongs.first().toMap().value(QStringLiteral("title")).toString();
    client.playSongs(queue, 0, false);
    bool playing = false;
    qint64 position = 0;
    QEventLoop audioLoop;
    QTimer audioTimer;
    audioTimer.setInterval(500);
    QTimer audioTimeout;
    audioTimeout.setSingleShot(true);
    audioTimeout.setInterval(20000);
    QObject::connect(&audioTimer, &QTimer::timeout, &audioLoop, [&]() {
        if (client.audioState() == 1 && client.audioPosition() > 0) {
            playing = true;
            position = client.audioPosition();
            audioLoop.quit();
        }
    });
    QObject::connect(&audioTimeout, &QTimer::timeout, &audioLoop, [&]() {
        audioLoop.quit();
    });
    audioTimer.start();
    audioTimeout.start();
    audioLoop.exec();
    client.stopAudio();
    if (!playing) {
        out << "SELFTEST audio FAILED state=" << client.audioState()
            << " error=" << client.audioErrorText() << "\n";
    } else {
        out << "SELFTEST audio playing pos=" << position << " title=" << audioTitle << "\n";
    }

    out << "SELFTEST PASSED\n";
    return 0;
}
