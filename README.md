# Nautilus

A native Sailfish OS client for [Navidrome](https://www.navidrome.org/) and
other Subsonic / OpenSubsonic music servers.

## Features

- Sign in with a Navidrome (Subsonic API) account. The password is turned into
  a salted MD5 token at login and only the token, salt and username are stored
  on the device.
- Home screen with quick access to artists, albums, songs, playlists and
  favourites, plus recently added and recently played carousels.
- Artist and album browsing with cover art, album details and track lists.
- Playlists and starred (favourite) artists, albums and songs.
- Library search across artists, albums and songs.
- Global audio queue: playback keeps running while you browse or while the app
  is covered. Shuffle, repeat (off/all/one), previous/next, seek and star the
  current track.
- Lock-screen cover with play/pause and next controls.
- MPRIS2 support: the current track and play/pause/next/previous/seek/shuffle
  controls are visible to Sailfish and to watch bridges such as
  harbour-amazfish (Garmin).
- Optional transcoding quality (original, 320/192/128/96 kbps) for slow
  connections.

## Smartwatch (Garmin / Amazfish)

Nautilus publishes a standard MPRIS2 player on the session bus. With
[harbour-amazfish](https://github.com/Amazfish/harbour-amazfish) the Garmin
music widget shows the current title, artist and album, and its play/pause,
next and previous buttons control Nautilus. Start playback in Nautilus at
least once after installing an update so the old app instance is replaced.


## Build

Requires the Sailfish SDK with the `SailfishOS-5.1.0.11-aarch64` target:

```sh
sfdk -c target=SailfishOS-5.1.0.11-aarch64 build
```

The RPM is written to `RPMS/harbour-nautilus-<version>-1.aarch64.rpm`.

## Install

```sh
scp RPMS/harbour-nautilus-*.aarch64.rpm defaultuser@<phone>:/home/defaultuser/
ssh -t defaultuser@<phone> \
  'devel-su pkcon install-local -y /home/defaultuser/harbour-nautilus-*.rpm'
```

## Server

The login screen is prefilled with `http://cine.viewdns.net:4533`; any
Subsonic-compatible server URL can be entered instead.

## Permissions

`Internet` (music and cover art) and `Audio` (playback) are declared in the
sailjail sandbox. No other permissions are required.

## Licence

MIT. See `LICENSE`.

Source: <https://github.com/protongit/harbour-nautilus>
