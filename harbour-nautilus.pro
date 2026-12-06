TARGET = harbour-nautilus

CONFIG += sailfishapp c++11 link_pkgconfig sailfishapp_i18n
QT += quick network multimedia dbus

# sailfishapp is added by the feature, but adding it explicitly avoids a
# link line that is missing -lsailfishapp.
PKGCONFIG += sailfishapp

SOURCES += \
    src/main.cpp \
    src/navidromeclient.cpp \
    src/selftest.cpp

HEADERS += \
    src/navidromeclient.h \
    src/selftest.h

DISTFILES += \
    qml/harbour-nautilus.qml \
    qml/pages/LoginPage.qml \
    qml/pages/HomePage.qml \
    qml/pages/ArtistsPage.qml \
    qml/pages/ArtistPage.qml \
    qml/pages/AlbumsPage.qml \
    qml/pages/AlbumPage.qml \
    qml/pages/SongsPage.qml \
    qml/pages/PlaylistsPage.qml \
    qml/pages/PlaylistPage.qml \
    qml/pages/FavoritesPage.qml \
    qml/pages/SearchPage.qml \
    qml/pages/PlayerPage.qml \
    qml/pages/SettingsPage.qml \
    qml/components/CoverArt.qml \
    qml/components/AlbumTile.qml \
    qml/components/AlbumGridDelegate.qml \
    qml/components/TrackDelegate.qml \
    qml/components/NowPlayingBar.qml \
    qml/images/cover-placeholder.png \
    qml/cover/CoverPage.qml \
    harbour-nautilus.desktop \
    rpm/harbour-nautilus.spec \
    README.md \
    LICENSE \
    CHANGELOG.md

TRANSLATIONS += translations/harbour-nautilus-es.ts

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172 256x256
