#!/usr/bin/env python3
"""Unified resident helper for future-shell.

Combines:
- Event-driven Wayland clipboard history (`wl-paste --watch`, text + images).
- KGlobalAccel global shortcut registration (`Meta+V` clipboard, lone `Meta` launcher).
- `org.quickshell.FutureDock` D-Bus service (`/Launcher`) for KWin ModifierOnlyShortcuts.
- Zero-spawn KWin window shade/unshade (`shade-window` command via KWin Scripting D-Bus).
- Zero-spawn KWin VirtualDesktop & KGlobalAccel shortcut dispatch.
"""
import hashlib
import io
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse
from typing import Any, Dict, List, Optional

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib
from PIL import Image

MAX_ITEMS = 40
MAX_IMAGE_BYTES = 35 * 1024 * 1024
META_ONLY_KEY = 16777250       # Qt.Key_Meta
META_MOD_META_KEY = 285212706  # Qt.MetaModifier | Qt.Key_Meta
META_V_KEY = 268435542         # Qt.MetaModifier | Qt.Key_V

DOCK_BUS_NAME = "org.quickshell.FutureDock"
DOCK_OBJ_PATH = "/Launcher"
DOCK_IFACE_NAME = "org.quickshell.FutureDock"

STATE_HOME = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
LEGACY_PERSIST_DIR = os.path.join(STATE_HOME, "md3-shell")
PERSIST_DIR = os.path.join(STATE_HOME, "future-shell")
JSON_PATH = os.path.join(PERSIST_DIR, "clipboard.json")
IMG_DIR = os.path.join(PERSIST_DIR, "clipboard_images")

IMAGE_MIMES = (
    "image/png",
    "image/webp",
    "image/jpeg",
    "image/gif",
    "image/bmp",
    "image/tiff",
)
IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"}
VALID_SHADE_ACTIONS = ("shade", "unshade", "unshade-only", "toggle")


