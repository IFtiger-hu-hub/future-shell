# Future Shell

Unified single-process Quickshell desktop suite for KDE Plasma Wayland, fusing the macOS-style dockbar (`dock/`) and the Material Design 3 system tray & quick settings shell (`tray/`) under one `ShellRoot`, one shared component/service layer (`shared/`), and one resident Python helper (`shared/helper/shell-helper.py`).

## Screenshots

![Future Shell Desktop Overview](docs/screenshots/desktop-overview.png)

![Future Shell Material Design 3 Quick Settings](docs/screenshots/quick-settings.png)

## Architecture

```text
future-shell/
├── shell.qml                 # Single ShellRoot (Wallpaper + Dock + TrayBar + PopupOverlay + Toasts)
├── shared/                   # Deduplicated shared layer
│   ├── LiquidGooeySurface.qml# Settled-direct GPU SDF meniscus surface
│   ├── Pinyin.qml            # Shared pinyin search initials
│   ├── ShellBridge.qml       # Acyclic in-process signal bus (tray <-> dock)
│   ├── shaders/              # Compiled QSB shader & source
│   └── helper/               # shell-helper.py (clipboard, KGlobalAccel, D-Bus launcher, KWin shade), capture-window.py, extract_seed.py, kwin-shade.py
├── dock/                     # Dock, WindowPreview (with KWin shade & active sync), FolderStack, GroupStack, AppLauncher, SettingsPanel
├── tray/                     # TrayBar, QuickSettings, VirtualDesktops, Notifications, Clipboard, Wallpaper
├── packaging/                # Unified RPM spec, launcher wrapper, systemd user unit
└── scripts/                  # build-rpm.sh, run-dev.sh, restore-plasma.sh
```

## Build RPM

```bash
bash scripts/build-rpm.sh
```

## Install / Upgrade (openSUSE)

```bash
sudo rpm -Uvh /home/hu-hub/Github/future-shell/dist/future-shell-1.0.0-1.noarch.rpm
systemctl --user restart future-shell.service
```

Or with `zypper`:

```bash
sudo zypper --no-gpg-checks install -y /home/hu-hub/Github/future-shell/dist/future-shell-1.0.0-1.noarch.rpm
systemctl --user restart future-shell.service
```

## Local Development

```bash
bash scripts/run-dev.sh
```

To restore native KDE Plasma shell:

```bash
bash scripts/restore-plasma.sh
```
