%global _disable_qml_requires 1

Name:           future-shell
Version:        %{?pkg_version}%{!?pkg_version:1.0.0}
Release:        %{?pkg_release}%{!?pkg_release:6}%{?dist}
Summary:        Unified single-process Quickshell dockbar and MD3 desktop shell for KDE Plasma Wayland
License:        MIT
URL:            https://github.com/IFtiger-hu-hub/future-shell
Source0:        %{name}-%{version}.tar.gz

BuildArch:      noarch

Provides:       future-dockbar = %{version}-%{release}
Provides:       md3-shell = %{version}-%{release}
Provides:       kde-dockbar = %{version}-%{release}
Obsoletes:      future-dockbar < 1.0.0
Obsoletes:      md3-shell < 1.0.0

Requires:       /usr/bin/bash
Requires:       /usr/bin/python3
Requires:       /usr/bin/kioclient
Requires:       /usr/bin/qdbus6
Requires:       /usr/bin/gdbus
Requires:       /usr/bin/dbus-monitor
Requires:       /usr/bin/kscreen-doctor
Requires:       /usr/bin/busctl
Requires:       (plasma6-workspace or plasma-workspace)

Recommends:     (python3-dbus-python or python3-dbus)
Recommends:     (python3-Pillow or python3-pillow)
Recommends:     wl-clipboard
Recommends:     kdialog
Recommends:     inotify-tools
Recommends:     brightnessctl
Recommends:     power-profiles-daemon
Recommends:     NetworkManager
Suggests:       quickshell

%description
Single-process Quickshell desktop suite for KDE Plasma Wayland combining a
macOS-style dockbar (dock/) and a Material Design 3 system tray, Quick Settings,
Virtual Desktop switcher, Notification Center, and Win+V Clipboard (tray/),
backed by a shared core layer (shared/) and a single resident Python helper.

%prep
%setup -q -n %{name}-%{version}

%build
# Pure QML, Python, and Bash; nothing to compile.

%install
install -d -m 0755 %{buildroot}%{_datadir}/future-shell
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/shared
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/shared/shaders
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/shared/helper
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/dock
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/dock/widgets
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/tray
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/tray/theme
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/tray/services
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/tray/components
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/tray/modules
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/tray/assets/fonts
install -d -m 0755 %{buildroot}%{_bindir}
install -d -m 0755 %{buildroot}%{_userunitdir}
install -d -m 0755 %{buildroot}%{_datadir}/applications
install -d -m 0755 %{buildroot}%{_datadir}/icons/hicolor/scalable/apps

install -m 0644 shell.qml %{buildroot}%{_datadir}/future-shell/shell.qml
install -m 0644 shared/qmldir shared/*.qml %{buildroot}%{_datadir}/future-shell/shared/
if compgen -G "shared/*.js" >/dev/null; then
    install -m 0644 shared/*.js %{buildroot}%{_datadir}/future-shell/shared/
fi
if compgen -G "shared/shaders/*.qsb" >/dev/null; then
    install -m 0644 shared/shaders/*.qsb %{buildroot}%{_datadir}/future-shell/shared/shaders/
fi
for py in shell-helper.py capture-window.py kwin-shade.py extract_seed.py; do
    install -m 0755 "shared/helper/${py}" "%{buildroot}%{_datadir}/future-shell/shared/helper/${py}"
    sed -i '1s|^#!/usr/bin/env python3$|#!/usr/bin/python3|' "%{buildroot}%{_datadir}/future-shell/shared/helper/${py}"
done

install -m 0644 dock/qmldir dock/*.qml %{buildroot}%{_datadir}/future-shell/dock/
if compgen -G "dock/widgets/*.qml" >/dev/null; then
    install -m 0644 dock/widgets/*.qml %{buildroot}%{_datadir}/future-shell/dock/widgets/
fi

install -m 0644 tray/theme/qmldir tray/theme/*.qml %{buildroot}%{_datadir}/future-shell/tray/theme/
install -m 0644 tray/services/qmldir tray/services/*.qml %{buildroot}%{_datadir}/future-shell/tray/services/
install -m 0644 tray/components/*.qml %{buildroot}%{_datadir}/future-shell/tray/components/
install -m 0644 tray/modules/*.qml %{buildroot}%{_datadir}/future-shell/tray/modules/
if compgen -G "tray/assets/fonts/*.ttf" >/dev/null; then
    install -m 0644 tray/assets/fonts/*.ttf %{buildroot}%{_datadir}/future-shell/tray/assets/fonts/
fi

install -m 0755 packaging/future-shell %{buildroot}%{_bindir}/future-shell
install -m 0644 packaging/future-shell.service %{buildroot}%{_userunitdir}/future-shell.service
install -m 0644 packaging/future-shell.desktop %{buildroot}%{_datadir}/applications/future-shell.desktop
install -m 0644 packaging/org.quickshell.future-shell.desktop %{buildroot}%{_datadir}/applications/org.quickshell.future-shell.desktop
install -m 0644 packaging/future-shell.svg %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/future-shell.svg

%post
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database %{_datadir}/applications >/dev/null 2>&1 || :
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t %{_datadir}/icons/hicolor >/dev/null 2>&1 || :
fi
if command -v systemctl >/dev/null 2>&1; then
    systemctl --global disable future-dockbar.service md3-shell.service >/dev/null 2>&1 || :
    systemctl --global enable future-shell.service >/dev/null 2>&1 || :
    for uid_dir in /run/user/[0-9]*; do
        [ -S "${uid_dir}/bus" ] || continue
        uid="${uid_dir##*/}"
        user="$(id -nu "$uid" 2>/dev/null || :)"
        [ -n "$user" ] || continue
        systemctl --user -M "${user}@" stop future-dockbar.service md3-shell.service >/dev/null 2>&1 || :
        systemctl --user -M "${user}@" disable future-dockbar.service md3-shell.service >/dev/null 2>&1 || :
        systemctl --user -M "${user}@" daemon-reload >/dev/null 2>&1 || :
        systemctl --user -M "${user}@" enable future-shell.service >/dev/null 2>&1 || :
        if [ "$1" -eq 1 ]; then
            systemctl --user -M "${user}@" restart future-shell.service >/dev/null 2>&1 || :
        elif [ "$1" -gt 1 ]; then
            systemctl --user -M "${user}@" restart future-shell.service >/dev/null 2>&1 || :
        fi
    done
