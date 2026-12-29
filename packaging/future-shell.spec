%global _disable_qml_requires 1

Name:           future-shell
Version:        %{?pkg_version}%{!?pkg_version:1.0.0}
Release:        %{?pkg_release}%{!?pkg_release:56}%{?dist}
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
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/widgets
install -d -m 0755 %{buildroot}%{_datadir}/future-shell/widgets/items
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
if [ -f "scripts/subset-icon-font.py" ] && [ -f "tray/assets/fonts/MaterialSymbolsRounded.ttf" ]; then
    /usr/bin/python3 scripts/subset-icon-font.py . \
        "tray/assets/fonts/MaterialSymbolsRounded.ttf" \
        "%{buildroot}%{_datadir}/future-shell/tray/assets/fonts/MaterialSymbolsRounded.ttf" \
        || install -m 0644 tray/assets/fonts/MaterialSymbolsRounded.ttf "%{buildroot}%{_datadir}/future-shell/tray/assets/fonts/MaterialSymbolsRounded.ttf"
fi

install -m 0644 widgets/qmldir widgets/*.qml %{buildroot}%{_datadir}/future-shell/widgets/
if compgen -G "widgets/items/*.qml" >/dev/null; then
    install -m 0644 widgets/items/*.qml %{buildroot}%{_datadir}/future-shell/widgets/items/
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
* Mon Dec 28 2026 Future Shell Maintainers - 1.0.0-56
- Allow screen brightness to be adjusted down to 0% (removing the hardcoded 5% minimum floor across `SystemServices`, `shell-helper.py`, `TrayBar` wheel OSD, `BrightnessPopup` / `QuickSettingsPopup`, and `ControlSlidersWidget`).

* Mon Dec 28 2026 Future Shell Maintainers - 1.0.0-55
- Fix TrayBar (and Dockbar on runtime resize/edge switch) floating ~14px away from the right/bottom screen bezel under `//@ pragma RenderControl` (`dux-qt-runtime`):
  * Under `RenderControl`, mutating `implicitWidth`/`implicitHeight` on an already-mapped `PanelWindow` (e.g. `barStripSpan` growing `112 -> 126` when `tray.json` loads `uiScale: 1.2`) resized the KWin Wayland surface without updating `QQuickWindow.width` / `contentItem.width`, shifting `plate` and the hidden `hotEdge` mask inward by 14px.
  * Stabilize `TrayBar.barStripSpan` to a constant `>= 144` covering all `uiScale` values, delay initial map until `configReady && displayProbeReady`, and add a single-frame `_remapping` geometry resync guard to both `TrayBar.qml` and `Dock.qml` whenever `|width - implicitWidth| > 1` or `|height - implicitHeight| > 1`.

* Mon Dec 28 2026 Future Shell Maintainers - 1.0.0-54
- Fix floating "翻译选区" (`TranslateCursorPill`) appearing on startup/upgrade and vanishing on mouse hover:
  * Skip the initial `wl-paste --primary --watch` startup buffer replay (`_seeded` guard in `TranslateService`) so pre-existing primary selection text no longer pops the capsule on service restart.
  * Pause `TranslateCursorPill` `autoHideTimer` while hovered (`HoverHandler`) with a 2.4s post-leave delay and bind a tight `mask: Region` around the pill.
- Fix occasional failure of TrayBar, Dockbar, and hover popovers (App Groups, Folders, Window Previews, Quick OSD) to auto-retract:
  * Track immutable KWin Wayland `WinIdList` of the last active window in `SystemServices.shouldDodge` and `Tasks.shouldDodge` so `dodge-active` still auto-retracts both bars after `PopupOverlay` / `DockOverlay` releases `WlrKeyboardFocus`.
  * Reschedule `Dock.hoverCloseTimer` instead of dropping close events inside the 420ms open-grace window, bind `dock.overIcons` declaratively to `clusterHover.hovered`, clear stale `hoverCandidate` references, make `TrayBar.trayScreenRect` purely static, and reset warm-cached `QuickOsdPopup` hover state on close.

* Mon Dec 28 2026 Future Shell Maintainers - 1.0.0-53
- Fix desktop widgets overflowing off-screen or slipping under always-visible TrayBar/Dockbar when output fractional scale, screen resolution, `globalScale`, or per-widget `scale` changes:
  * Persist reference viewport dimensions (`refW`, `refH`) per desktop widget instance in `DesktopWidgetManager` and proportionally remap coordinates across output scale/geometry changes.
  * Enforce unified safe-bounds clamping (accounting for always-visible TrayBar & Dockbar edge clearances and maximum per-screen effective scale) across `DesktopWidgetCard` rendering, drag/resize handlers (auto-shifting left/up when enlarging near right/bottom edges), and `DesktopWidgetsLayer` input hit `Region`s.

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-52
- Post-warmup memory & zero-warning cleanup:
  * Remove split `font.hintingPreference: Font.PreferNoHinting` overrides across `dock/` so `dock/`, `tray/`, and `widgets/` share identical `QFontEngineFT` (`FT_Face`) mappings and `QSGDistanceFieldGlyphCache` CJK glyph atlases instead of duplicating `msyh.ttf` mmaps.
  * Fix `SettingsPanel.qml` `RowBase` `rbSlot` `height` binding loop on the Widgets page (`childrenRect.height` vs child `verticalCenter`).
  * Normalize bare non-path `file:<iconName>` URLs (e.g. `file:wemeetapp` from TaskManager decoration roles) in `dock/Icons.qml` through `Quickshell.iconPath()` and bound `WindowPreview` icon `sourceSize`, eliminating `Cannot open: file:wemeetapp` warnings and restoring missing window preview icons.
  * Shorten Dock non-menu popup idle unload delay (`8s -> 2.5s`) with post-unload GC and drop unused `jemalloc` `MALLOC_CONF` env var under glibc.

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-51
- Phase 2 arena & popup memory reclamation optimization:
  * Virtualize `WidgetStorePopup` desktop catalog (`Flickable + Grid + Repeater` -> `GridView` with `cacheBuffer: 0` and asynchronous preview `Loader`), instantiating only the 4-6 visible viewport cards instead of all 29 widget trees & `Canvas` backing buffers simultaneously, plus responsive 2+/3+ column reflow on wide popup resize.
  * Disable persistent `QQuickPixmapStore` retention (`cache: false`) on transient popup/streaming images (`AppLauncher` icons, `ClipboardPopup` & `ClipboardQuickWidget` screenshots, `QuickSettingsPopup` & `MediaVinylWidget` album art) so decoded `QImage` / texture memory is released as soon as popups unload or tracks change.
  * Pin `MALLOC_MMAP_THRESHOLD_=65536` and `MALLOC_TRIM_THRESHOLD_=65536` (and sync `QSG_TRANSIENT_IMAGES=1`) in `future-shell` and `future-shell.service` to disable glibc dynamic mmap-threshold inflation and return temporary >=64 KiB `Canvas` / `QImage` / staging buffers directly to the Linux kernel via `munmap()`.

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-50
- Deep memory, power & process optimization suite (zero feature loss):
  * Consolidate child processes (6 -> 3): merge Unity LauncherEntry D-Bus badge watcher, 3s `/proc` hardware telemetry (`SystemMonitorPoller`), and threaded stock quote fetcher (`StocksFetcher`) into resident `shell-helper.py` (-1,440 python3 forks/hr), drop production `inotifywait` on read-only `/usr/share`, and halve per-selection `wl-paste` spawns.
  * Lazy-load `Pillow` + fast-path PNG header parser + `-O` bytecode mode in `shell-helper.py`.
  * Add Beijing-time market-hours-aware stock polling (15s open / 10m closed) and `dodge-active` off-screen animation/telemetry gating for `SystemMonitor`, `Media`, and `Focus` Dock widgets.
  * Enable `QSG_TRANSIENT_IMAGES=1`, drop duplicate `Wallpaper` CPU `QImage` cache & 1.25x oversampling, unmap idle empty-screen `DesktopWidgetsLayer`, immediately unload + GC heavy `SettingsPanel`/`AppLauncher`/`WidgetStore` trees after close, and auto-subset `MaterialSymbolsRounded.ttf` via `libharfbuzz-subset` at build time (15 MB -> ~238 KiB, 204 self-verified icons).

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-49
- Add interactive edge & 4-corner drag-to-resize (`shared/PopupResizeOverlay.qml`) across Dock popups (`ClockPopup`, `WeatherPopup`, `CalendarPopup`, `StocksPopup`, `NotesPopup`, `TranslatePopup`, `SettingsPanel`, `AppLauncher`) and Tray popups (`Md3CellSplitHost` / `PopupOverlay`), with 1:1 zero-lag fluid meniscus tracking, responsive internal scaling/reflow, live `W × H` badge, double-click border reset, and per-popup persistence in `dock.json` & `tray.json`.

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-48
- Fix Dock `Translate` widget rendering a sharp unrounded rectangle on primary text selection (QtQuick `clip: true` clips only to axis-aligned bounds, not `tileCard.radius`) by driving `hasCustomBg` + `customBgColor` directly on `WidgetHost`'s rounded `tileCard` with zero FBO mask overhead.

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-47
- Add 9 Sapientaste-inspired Tactile Bento desktop widgets (`BentoWaterWidget`, `BentoFlipCalendarWidget`, `BentoBudgetReceiptWidget`, `BentoStickyNoteWidget`, `BentoHabitMatrixWidget`, `BentoRestockWidget`, `BentoRainForecastWidget`, `BentoWifiQrWidget`, `BentoTimelineWidget`) under the new `微拟物 Bento` category in `WidgetStorePopup` (29 desktop widgets total) while preserving all existing M3 Expressive widgets, backed by `BentoCard`, `BentoPillButton`, bit-exact zero-fork ISO QR encoder `shared/QrMatrix.js`, Open-Meteo hourly precipitation enrichment, and one-click Bento board showcase placement.

* Fri Dec 25 2026 Future Shell Maintainers - 1.0.0-46
- Upgrade clipboard system (`shell-helper.py`, `ClipboardPopup.qml`, `ClipboardQuickWidget.qml`) with automatic categorization (All / Pinned / Text / Link / Image / Code & Color), live search box, color swatch preview, one-click URL open, pin/favorite protection against clear, and `PR_SET_PDEATHSIG` cleanup to prevent orphan `wl-paste` processes.
- Deepen desktop widget interactivity: direct keyboard todo creation & filtering (`TodoNotesWidget` + on-demand `WlrKeyboardFocus`), month navigation & lunar/holiday date inspection (`CalendarMonthWidget`), 3-tab daily/hourly/metrics switcher (`WeatherCardWidget`), MPRIS seekable wavy progress + wheel volume + multi-player switching (`MediaVinylWidget` / `MediaWaveWidget`), ±5m focus timer controls, power-profile cycling, dual-page CPU/storage monitor, and new `ControlSlidersWidget` (20 desktop widgets total).

* Thu Dec 24 2026 Future Shell Maintainers - 1.0.0-45
- Add per-widget drag-to-resize handle on `DesktopWidgetCard` (bottom-right handle, 75%~220% smooth vector scaling, live percentage badge, double-click reset to 100%) and global size presets (`标准` / `大` / `超大`) in `WidgetStorePopup` & `DesktopWidgetManager`.
- Fix blank clipboard row fallback in `ClipboardQuickWidget`.

* Thu Dec 24 2026 Future Shell Maintainers - 1.0.0-44
- Add multi-monitor target screen selector (`投放屏幕`) in `WidgetStorePopup` with per-screen widget counts, per-screen add/remove, and non-destructive per-screen default layout reset in `DesktopWidgetManager`.

* Thu Dec 24 2026 Future Shell Maintainers - 1.0.0-43
- Fix distorted long-neck cell-split animation when opening Tray popups (`widgetstore`) from external callers (desktop widgets / settings / tray menu) by routing through `ThemeState.openBarPopup()` so `TrayBar` resolves the exact button anchor before opening.
- Add 6 new Material 3 Expressive inline Dockbar widgets (`Media`, `Battery`, `SystemMonitor`, `QuickToggles`, `Water`, `Focus`, bringing Dock widgets to 12 total) with direct click interaction in `WidgetHost` and one-click management inside `WidgetStorePopup`.

* Thu Dec 24 2026 Future Shell Maintainers - 1.0.0-42
- Fix `DesktopWidgetsLayer` disappearing on KWin Wayland due to initial `0x0` empty `mask: Region` triggering `Qt::WindowTransparentForInput` window recreate by keeping a persistent `1x1` corner region.
- Add "看桌面" quick button, auto showDesktop on "拖动布局", target-screen indicator, toast feedback in `WidgetStorePopup`, and subtle elevation shadow on `DesktopWidgetCard`.

* Thu Dec 24 2026 Future Shell Maintainers - 1.0.0-41
- Unify Dockbar, TrayBar, and inline Dock widgets to Material 3 Expressive Tonal design system with 7 preset seeds and shared organic shape/wave/segmented/ring primitives.
- Add Material 3 Expressive Desktop Widgets canvas (`WlrLayer.Bottom`, multi-region hit mask), 19 desktop widgets across 6 categories, on-demand `SystemMonitorService`, and visual `WidgetStorePopup`.
- Fix `NotificationToast` multi-toast clipping on Wayland by anchoring full screen height with tight per-card `Region` masks.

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
