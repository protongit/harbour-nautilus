#include <QtQuick>
#include <QTranslator>
#include <QLocale>
#include <QDir>
#include <QTimer>
#include <QVariantMap>

#include <sailfishapp.h>

#include "navidromeclient.h"
#include "selftest.h"

namespace {

QStringList qmlFiles(const QString &base)
{
    QStringList files;
    files << QStringLiteral("harbour-nautilus.qml")
          << QStringLiteral("cover/CoverPage.qml");
    const QStringList dirs = { QStringLiteral("pages"), QStringLiteral("components") };
    for (const QString &dirName : dirs) {
        QDir dir(base + QLatin1Char('/') + dirName);
        const QStringList entries = dir.entryList(QStringList() << QStringLiteral("*.qml"),
                                                  QDir::Files);
        for (const QString &entry : entries)
            files << dirName + QLatin1Char('/') + entry;
    }
    return files;
}

int qmlCheck(const QString &applicationDir)
{
    QQmlEngine engine;
    NavidromeClient client;
    engine.rootContext()->setContextProperty(QStringLiteral("nd"), &client);

    QString base = applicationDir + QStringLiteral("/qml");
    if (!QDir(base).exists())
        base = SailfishApp::pathTo(QStringLiteral("qml")).toLocalFile();

    bool ok = true;
    const QStringList files = qmlFiles(base);
    for (const QString &file : files) {
        QQmlComponent component(&engine, QUrl::fromLocalFile(base + QLatin1Char('/') + file));
        if (component.isError()) {
            ok = false;
            for (const QQmlError &error : component.errors())
                QTextStream(stderr) << file << ": " << error.toString() << "\n";
        } else {
            QTextStream(stdout) << "OK " << file << "\n";
        }
    }
    QTextStream(stdout) << (ok ? "QML CHECK PASSED\n" : "QML CHECK FAILED\n");
    return ok ? 0 : 1;
}

} // namespace

int main(int argc, char *argv[])
{
    QCoreApplication::setOrganizationName(QStringLiteral("org.hensip"));
    QCoreApplication::setApplicationName(QStringLiteral("harbour-nautilus"));

    bool doQmlCheck = false;
    bool doSelfTest = false;
    bool doMprisTest = false;
    QString testServer;
    QString testUser;
    QString testPass;

    for (int i = 1; i < argc; ++i) {
        const QString argument = QString::fromLocal8Bit(argv[i]);
        if (argument == QStringLiteral("--qmlcheck")) {
            doQmlCheck = true;
        } else if (argument == QStringLiteral("--mpris-test")) {
            doMprisTest = true;
        } else if (argument == QStringLiteral("--selftest")) {
            doSelfTest = true;
            if (i + 1 < argc)
                testServer = QString::fromLocal8Bit(argv[i + 1]);
            if (i + 2 < argc)
                testUser = QString::fromLocal8Bit(argv[i + 2]);
            if (i + 3 < argc)
                testPass = QString::fromLocal8Bit(argv[i + 3]);
        }
    }

    if (doSelfTest) {
        qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("minimal"));
        QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
        NavidromeClient client;
        return runSelfTest(client, testServer, testUser, testPass);
    }

    if (doQmlCheck) {
        qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("minimal"));
        QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
        return qmlCheck(QCoreApplication::applicationDirPath());
    }

    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->setResizeMode(QQuickView::SizeRootObjectToView);

    QTranslator translator;
    if (translator.load(QLocale(), QStringLiteral("harbour-nautilus"),
                        QStringLiteral("_"),
                        SailfishApp::pathTo(QStringLiteral("translations")).toLocalFile()))
        app->installTranslator(&translator);

    NavidromeClient client;
    client.setEngine(view->engine());
    view->rootContext()->setContextProperty(QStringLiteral("nd"), &client);

    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-nautilus.qml")));
    if (view->status() == QQuickView::Error) {
        for (const QQmlError &error : view->errors())
            QTextStream(stderr) << error.toString() << "\n";
        return 1;
    }

    if (doMprisTest) {
        // Diagnostic: instantiate the QML root (and its MprisPlayer), restore
        // the stored session, play one random track and keep running so an
        // external MPRIS client can inspect/control it. Do not show a window.
        QTimer poll;
        poll.setInterval(500);
        bool started = false;
        QObject::connect(&poll, &QTimer::timeout, [&]() {
            if (started || !client.ready())
                return;
            started = true;
            QTextStream(stdout) << "MPRISTEST ready server=" << client.serverUrl() << "\n";
            QVariantMap params;
            params.insert(QStringLiteral("size"), 1);
            client.requestJson(QStringLiteral("getRandomSongs"), params,
                               [&client](const QString &error, const QVariantMap &data) {
                if (!error.isEmpty()) {
                    QTextStream(stdout) << "MPRISTEST random failed: " << error << "\n";
                    return;
                }
                const QVariantList songs = data.value(QStringLiteral("randomSongs"))
                                               .toMap().value(QStringLiteral("song")).toList();
                if (songs.isEmpty()) {
                    QTextStream(stdout) << "MPRISTEST no songs\n";
                    return;
                }
                client.playSongs(songs, 0, false);
                QTextStream(stdout) << "MPRISTEST playing: "
                                    << songs.first().toMap().value(QStringLiteral("title")).toString()
                                    << "\n";
            });
        });
        poll.start();
        QTimer::singleShot(45000, app.data(), &QCoreApplication::quit);
        return app->exec();
    }

    view->show();
    return app->exec();
}
