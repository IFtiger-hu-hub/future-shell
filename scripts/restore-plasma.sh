#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

systemctl --user disable --now future-shell.service future-dockbar.service md3-shell.service 2>/dev/null || true
pkill -f "[q]uickshell -n -p $ROOT_DIR" 2>/dev/null || true
pkill -f "[q]uickshell -n -p /usr/share/future-shell" 2>/dev/null || true
pkill -f "[q]uickshell -n -p /usr/share/future-dockbar" 2>/dev/null || true
pkill -f "[q]uickshell -n -p /usr/share/md3-shell" 2>/dev/null || true
pkill -f "shell-helper.py" 2>/dev/null || true
pkill -f "dbus-bridge.py" 2>/dev/null || true
sleep 0.3

if command -v kwriteconfig6 >/dev/null 2>&1; then
  kwriteconfig6 --file kwinrc --group ModifierOnlyShortcuts --key Meta --delete || true
  qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
fi

python3 -c '
import dbus
try:
    bus = dbus.SessionBus()
    kga = dbus.Interface(bus.get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
    kga.unregister("md3-shell", "toggle-clipboard")
    kga.unregister("md3-shell", "toggle-launcher")
    kga.setForeignShortcut(
        ["plasmashell", "show-on-mouse-pos", "plasmashell", ""],
        dbus.Array([dbus.Int32(268435542)], signature="i"),
    )
    kga.setForeignShortcut(
        ["plasmashell", "activate application launcher", "plasmashell", ""],
        dbus.Array([dbus.Int32(150994992), dbus.Int32(16777250)], signature="i"),
    )
except Exception:
    pass
' 2>/dev/null || true

systemctl --user unmask plasma-plasmashell.service 2>/dev/null || true
systemctl --user daemon-reload
qdbus6 org.kde.kded6 /kded org.kde.kded6.loadModule statusnotifierwatcher >/dev/null 2>&1 || true
systemctl --user start plasma-plasmashell.service

echo "已恢复 KDE Plasma 原生桌面外壳与原生 Win 键启动器。"