fi

%preun
if [ "$1" -eq 0 ] && command -v systemctl >/dev/null 2>&1; then
    for uid_dir in /run/user/[0-9]*; do
        [ -S "${uid_dir}/bus" ] || continue
        uid="${uid_dir##*/}"
        user="$(id -nu "$uid" 2>/dev/null || :)"
        [ -n "$user" ] || continue
        systemctl --user -M "${user}@" stop future-shell.service >/dev/null 2>&1 || :
    done
    systemctl --global disable future-shell.service >/dev/null 2>&1 || :
fi

%postun
if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database %{_datadir}/applications >/dev/null 2>&1 || :
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
    gtk-update-icon-cache -f -t %{_datadir}/icons/hicolor >/dev/null 2>&1 || :
fi
if command -v systemctl >/dev/null 2>&1; then
    for uid_dir in /run/user/[0-9]*; do
        [ -S "${uid_dir}/bus" ] || continue
        uid="${uid_dir##*/}"
        user="$(id -nu "$uid" 2>/dev/null || :)"
        [ -n "$user" ] || continue
        systemctl --user -M "${user}@" daemon-reload >/dev/null 2>&1 || :
    done
fi

%files
%doc README.md
%{_bindir}/future-shell
%{_datadir}/future-shell/
%{_userunitdir}/future-shell.service
%{_datadir}/applications/future-shell.desktop
%{_datadir}/applications/org.quickshell.future-shell.desktop
%{_datadir}/icons/hicolor/scalable/apps/future-shell.svg

%changelog
* Sat Dec 19 2026 Future Shell Maintainers - 1.0.0-6
- Add modular Dockbar Widgets system (`WidgetService.qml`, `WidgetHost.qml`, `Widgets.qml`) with three default `2x1` (`2 * iconSize + 1 * iconSpacing`, auto-transposed to `1x2` on vertical Docks, extensible `1x1` / `2x1` / `3x1`) cards and C2 liquid meniscus detail popups: `时间` (`Clock.qml` + `ClockPopup.qml` world clocks/timer/stopwatch), `天气` (`Weather.qml` + `WeatherPopup.qml` zero-key Open-Meteo + IP auto-location + city search + disk cache), and `日历` (`Calendar.qml` + `CalendarPopup.qml` interactive month calendar with offline 1900-2100 Chinese lunar & 24 solar terms).

* Fri Dec 18 2026 Future Shell Maintainers - 1.0.0-5
- Fix QML binding loops on `bulgeOut` and `targetAcross` in `CellSplitPopup.qml` and `Md3CellSplitHost.qml` that broke `targetAcross` evaluation and squashed Dock group/folder popups vertically, and ensure `Dock.qml` updates popup anchors before `splitKey`.

* Fri Dec 18 2026 Future Shell Maintainers - 1.0.0-4
- Permanently-bridged soothing viscous fluid meniscus engine (`FluidPhysics.js`, `meniscus_gooey.frag.qsb` v4): bridge waist & C2 U-cove fillets scale proportionally with the source icon's own width (`iconSpan`), full tangential end-cap meniscus wrap on top/bottom/end icons (e.g. top-right 9-dot Launcher), and synced A/B/C fluid presets (`舒缓Q弹` / `慢流凝脂` / `灵动果冻`) selectable in both Dock Settings and Tray Settings.

* Fri Dec 18 2026 Future Shell Maintainers - 1.0.0-3
- Refactor fluid split & merge animation (`FluidPhysics.js`, `LiquidGooeySurface.qml`, `meniscus_gooey.frag.qsb` v3, `CellSplitPopup.qml`, `Md3CellSplitHost.qml`): gap-driven Rayleigh-Plateau neck thinning & midpoint pinch-off, bipolar Ricker/teardrop surface-tension recoil, volume-preserving Q-jelly bounce, pre-contact kiss coalescence, zero Wayland unmap frame-swallowing, zero FBO settle pop, unified MD3 surface tokens, and cross-bar popup coordination.
- Fix legacy `dock.json` auto-migration selector to prefer populated `future-dockbar` configs over empty default files.

* Fri Dec 18 2026 Future Shell Maintainers - 1.0.0-2
- Add missing `import Quickshell.Io` in `shell.qml` (fixes `IpcHandler is not a type` startup failure), remove stale `syncTrayHoldFile()` call in `dock/Dock.qml`, and use `restart` instead of `try-restart` in `%post` so upgrades from `0.2.0-x` start `future-shell.service`.

* Fri Dec 18 2026 Future Shell Maintainers - 1.0.0-1
- Initial unified single-process `future-shell` release merging `future-dockbar` and `md3-shell` into one `ShellRoot`, one `shared/` layer, and one resident Python helper (`shell-helper.py`), with P1 idle-hide `DockOverlay`, native gradient `Wallpaper`, and settled-direct `LiquidGooeySurface` rendering.
