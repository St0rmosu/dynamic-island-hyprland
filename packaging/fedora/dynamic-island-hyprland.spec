Name:           dynamic-island-hyprland
Version:        1.0.0
Release:        1%{?dist}
Summary:        Fluid iOS/macOS-style Dynamic Island, Control Center & Theme Switcher for Hyprland

License:        MIT
URL:            https://github.com/St0rmosu/dynamic-island-hyprland
Source0:        %{url}/archive/refs/heads/main.tar.gz

BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  ninja-build
BuildRequires:  qt6-qtbase-devel
BuildRequires:  qt6-qtdeclarative-devel
BuildRequires:  systemd-devel

Requires:       quickshell
Requires:       qt6-qtbase
Requires:       qt6-qtdeclarative
Requires:       qt6-qt5compat
Requires:       python3
Requires:       jq
Requires:       wireplumber

Recommends:     hyprland
Recommends:     grim
Recommends:     slurp
Recommends:     wl-clipboard
Recommends:     playerctl
Recommends:     brightnessctl

%description
A fluid, OLED-styled Dynamic Island for Hyprland built with Quickshell and Qt6,
featuring a MacBook Pro-inspired segmented OSD, compact Search Pill app launcher,
theme-scoped wallpaper gallery, control center, and lockscreen.

%prep
%autosetup -n %{name}-main

%build
%cmake -GNinja -DCMAKE_BUILD_TYPE=Release
%cmake_build

%install
%cmake_install

install -dm755 %{buildroot}%{_datadir}/quickshell/dynamic-island
install -Dm644 shell.qml %{buildroot}%{_datadir}/quickshell/dynamic-island/shell.qml
install -Dm644 DynamicIslandWindow.qml %{buildroot}%{_datadir}/quickshell/dynamic-island/DynamicIslandWindow.qml
cp -a qml %{buildroot}%{_datadir}/quickshell/dynamic-island/
cp -a scripts %{buildroot}%{_datadir}/quickshell/dynamic-island/
if [ -d assets ]; then cp -a assets %{buildroot}%{_datadir}/quickshell/dynamic-island/; fi
if [ -d lock ]; then cp -a lock %{buildroot}%{_datadir}/quickshell/dynamic-island/; fi

install -Dm755 scripts/dynamic-island %{buildroot}%{_bindir}/dynamic-island

%files
%license LICENSE
%doc README.md
%{_bindir}/dynamic-island
%{_bindir}/lyricsmpris
%{_libdir}/libIslandBackend.so*
%{_libdir}/qt6/qml/IslandBackend/
%{_datadir}/quickshell/dynamic-island/

%changelog
* Thu Dec 17 2026 St0rmosu <rccialrnzo605@gmail.com> - 1.0.0-1
- Initial Fedora COPR package release
