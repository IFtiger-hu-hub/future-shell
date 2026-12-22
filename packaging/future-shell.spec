%global _disable_qml_requires 1

Name:           future-shell
Version:        %{?pkg_version}%{!?pkg_version:1.0.0}
Release:        %{?pkg_release}%{!?pkg_release:40}%{?dist}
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
Requires:       dux-qt-runtime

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
for py in shell-helper.py capture-window.py kwin-shade.py extract_seed.py stocks-cli.py notes-store.py translate-cli.py; do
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
* Tue Dec 22 2026 Future Shell Maintainers - 1.0.0-40
- Switch runtime to `dux-qt-runtime` with `//@ pragma RenderControl` enabled (`Requires: dux-qt-runtime`, desktop `Exec=/usr/bin/dux-qt-runtime`).
- Add Notes, Stocks, and Translate Dock widgets (with Primary Selection capsule) and `QuickOsdPopup`.
- Fix Wi-Fi connection against existing/KDE `agent-owned` profiles (`LC_ALL=C.UTF-8`, `psk-flags=0` update + `con up` + auto-rescan) and password input focus/IME commit.
- Phase 1-4 optimization: fix `Md3TrayMenu` submenu leak, `UnifiedLauncherPopup` binding break, `QuickOsdPopup` brightness `TypeError`, `shell-helper.py` SIGTERM/zombie/async-clipboard handling, zero-fork `org.kde.ScreenBrightness` D-Bus in `shell-helper.py`, `LiquidGooeySurface` 64px FBO bucketing, lazy `CurveRenderer` Shapes, async/cached non-mipmap icons, `Tasks.structureRevision` split, and `Dock` `dodged` binding loop fix (~717 MiB -> ~252 MiB RSS).

* Mon Dec 21 2026 Future Shell Maintainers - 1.0.0-18
- Fix first-click Dock/TrayBar disappearance flicker caused by Quickshell toggling `Qt::WindowTransparentForInput` when `DockOverlay`/`PopupOverlay` transitioned from an empty `0x0` `Region` mask to a non-empty mask (triggering a QtWayland window destroy/recreate cycle that disrupted KWin's Top-layer compositing stack) by keeping a persistent non-empty `1x1` corner mask at idle.
- Eliminate the residual Dock/Tray rim border line inside the liquid meniscus bridge root by deepening `meniscus_gooey.frag.qsb` overlap into `dBar` (`-3.25px` tonal / `-2.0px` glass), blending seamlessly into `barFillColor` (`uSocketRect.yzw`) across the bar contact seam, and switching `Glass.qml` inverted flares to open interior contours (`rimOutline`).

* Mon Dec 21 2026 Future Shell Maintainers - 1.0.0-17
- Clamp `CellSplitPopup.visualBounds` strictly outside `rimCoord` (matching `Md3CellSplitHost`) so `DockOverlay`'s input mask never overlaps the Dock bar during emerge/close and steals pointer hover (`overIcons`), drop `WlrKeyboardFocus.Exclusive` pulses on non-text popups (`group`/`folder`/`widget`/`quicksettings`/`sound`/`wifi`/etc.) so KWin doesn't strip active-window state, arm `popupSwitchHoldTimer` on pin-state transitions, and guard `onActiveWindowSwitched` / `onExternalWindowActivated` with `hasAnyActiveWindow()`.

* Mon Dec 21 2026 Future Shell Maintainers - 1.0.0-16
- Remove declarative `property bool revealed: !autoHideMode` binding in both `Dock.qml` and `TrayBar.qml` that silently overwrote `revealed = false` on the first asynchronous `autoHideMode` transition before imperative assignments detached the binding, and gate `settled` slide animations until `Config`/`ThemeState` and `kscreen-doctor` output UUID probes complete.

* Mon Dec 21 2026 Future Shell Maintainers - 1.0.0-15
- Fix first-click auto-hide bounce and cold-start focus-loss dismissal in both Dock and TrayBar by issuing a unified 75ms Exclusive keyboard-focus pulse on initial modal open, locking `revealed` during popup switch transitions, guarding dismissal while popups are animating or bars are hovered, and initializing `SystemServices._rebuildWindows()` on startup.

* Mon Dec 21 2026 Future Shell Maintainers - 1.0.0-14
- Always trigger folder stack and app group popovers on hover or click, allow hover-gliding across folders/groups even while pinned, and guard focus-loss dismissal when hovering folder/group panels.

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
