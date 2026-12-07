Name:       harbour-nautilus
Summary:    Navidrome music streaming client
Version:    0.1.3
Release:    1
License:    MIT
URL:        https://github.com/protongit/harbour-nautilus
Source0:    %{name}-%{version}.tar.bz2
Requires:   sailfishsilica-qt5 >= 0.10.9
Requires:   qt5-qtmultimedia
Requires:   qml(Amber.Mpris)
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(Qt5Multimedia)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  desktop-file-utils

%description
Native Sailfish OS client for Navidrome and other Subsonic-compatible
music servers. Sign in, browse artists, albums, playlists and favourites,
search the library and stream music with a Silica player and cover controls.
%if 0%{?_chum}
Title: Nautilus
Type: desktop-application
DeveloperName: hensip
Categories:
 - AudioVideo
 - Player
Custom:
 Repo: https://github.com/protongit/harbour-nautilus
PackageIcon: https://raw.githubusercontent.com/protongit/harbour-nautilus/main/icons/256x256/harbour-nautilus.png
Links:
 Homepage: https://github.com/protongit/harbour-nautilus
 Bugtracker: https://github.com/protongit/harbour-nautilus/issues
%endif

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5
%make_build

%install
%qmake5_install

desktop-file-install --delete-original       \
  --dir %{buildroot}%{_datadir}/applications             \
   %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/86x86/apps/%{name}.png
%{_datadir}/icons/hicolor/108x108/apps/%{name}.png
%{_datadir}/icons/hicolor/128x128/apps/%{name}.png
%{_datadir}/icons/hicolor/172x172/apps/%{name}.png
%{_datadir}/icons/hicolor/256x256/apps/%{name}.png