def emit(payload: Dict[str, Any]) -> None:
    try:
        sys.stdout.write(json.dumps(payload, ensure_ascii=False) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        os._exit(0)


def _migrate_legacy_clipboard() -> None:
    if os.path.exists(JSON_PATH):
        return
    legacy_json = os.path.join(LEGACY_PERSIST_DIR, "clipboard.json")
    if not os.path.isfile(legacy_json):
        return
    os.makedirs(IMG_DIR, exist_ok=True)
    legacy_img_dir = os.path.join(LEGACY_PERSIST_DIR, "clipboard_images")
    try:
        with open(legacy_json, "r", encoding="utf-8") as f:
            raw = json.load(f)
        if not isinstance(raw, list):
            return
        migrated: List[Any] = []
        for entry in raw:
            if isinstance(entry, dict) and entry.get("kind") == "image":
                old_path = str(entry.get("path") or "")
                if old_path and os.path.isfile(old_path):
                    new_path = os.path.join(IMG_DIR, os.path.basename(old_path))
                    if not os.path.exists(new_path):
                        shutil.copy2(old_path, new_path)
                    entry = dict(entry)
                    entry["path"] = new_path
                elif old_path.startswith(legacy_img_dir):
                    continue
            migrated.append(entry)
        tmp = JSON_PATH + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            json.dump(migrated, f, ensure_ascii=False)
        os.replace(tmp, JSON_PATH)
    except Exception:
        pass


class ClipboardManager:
    def __init__(self, bus: dbus.Bus) -> None:
        self.bus = bus
        self.items: List[Dict[str, Any]] = []
        self.last_id: str = ""
        self._suppress_until: float = 0.0
        self._copy_procs: List[subprocess.Popen] = []
        self._fetch_lock = threading.Lock()
        self._fetching: bool = False
        self._fetch_pending: bool = False
        _migrate_legacy_clipboard()
        os.makedirs(IMG_DIR, exist_ok=True)
        self._load()

    def _load(self) -> None:
        loaded: List[Dict[str, Any]] = []
        if os.path.exists(JSON_PATH):
            try:
                with open(JSON_PATH, "r", encoding="utf-8") as f:
                    raw = json.load(f)
                if isinstance(raw, list):
                    now_ms = int(time.time() * 1000)
                    for idx, entry in enumerate(raw):
                        if isinstance(entry, str):
                            txt = entry
                            if not txt.strip():
                                continue
                            digest = hashlib.sha256(txt.encode("utf-8")).hexdigest()[:16]
                            loaded.append({
                                "kind": "text",
                                "id": f"txt_{digest}",
                                "text": txt,
                                "ts": now_ms - idx,
                            })
                        elif isinstance(entry, dict):
                            kind = entry.get("kind")
                            if kind == "image":
                                path = str(entry.get("path") or "")
                                if path and os.path.isfile(path):
                                    loaded.append(entry)
                            elif kind == "text":
                                txt = str(entry.get("text") or "")
                                if txt.strip():
                                    loaded.append(entry)
            except Exception:
                loaded = []
        self.items = loaded[:MAX_ITEMS]
        if self.items:
            self.last_id = str(self.items[0].get("id") or "")
        self._gc_images()
        self._save()

    def _gc_images(self) -> None:
        keep = {
            os.path.abspath(str(it.get("path")))
            for it in self.items
            if it.get("kind") == "image" and it.get("path")
        }
        try:
            for name in os.listdir(IMG_DIR):
                full = os.path.abspath(os.path.join(IMG_DIR, name))
                if full not in keep and os.path.isfile(full):
                    try:
                        os.remove(full)
                    except OSError:
                        pass
        except OSError:
            pass

    def _save(self) -> None:
        os.makedirs(PERSIST_DIR, exist_ok=True)
        tmp = JSON_PATH + ".tmp"
        try:
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(self.items[:MAX_ITEMS], f, ensure_ascii=False)
            os.replace(tmp, JSON_PATH)
        except OSError:
            pass

    def sync_out(self) -> None:
        emit({"event": "sync", "items": self.items})

    def _prepend_item(self, item: Dict[str, Any]) -> None:
        item_id = str(item["id"])
        self.last_id = item_id
        filtered = [it for it in self.items if it.get("id") != item_id]
        self.items = ([item] + filtered)[:MAX_ITEMS]
        self._gc_images()
        self._save()
        self.sync_out()

    def _reap_copy_procs(self) -> None:
        alive: List[subprocess.Popen] = []
        for proc in self._copy_procs:
            if proc.poll() is None:
                alive.append(proc)
        self._copy_procs = alive

    def _prepare_image_item(self, raw: bytes, hint_mime: str = "image/png", label: str = "") -> Optional[Dict[str, Any]]:
        if not raw or len(raw) > MAX_IMAGE_BYTES:
            return None
        try:
            im = Image.open(io.BytesIO(raw))
            im.load()
            w, h = im.size
        except Exception:
            return None
        if w <= 0 or h <= 0:
            return None

        if hint_mime in ("image/jpeg", "image/webp", "image/png"):
            ext = ".jpg" if hint_mime == "image/jpeg" else (".webp" if hint_mime == "image/webp" else ".png")
            out_bytes = raw
            out_mime = hint_mime
        else:
            buf = io.BytesIO()
            im.save(buf, format="PNG")
            out_bytes = buf.getvalue()
            out_mime = "image/png"
            ext = ".png"

        digest = hashlib.sha256(out_bytes).hexdigest()[:16]
        item_id = f"img_{digest}"
        out_path = os.path.join(IMG_DIR, f"{digest}{ext}")
        if not os.path.isfile(out_path):
            tmp = out_path + f".{os.getpid()}.tmp"
            with open(tmp, "wb") as f:
                f.write(out_bytes)
            os.replace(tmp, out_path)

        return {
            "kind": "image",
            "id": item_id,
            "path": out_path,
            "mime": out_mime,
            "w": int(w),
            "h": int(h),
            "sizeKb": max(1, int(round(len(out_bytes) / 1024.0))),
            "label": label,
            "ts": int(time.time() * 1000),
        }

    def _commit_fetched_item(self, item: Dict[str, Any]) -> bool:
        item_id = str(item.get("id") or "")
        if item_id and not (item_id == self.last_id and self.items and self.items[0].get("id") == item_id):
            self._prepend_item(item)
        return False

    def _fetch_selection_once(self) -> Optional[Dict[str, Any]]:
        try:
            res = subprocess.run(
                ["wl-paste", "--list-types"],
                capture_output=True,
                text=True,
                timeout=1.5,
            )
            if res.returncode != 0:
                return None
            offered = [line.strip() for line in res.stdout.splitlines() if line.strip()]
        except Exception:
            return None

        if not offered or "x-kde-passwordManagerHint" in offered:
            return None

        chosen_img_mime: Optional[str] = None
        for m in IMAGE_MIMES:
            if m in offered:
                chosen_img_mime = m
                break
        if chosen_img_mime is None:
            for off in offered:
                if off.startswith("image/") and "svg" not in off:
                    chosen_img_mime = off
                    break

        if chosen_img_mime is not None:
            try:
                p = subprocess.run(
                    ["wl-paste", "--type", chosen_img_mime],
                    capture_output=True,
                    timeout=3.0,
                )
                if p.returncode == 0:
                    item = self._prepare_image_item(p.stdout, chosen_img_mime)
                    if item is not None:
                        return item
            except Exception:
                pass

        if "text/uri-list" in offered:
            try:
                u = subprocess.run(
                    ["wl-paste", "--no-newline", "--type", "text/uri-list"],
                    capture_output=True,
                    text=True,
                    timeout=1.5,
                )
                uris = [ln.strip() for ln in u.stdout.splitlines() if ln.strip() and not ln.startswith("#")]
                if len(uris) == 1 and uris[0].startswith("file://"):
                    local_path = urllib.parse.unquote(urllib.parse.urlparse(uris[0]).path)
                    ext = os.path.splitext(local_path)[1].lower()
                    if ext in IMAGE_EXTS and os.path.isfile(local_path) and os.path.getsize(local_path) <= MAX_IMAGE_BYTES:
                        with open(local_path, "rb") as f:
                            raw = f.read()
                        mime_guess = "image/jpeg" if ext in (".jpg", ".jpeg") else (f"image/{ext[1:]}" if ext != ".jpg" else "image/png")
                        item = self._prepare_image_item(raw, mime_guess, label=os.path.basename(local_path))
                        if item is not None:
                            return item
            except Exception:
                pass

        text_mime: Optional[str] = None
        for cand in ("text/plain;charset=utf-8", "text/plain", "UTF8_STRING", "TEXT", "STRING"):
            if cand in offered:
                text_mime = cand
                break
        if text_mime is None:
            return None

        try:
            t = subprocess.run(
                ["wl-paste", "--no-newline", "--type", text_mime],
                capture_output=True,
                timeout=1.5,
            )
            if t.returncode != 0:
                return None
            txt = t.stdout.decode("utf-8", errors="replace")
        except Exception:
            return None

        if not txt or not txt.strip():
            return None
        digest = hashlib.sha256(txt.encode("utf-8")).hexdigest()[:16]
        return {
            "kind": "text",
            "id": f"txt_{digest}",
            "text": txt,
            "ts": int(time.time() * 1000),
        }

    def _fetch_selection_worker(self) -> None:
        while True:
            item = self._fetch_selection_once()
            if item is not None:
                GLib.idle_add(self._commit_fetched_item, item)
            with self._fetch_lock:
                if self._fetch_pending:
                    self._fetch_pending = False
                    continue
                self._fetching = False
                return

    def on_selection_changed(self, state: str) -> None:
        self._reap_copy_procs()
        if state in ("nil", "clear", "sensitive"):
            return
        if time.monotonic() < self._suppress_until:
            return
        with self._fetch_lock:
            if self._fetching:
                self._fetch_pending = True
                return
            self._fetching = True
        threading.Thread(target=self._fetch_selection_worker, daemon=True).start()

    def activate(self, item_id: str) -> None:
        self._reap_copy_procs()
        target = next((it for it in self.items if it.get("id") == item_id), None)
        if not target:
            return
        self.last_id = item_id
        self._suppress_until = time.monotonic() + 0.35
        target["ts"] = int(time.time() * 1000)
        self.items = [target] + [it for it in self.items if it.get("id") != item_id]
        self._save()
        self.sync_out()

        if target.get("kind") == "image":
            path = str(target.get("path") or "")
            mime = str(target.get("mime") or "image/png")
            if os.path.isfile(path):
                with open(path, "rb") as f:
                    p = subprocess.Popen(
                        ["wl-copy", "--type", mime],
                        stdin=f,
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                    )
                    self._copy_procs.append(p)
        else:
            txt = str(target.get("text") or "")
            p = subprocess.Popen(
                ["wl-copy", "--type", "text/plain;charset=utf-8"],
                stdin=subprocess.PIPE,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
            if p.stdin:
                try:
                    p.stdin.write(txt.encode("utf-8"))
                    p.stdin.close()
                except OSError:
                    pass
            self._copy_procs.append(p)

    def remove(self, item_id: str) -> None:
        self.items = [it for it in self.items if it.get("id") != item_id]
        self.last_id = str(self.items[0].get("id") or "") if self.items else ""
        self._gc_images()
        self._save()
        self.sync_out()

    def clear(self) -> None:
        self.items = []
        self.last_id = ""
        self._gc_images()
        self._save()
        self.sync_out()

    def query_active_screen(self) -> str:
        try:
            kwin = dbus.Interface(self.bus.get_object("org.kde.KWin", "/KWin"), "org.kde.KWin")
            return str(kwin.activeOutputName() or "")
        except Exception:
            return ""


def _normalize_handles(raw_handles: Any) -> Dict[str, bool]:
    out: Dict[str, bool] = {}
    if not isinstance(raw_handles, list):
        return out
    for item in raw_handles:
        h = str(item or "").strip()
        if h.startswith("{") and h.endswith("}"):
            h = h[1:-1]
        h = h.strip().lower()
        if not h or h == "undefined":
            continue
        out[h] = True
    return out


def _build_shade_js(action: str, targets: Dict[str, bool]) -> str:
    targets_json = json.dumps(targets, ensure_ascii=True)
    action_json = json.dumps(action, ensure_ascii=True)
    return f"""(function() {{
    var targets = {targets_json};
    var action = {action_json};
    var list = workspace.windowList();
    var lastRestored = null;
    for (var i = 0; i < list.length; i++) {{
        var w = list[i];
        if (!w) continue;
        var id = String(w.internalId || "").replace(/^\\{{|\\}}$/g, "").toLowerCase();
        if (!targets[id]) continue;
        if (action === "shade") {{
            if (!w.minimized && w.shadeable && !w.shade)
                w.shade = true;
        }} else if (action === "unshade") {{
            if (w.minimized)
                w.minimized = false;
            if (w.shade)
                w.shade = false;
            lastRestored = w;
        }} else if (action === "unshade-only") {{
            if (w.shade) {{
                w.shade = false;
                lastRestored = w;
            }}
        }} else if (action === "toggle") {{
            if (w.minimized) {{
                w.minimized = false;
                if (w.shade)
                    w.shade = false;
                lastRestored = w;
            }} else if (w.shadeable) {{
                w.shade = !w.shade;
                if (!w.shade)
                    lastRestored = w;
            }}
        }}
    }}
    if (lastRestored)
        workspace.activeWindow = lastRestored;
}})();
"""


def run_shade_window(bus: dbus.Bus, action: str, raw_handles: Any) -> None:
    if action not in VALID_SHADE_ACTIONS:
        return
    targets = _normalize_handles(raw_handles)
    if not targets:
        return

    js_code = _build_shade_js(action, targets)
    temp_path: Optional[str] = None
    plugin_name = f"future_shell_shade_{os.getpid()}_{time.time_ns()}"
    script_id = -1
    scripting = dbus.Interface(
        bus.get_object("org.kde.KWin", "/Scripting"),
        "org.kde.kwin.Scripting",
    )
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            prefix="future-shell-shade-",
            suffix=".js",
            delete=False,
            encoding="utf-8",
        ) as fp:
            fp.write(js_code)
            temp_path = fp.name

        script_id = int(scripting.loadScript(temp_path, plugin_name, signature="ss"))
        if script_id >= 0:
            script_obj = bus.get_object("org.kde.KWin", f"/Scripting/Script{script_id}")
            dbus.Interface(script_obj, "org.kde.kwin.Script").run()
    except Exception as exc:
        sys.stderr.write(f"shell-helper shade-window error: {exc}\n")
        sys.stderr.flush()
    finally:
        if script_id >= 0:
            try:
                scripting.unloadScript(plugin_name, signature="s")
            except Exception:
                pass
        if temp_path and os.path.exists(temp_path):
            try:
                os.unlink(temp_path)
            except OSError:
                pass


class LauncherDbusBridge(dbus.service.Object):
    """Handles KWin ModifierOnlyShortcuts (Meta -> org.quickshell.FutureDock /Launcher)."""

    def __init__(self, bus: dbus.Bus, mgr: ClipboardManager) -> None:
        super().__init__(bus, DOCK_OBJ_PATH)
        self._mgr = mgr

    @dbus.service.method(DOCK_IFACE_NAME, in_signature="", out_signature="")
    def toggleLauncher(self) -> None:
        emit({"event": "toggle-launcher", "screen": self._mgr.query_active_screen()})

    @dbus.service.method(DOCK_IFACE_NAME, in_signature="", out_signature="")
    def activateLauncherMenu(self) -> None:
        emit({"event": "toggle-launcher", "screen": self._mgr.query_active_screen()})


def register_dbus_launcher(bus: dbus.Bus, mgr: ClipboardManager) -> Optional[LauncherDbusBridge]:
    try:
        flags = (
            dbus.bus.NAME_FLAG_ALLOW_REPLACEMENT
            | dbus.bus.NAME_FLAG_DO_NOT_QUEUE
            | dbus.bus.NAME_FLAG_REPLACE_EXISTING
        )
        ret = bus.request_name(DOCK_BUS_NAME, flags)
        if ret in (
            dbus.bus.REQUEST_NAME_REPLY_PRIMARY_OWNER,
            dbus.bus.REQUEST_NAME_REPLY_ALREADY_OWNER,
        ):
            return LauncherDbusBridge(bus, mgr)
    except Exception as exc:
        sys.stderr.write(f"shell-helper D-Bus launcher bridge warning: {exc}\n")
        sys.stderr.flush()
    return None


def register_global_shortcuts(bus: dbus.Bus, mgr: ClipboardManager) -> None:
    try:
        kga_obj = bus.get_object("org.kde.kglobalaccel", "/kglobalaccel")
        kga = dbus.Interface(kga_obj, "org.kde.KGlobalAccel")
        empty_keys = dbus.Array([], signature="i")

        for stale in (
            ["plasmashell", "show-on-mouse-pos", "plasmashell", ""],
            ["kos-platform", "net.local.kos-clipboard", "kos-platform", ""],
        ):
            try:
                cur = [int(x) for x in kga.shortcut(stale)]
                if META_V_KEY in cur:
                    rem = [k for k in cur if k != META_V_KEY]
                    kga.setForeignShortcut(
                        stale,
                        dbus.Array([dbus.Int32(k) for k in rem], signature="i") if rem else empty_keys,
                    )
            except Exception:
                pass

        plasma_launcher = ["plasmashell", "activate application launcher", "plasmashell", ""]
        try:
            cur_launcher = [int(x) for x in kga.shortcut(plasma_launcher)]
            if any(k in (META_ONLY_KEY, META_MOD_META_KEY) for k in cur_launcher):
                rem_launcher = [k for k in cur_launcher if k not in (META_ONLY_KEY, META_MOD_META_KEY)]
                kga.setForeignShortcut(
                    plasma_launcher,
                    dbus.Array([dbus.Int32(k) for k in rem_launcher], signature="i") if rem_launcher else empty_keys,
                )
        except Exception:
            pass

        force_present_flags = dbus.UInt32(2 | 4)

        clip_action = ["md3-shell", "toggle-clipboard", "Future Shell", "剪贴板历史 (Win+V)"]
        kga.doRegister(clip_action)
        kga.setShortcut(clip_action, dbus.Array([dbus.Int32(META_V_KEY)], signature="i"), force_present_flags)

        launcher_action = ["md3-shell", "toggle-launcher", "Future Shell", "应用启动器 (Win)"]
        kga.doRegister(launcher_action)
        kga.setShortcut(launcher_action, dbus.Array([dbus.Int32(META_ONLY_KEY)], signature="i"), force_present_flags)

        comp_path = str(kga.getComponent("md3-shell"))

        def _on_pressed(comp_unique: str, shortcut_unique: str, _ts: int) -> None:
            if str(comp_unique) != "md3-shell":
                return
            sc_name = str(shortcut_unique)
            if sc_name == "toggle-clipboard":
                emit({"event": "toggle", "screen": mgr.query_active_screen()})
            elif sc_name == "toggle-launcher":
                emit({"event": "toggle-launcher", "screen": mgr.query_active_screen()})

        bus.add_signal_receiver(
            _on_pressed,
            signal_name="globalShortcutPressed",
            dbus_interface="org.kde.kglobalaccel.Component",
            bus_name="org.kde.kglobalaccel",
            path=comp_path,
        )
    except Exception as exc:
        sys.stderr.write(f"shell-helper KGlobalAccel registration warning: {exc}\n")
        sys.stderr.flush()


class BrightnessManager:
    """Zero-fork org.kde.ScreenBrightness D-Bus reader/writer & signal watcher."""

    SVC = "org.kde.ScreenBrightness"
    ROOT_PATH = "/org/kde/ScreenBrightness"
    ROOT_IFACE = "org.kde.ScreenBrightness"
    DISP_IFACE = "org.kde.ScreenBrightness.Display"
    PROPS_IFACE = "org.freedesktop.DBus.Properties"

    def __init__(self, bus: dbus.Bus) -> None:
        self.bus = bus
        self._pending_sync: int = 0
        try:
            self.bus.add_signal_receiver(
                self._on_signal,
                dbus_interface=self.ROOT_IFACE,
                bus_name=self.SVC,
            )
        except Exception:
            pass

    def _on_signal(self, *_args: Any) -> None:
        if self._pending_sync:
            return
        self._pending_sync = GLib.timeout_add(40, self._flush_signal_sync)

    def _flush_signal_sync(self) -> bool:
        self._pending_sync = 0
        self.sync_out()
        return False

    def read_displays(self) -> List[Dict[str, Any]]:
        out: List[Dict[str, Any]] = []
        try:
            names = self.bus.call_blocking(
                self.SVC,
                self.ROOT_PATH,
                self.PROPS_IFACE,
                "Get",
                "ss",
                [self.ROOT_IFACE, "DisplaysDBusNames"],
                timeout=0.5,
            )
            for raw_d in names:
                d = str(raw_d)
                props = self.bus.call_blocking(
                    self.SVC,
                    f"{self.ROOT_PATH}/{d}",
                    self.PROPS_IFACE,
                    "GetAll",
                    "s",
                    [self.DISP_IFACE],
                    timeout=0.5,
                )
                mx = max(1, int(props.get("MaxBrightness", 1)))
                val = int(props.get("Brightness", mx))
                out.append({
                    "id": d,
                    "label": str(props.get("Label", d)),
                    "internal": bool(props.get("IsInternal", False)),
                    "brightness": val,
                    "max": mx,
                    "ratio": max(0.05, min(1.0, float(val) / float(mx))),
                })
            out.sort(key=lambda x: (0 if x["internal"] else 1, x["id"]))
        except Exception:
            return []
        return out

    def sync_out(self) -> None:
        emit({"event": "brightness", "displays": self.read_displays()})

    def set_many(self, items: Any) -> None:
        if not isinstance(items, list):
            return
        for item in items:
            if not isinstance(item, dict):
                continue
            did = str(item.get("id") or "")
            if not did:
                continue
            try:
                val = int(item.get("val", 0))
                self.bus.call_blocking(
                    self.SVC,
                    f"{self.ROOT_PATH}/{did}",
                    self.DISP_IFACE,
                    "SetBrightness",
                    "iu",
                    [dbus.Int32(val), dbus.UInt32(0)],
                    timeout=0.4,
                )
            except Exception:
                pass


def main() -> int:
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    loop = GLib.MainLoop()

    mgr = ClipboardManager(bus)
    mgr.sync_out()
    bright_mgr = BrightnessManager(bus)
    bright_mgr.sync_out()
    _bridge = register_dbus_launcher(bus, mgr)
    register_global_shortcuts(bus, mgr)

    watch_proc = subprocess.Popen(
        ["wl-paste", "--watch", "sh", "-c", 'cat >/dev/null; printf "%s\\n" "${CLIPBOARD_STATE:-data}"'],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        bufsize=1,
        start_new_session=True,
    )

    def _kill_watcher() -> None:
        if watch_proc.poll() is None:
            try:
                os.killpg(watch_proc.pid, signal.SIGTERM)
            except OSError:
                try:
                    watch_proc.terminate()
                except OSError:
                    pass

    def _cleanup_and_quit(*_args: Any) -> bool:
        _kill_watcher()
        mgr._reap_copy_procs()
        loop.quit()
        return False

    GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, _cleanup_and_quit)
    GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, _cleanup_and_quit)

    if watch_proc.stdout is not None:
        def _on_watch_out(fd: int, cond: int) -> bool:
            if cond & (GLib.IO_HUP | GLib.IO_ERR | GLib.IO_NVAL):
                return False
            line = watch_proc.stdout.readline()
            if not line:
                return False
            mgr.on_selection_changed(line.strip())
            return True

        GLib.io_add_watch(
            watch_proc.stdout.fileno(),
            GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR,
            _on_watch_out,
        )

    def _on_stdin(fd: int, cond: int) -> bool:
        if cond & (GLib.IO_HUP | GLib.IO_ERR | GLib.IO_NVAL):
            return _cleanup_and_quit()
        line = sys.stdin.readline()
        if not line:
            return _cleanup_and_quit()
        try:
            msg = json.loads(line)
            cmd = msg.get("cmd")
            if cmd == "activate":
                mgr.activate(str(msg.get("id") or ""))
            elif cmd == "remove":
                mgr.remove(str(msg.get("id") or ""))
            elif cmd == "clear":
                mgr.clear()
            elif cmd == "brightness-refresh":
                bright_mgr.sync_out()
            elif cmd == "brightness-set":
                bright_mgr.set_many(msg.get("items"))
            elif cmd == "shade-window":
                run_shade_window(bus, str(msg.get("action") or ""), msg.get("handles"))
            elif cmd == "set-desktop":
                did = str(msg.get("id") or "")
                if did:
                    bus.call_blocking(
                        "org.kde.KWin",
                        "/VirtualDesktopManager",
                        "org.freedesktop.DBus.Properties",
                        "Set",
                        "ssv",
                        [
                            "org.kde.KWin.VirtualDesktopManager",
                            "current",
                            dbus.String(did, variant_level=1),
                        ],
                        timeout=0.5,
                    )
            elif cmd == "create-desktop":
                pos = int(msg.get("pos", 99))
                name = str(msg.get("name") or "")
                bus.call_blocking(
                    "org.kde.KWin",
                    "/VirtualDesktopManager",
                    "org.kde.KWin.VirtualDesktopManager",
                    "createDesktop",
                    "us",
                    [dbus.UInt32(max(0, pos)), dbus.String(name)],
                    timeout=0.5,
                )
            elif cmd == "remove-desktop":
                did = str(msg.get("id") or "")
                if did:
                    bus.call_blocking(
                        "org.kde.KWin",
                        "/VirtualDesktopManager",
                        "org.kde.KWin.VirtualDesktopManager",
                        "removeDesktop",
                        "s",
                        [dbus.String(did)],
                        timeout=0.5,
                    )
            elif cmd == "kwin-shortcut":
                sc_name = str(msg.get("name") or "")
                if sc_name:
                    bus.call_blocking(
                        "org.kde.kglobalaccel",
                        "/component/kwin",
                        "org.kde.kglobalaccel.Component",
                        "invokeShortcut",
                        "s",
                        [dbus.String(sc_name)],
                        timeout=0.5,
                    )
        except Exception:
            pass
        return True

    GLib.io_add_watch(
        sys.stdin.fileno(),
        GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR,
        _on_stdin,
    )

    try:
        loop.run()
    except KeyboardInterrupt:
        pass
    finally:
        _kill_watcher()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
