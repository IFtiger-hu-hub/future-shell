#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

systemctl --user stop future-shell.service future-dockbar.service md3-shell.service plasma-plasmashell.service 2>/dev/null || true
systemctl --user mask plasma-plasmashell.service >/dev/null 2>&1 || true
pkill -f "[q]uickshell -n -p /usr/share/future-dockbar" 2>/dev/null || true
pkill -f "[q]uickshell -n -p /usr/share/md3-shell" 2>/dev/null || true
pkill -f "[q]uickshell -n -p /usr/share/future-shell" 2>/dev/null || true
pkill -f "[q]uickshell -n -p $ROOT_DIR" 2>/dev/null || true
sleep 0.25

qdbus6 org.kde.kded6 /kded org.kde.kded6.loadModule statusnotifierwatcher >/dev/null 2>&1 || true
setsid -f quickshell -n -p "$ROOT_DIR" </dev/null >/tmp/future-shell-dev.log 2>&1

sleep 1.2
pgrep -af "[q]uickshell" || true
echo "Logs: /tmp/future-shell-dev.log"
