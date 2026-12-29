#!/usr/bin/env python3
"""Unified resident helper for future-shell.

Combines:
- Event-driven Wayland clipboard history (`wl-paste --watch`, text + images).
- KGlobalAccel global shortcut registration (`Meta+V` clipboard, lone `Meta` launcher).
- `org.quickshell.FutureDock` D-Bus service (`/Launcher`) for KWin ModifierOnlyShortcuts.
- Zero-spawn KWin window shade/unshade (`shade-window` command via KWin Scripting D-Bus).
- Zero-spawn KWin VirtualDesktop & KGlobalAccel shortcut dispatch.
"""
import ctypes
import glob
import hashlib
import importlib.util
import io
import json
import os
import re
import shutil
import signal
import struct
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

MAX_ITEMS = 80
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


_RE_HEX_COLOR = re.compile(r"^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$")
_RE_RGB_COLOR = re.compile(
    r"^rgba?\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})(?:\s*[,/]\s*((?:\d+(?:\.\d+)?|\.\d+)%?))?\s*\)$",
    re.IGNORECASE,
)
_RE_URL = re.compile(
    r"^(https?://[^\s<>\"']+|www\.[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}(?:/[^\s<>\"']*)?)$",
    re.IGNORECASE,
)
_CODE_PREFIXES = (
    "sudo ", "zypper ", "systemctl ", "journalctl ", "git ", "docker ", "podman ",
    "kubectl ", "npm ", "pnpm ", "yarn ", "python ", "python3 ", "pip ", "cargo ",
    "go ", "curl ", "wget ", "ssh ", "scp ", "rsync ", "chmod ", "chown ", "export ",
    "#!/",
)
_CODE_TOKENS = (
    "function ", "const ", "let ", "import ", "from ", "return ", "class ", "def ",
    "async ", "await ", "SELECT ", "INSERT ", "UPDATE ", "=>", " !== ", " === ",
    "std::", "console.log(", "println!(",
)


def _set_pdeathsig() -> None:
    try:
        ctypes.CDLL("libc.so.6").prctl(1, signal.SIGTERM)
    except Exception:
        pass


def _classify_text_meta(txt: str) -> Dict[str, Any]:
    s = txt.strip()
    preview = " ".join(s.split())[:220]

    # 1. Color (#RGB / #RRGGBB / #RRGGBBAA / rgb / rgba)
    if len(s) <= 48:
        m_hex = _RE_HEX_COLOR.match(s)
        if m_hex:
            raw_h = m_hex.group(1)
            if len(raw_h) == 3:
                norm = "#" + "".join(ch * 2 for ch in raw_h).upper()
            elif len(raw_h) == 6:
                norm = "#" + raw_h.upper()
            else:
                # CSS #RRGGBBAA -> Qt #AARRGGBB
                norm = "#" + (raw_h[6:8] + raw_h[0:6]).upper()
            return {"category": "color", "colorHex": norm, "preview": s}

        m_rgb = _RE_RGB_COLOR.match(s)
        if m_rgb:
            r = min(255, int(m_rgb.group(1)))
            g = min(255, int(m_rgb.group(2)))
            b = min(255, int(m_rgb.group(3)))
            a_str = m_rgb.group(4)
            if a_str:
                try:
                    if a_str.endswith("%"):
                        a_val = max(0.0, min(1.0, float(a_str[:-1]) / 100.0))
                    else:
                        a_val = max(0.0, min(1.0, float(a_str)))
                except ValueError:
                    a_val = None
                if a_val is not None:
                    aa = int(round(a_val * 255))
                    norm = f"#{aa:02X}{r:02X}{g:02X}{b:02X}"
                    return {"category": "color", "colorHex": norm, "preview": s}
            else:
                norm = f"#{r:02X}{g:02X}{b:02X}"
                return {"category": "color", "colorHex": norm, "preview": s}

    # 2. Single URL / Link
    if "\n" not in s and len(s) <= 2048 and _RE_URL.match(s):
        full_url = s if s.lower().startswith(("http://", "https://")) else ("https://" + s)
        try:
            host = (urllib.parse.urlparse(full_url).netloc or "").lower()
            if host.startswith("www."):
                host = host[4:]
        except Exception:
            host = ""
        return {"category": "link", "url": full_url, "domain": host, "preview": s}

    # 3. Code / JSON / Shell command
    is_code = False
    if (s.startswith("{") and s.endswith("}")) or (s.startswith("[") and s.endswith("]")):
        if len(s) >= 6:
            try:
                parsed = json.loads(s)
                if isinstance(parsed, (dict, list)):
                    is_code = True
            except Exception:
                pass
    if not is_code:
        if any(s.startswith(pfx) for pfx in _CODE_PREFIXES):
            is_code = True
        elif any(tok in s for tok in _CODE_TOKENS):
            is_code = True
        elif "\n" in s:
            lines = [ln for ln in txt.splitlines() if ln.strip()]
            indented = sum(1 for ln in lines if ln.startswith(("  ", "\t")))
            punct = sum(1 for ln in lines if ln.rstrip().endswith((";", "{", "}", "):", "->")))
            if len(lines) >= 2 and (indented >= 1 and punct >= 1 or punct >= 2):
                is_code = True

    if is_code:
        return {"category": "code", "preview": preview}

    return {"category": "text", "preview": preview}


def _enrich_item(entry: Dict[str, Any]) -> Dict[str, Any]:
    out = dict(entry)
    out["pinned"] = bool(out.get("pinned", False))
    if out.get("kind") == "image":
        out["category"] = "image"
        lbl = str(out.get("label") or "").strip()
        dims = f"{out.get('w', '')}×{out.get('h', '')}" if out.get("w") and out.get("h") else "图片"
        out["preview"] = f"{lbl} ({dims})" if lbl else dims
    else:
        txt = str(out.get("text") or "")
        meta = _classify_text_meta(txt)
        out["category"] = meta["category"]
        out["preview"] = meta["preview"]
        for k in ("colorHex", "url", "domain"):
            if k in meta:
                out[k] = meta[k]
            else:
                out.pop(k, None)
    return out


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
                            loaded.append(_enrich_item({
                                "kind": "text",
                                "id": f"txt_{digest}",
                                "text": txt,
                                "ts": now_ms - idx,
                            }))
                        elif isinstance(entry, dict):
                            kind = entry.get("kind")
                            if kind == "image":
                                path = str(entry.get("path") or "")
                                if path and os.path.isfile(path):
                                    loaded.append(_enrich_item(entry))
                            elif kind == "text":
                                txt = str(entry.get("text") or "")
                                if txt.strip():
                                    loaded.append(_enrich_item(entry))
            except Exception:
                loaded = []
        self.items = self._trim_items(loaded)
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

    def _trim_items(self, items: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
        if len(items) <= MAX_ITEMS:
            return items
        pinned = [it for it in items if it.get("pinned")]
        unpinned = [it for it in items if not it.get("pinned")]
        keep_unpinned = max(0, MAX_ITEMS - len(pinned))
        allowed_ids = {id(it) for it in pinned[:MAX_ITEMS]} | {id(it) for it in unpinned[:keep_unpinned]}
        return [it for it in items if id(it) in allowed_ids][:MAX_ITEMS]

    def sync_out(self) -> None:
        emit({"event": "sync", "items": self.items})

    def _prepend_item(self, item: Dict[str, Any]) -> None:
        enriched = _enrich_item(item)
        item_id = str(enriched["id"])
        prev = next((it for it in self.items if it.get("id") == item_id), None)
        if prev and prev.get("pinned"):
            enriched["pinned"] = True
        self.last_id = item_id
        filtered = [it for it in self.items if it.get("id") != item_id]
        self.items = self._trim_items([enriched] + filtered)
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
        w, h = 0, 0
        # Fast-path PNG header parse avoids loading Pillow (~10 MiB RSS) for 99% of desktop screenshots
        if hint_mime == "image/png" and len(raw) >= 24 and raw[:8] == b"\x89PNG\r\n\x1a\n":
            try:
                w, h = struct.unpack(">II", raw[16:24])
            except Exception:
                w, h = 0, 0

        im = None
        if w <= 0 or h <= 0 or hint_mime not in ("image/jpeg", "image/webp", "image/png"):
            try:
                from PIL import Image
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
            if im is None:
                return None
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

        return _enrich_item({
            "kind": "image",
            "id": item_id,
            "path": out_path,
            "mime": out_mime,
            "w": int(w),
            "h": int(h),
            "sizeKb": max(1, int(round(len(out_bytes) / 1024.0))),
            "label": label,
            "ts": int(time.time() * 1000),
        })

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
        return _enrich_item({
            "kind": "text",
            "id": f"txt_{digest}",
            "text": txt,
            "ts": int(time.time() * 1000),
        })

    def _fetch_selection_worker(self) -> None:
        try:
            while True:
                try:
                    item = self._fetch_selection_once()
                except Exception:
                    item = None
                if item is not None:
                    GLib.idle_add(self._commit_fetched_item, item)
                with self._fetch_lock:
                    if self._fetch_pending:
                        self._fetch_pending = False
                        continue
                    self._fetching = False
                    return
        finally:
            with self._fetch_lock:
                self._fetching = False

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

    def toggle_pin(self, item_id: str) -> None:
        changed = False
        for it in self.items:
            if it.get("id") == item_id:
                it["pinned"] = not bool(it.get("pinned", False))
                changed = True
                break
        if changed:
            self._save()
            self.sync_out()

    def remove(self, item_id: str) -> None:
        self.items = [it for it in self.items if it.get("id") != item_id]
        self.last_id = str(self.items[0].get("id") or "") if self.items else ""
        self._gc_images()
        self._save()
        self.sync_out()

    def clear(self, include_pinned: bool = False) -> None:
        if include_pinned:
            self.items = []
        else:
            self.items = [it for it in self.items if it.get("pinned")]
        self.last_id = str(self.items[0].get("id") or "") if self.items else ""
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
                    "ratio": max(0.0, min(1.0, float(val) / float(mx))),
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


def register_unity_badge_listener(bus: dbus.Bus) -> None:
    """In-process com.canonical.Unity.LauncherEntry listener (replaces standalone dbus-monitor process)."""
    def _on_update(app_uri: Any, props: Any) -> None:
        if not isinstance(props, dict):
            return
        clean: Dict[str, Any] = {}
        for k in ("count", "count-visible", "progress", "progress-visible", "urgent"):
            if k in props:
                v = props[k]
                if k in ("count-visible", "progress-visible", "urgent"):
                    clean[k] = bool(v)
                elif k == "count":
                    try:
                        clean[k] = int(v)
                    except Exception:
                        pass
                else:
                    try:
                        clean[k] = float(v)
                    except Exception:
                        pass
        emit({"event": "launcher-badge", "uri": str(app_uri or ""), "props": clean})

    try:
        bus.add_signal_receiver(
            _on_update,
            signal_name="Update",
            dbus_interface="com.canonical.Unity.LauncherEntry",
        )
    except Exception:
        pass
    try:
        bus.add_signal_receiver(
            lambda *_a, **_kw: emit({"event": "activity-linking"}),
            path="/ActivityManager/Resources/Linking",
        )
    except Exception:
        pass


class SystemMonitorPoller:
    """Zero-fork in-process /proc & sysfs hardware telemetry poller (eliminates 1,200 python3 forks/hr)."""

    def __init__(self) -> None:
        self.enabled: bool = False
        self._timer_id: int = 0
        self._cpu_model: str = ""
        self._temp_paths: Optional[List[str]] = None

    def _resolve_static(self) -> None:
        if not self._cpu_model:
            model = "Linux CPU"
            try:
                with open("/proc/cpuinfo", "r", encoding="utf-8", errors="ignore") as f:
                    for line in f:
                        if line.lower().startswith("model name"):
                            m = line.split(":", 1)[1].strip()
                            for drop in ("(R)", "(TM)", "CPU", "Processor", "12th Gen ", "13th Gen ", "14th Gen "):
                                m = m.replace(drop, "")
                            model = " ".join(m.split())[:28] or model
                            break
            except Exception:
                pass
            self._cpu_model = model

        if self._temp_paths is None:
            found: List[str] = []
            for pat in ("/sys/class/hwmon/hwmon*/temp*_input", "/sys/class/thermal/thermal_zone*/temp"):
                for p in sorted(glob.glob(pat)):
                    try:
                        with open(p, "r", encoding="utf-8") as tf:
                            v = int(tf.read().strip())
                        c = v / 1000.0 if v > 200 else float(v)
                        if 10.0 <= c <= 125.0:
                            found.append(p)
                    except Exception:
                        pass
                if found:
                    break
            self._temp_paths = found

    def sample_now(self) -> None:
        self._resolve_static()
        res: Dict[str, Any] = {
            "cpu_total": 0.0,
            "cpu_idle": 0.0,
            "cpu_model": self._cpu_model,
            "temp": 0,
            "mem_used": 0.0,
            "mem_total": 0.0,
            "disk_free": 0.0,
            "disk_total": 0.0,
        }
        try:
            with open("/proc/stat", "r", encoding="utf-8") as f:
                parts = f.readline().split()
                if len(parts) >= 5:
                    nums = [float(x) for x in parts[1:9]]
                    res["cpu_total"] = sum(nums)
                    res["cpu_idle"] = nums[3] + (nums[4] if len(nums) > 4 else 0.0)
        except Exception:
            pass

        try:
            mem_total_kb = 0
            mem_avail_kb = 0
            with open("/proc/meminfo", "r", encoding="utf-8") as f:
                for line in f:
                    if line.startswith("MemTotal:"):
                        mem_total_kb = int(line.split()[1])
                    elif line.startswith("MemAvailable:"):
                        mem_avail_kb = int(line.split()[1])
                    if mem_total_kb and mem_avail_kb:
                        break
            tot = mem_total_kb / (1024.0 * 1024.0)
            avail = mem_avail_kb / (1024.0 * 1024.0)
            res["mem_total"] = round(tot, 1)
            res["mem_used"] = round(max(0.0, tot - avail), 1)
        except Exception:
            pass

        try:
            st = os.statvfs("/")
            res["disk_total"] = round((st.f_blocks * st.f_frsize) / (1024.0 ** 3), 1)
            res["disk_free"] = round((st.f_bavail * st.f_frsize) / (1024.0 ** 3), 1)
        except Exception:
            pass

        if self._temp_paths:
            best_t = 0.0
            for tp in self._temp_paths:
                try:
                    with open(tp, "r", encoding="utf-8") as tf:
                        v = int(tf.read().strip())
                    c = v / 1000.0 if v > 200 else float(v)
                    if 10.0 <= c <= 125.0 and c > best_t:
                        best_t = c
                except Exception:
                    pass
            if best_t > 0:
                res["temp"] = int(round(best_t))

        emit({"event": "sysmon", "data": res})

    def _on_tick(self) -> bool:
        if not self.enabled:
            self._timer_id = 0
            return False
        self.sample_now()
        return True

    def set_enabled(self, flag: bool) -> None:
        self.enabled = bool(flag)
        if self.enabled:
            self.sample_now()
            if not self._timer_id:
                self._timer_id = GLib.timeout_add_seconds(3, self._on_tick)
        elif self._timer_id:
            GLib.source_remove(self._timer_id)
            self._timer_id = 0


class StocksFetcher:
    """Zero-fork threaded quote fetcher reusing stocks-cli.py logic inside shell-helper."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._busy = False
        self._mod: Any = None

    def _ensure_mod(self) -> Any:
        if self._mod is not None:
            return self._mod
        cli_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "stocks-cli.py")
        spec = importlib.util.spec_from_file_location("stocks_cli_mod", cli_path)
        if spec and spec.loader:
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            self._mod = mod
        return self._mod

    def request_fetch(self, raw_symbols: Any) -> None:
        with self._lock:
            if self._busy:
                return
            self._busy = True
        t = threading.Thread(target=self._worker, args=(raw_symbols,), daemon=True)
        t.start()

    def _worker(self, raw_symbols: Any) -> None:
        try:
            try:
                mod = self._ensure_mod()
            except Exception as exc:
                err_payload = {"ok": False, "source": "none", "items": [], "error": str(exc)}
                GLib.idle_add(lambda p=err_payload: (emit({"event": "stocks", "data": p}), False)[1])
                return
            if mod is None:
                err_payload = {"ok": False, "source": "none", "items": [], "error": "loader failed"}
                GLib.idle_add(lambda p=err_payload: (emit({"event": "stocks", "data": p}), False)[1])
                return
            syms: List[str] = []
            parts = raw_symbols if isinstance(raw_symbols, list) else str(raw_symbols or "").split(",")
            for part in parts:
                ns = mod._normalize_symbol(str(part))
                if ns and ns not in syms:
                    syms.append(ns)
            if not syms:
                syms = list(mod.DEFAULT_SYMBOLS)

            items = []
            source = "tencent"
            error = ""
            try:
                items = mod._fetch_tencent(syms)
            except Exception as exc:
                error = str(exc)
            if not items:
                source = "sina"
                try:
                    items = mod._fetch_sina(syms)
                    error = ""
                except Exception as exc:
                    error = (error + "; " if error else "") + str(exc)

            payload = {
                "ok": len(items) > 0,
                "source": source if items else "none",
                "items": items,
                "error": error,
            }
            GLib.idle_add(lambda p=payload: (emit({"event": "stocks", "data": p}), False)[1])
        finally:
            with self._lock:
                self._busy = False


def main() -> int:
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    loop = GLib.MainLoop()

    mgr = ClipboardManager(bus)
    mgr.sync_out()
    bright_mgr = BrightnessManager(bus)
    bright_mgr.sync_out()
    sysmon = SystemMonitorPoller()
    stocks_fetcher = StocksFetcher()
    _bridge = register_dbus_launcher(bus, mgr)
    register_global_shortcuts(bus, mgr)
    register_unity_badge_listener(bus)

    watch_proc = subprocess.Popen(
        ["wl-paste", "--watch", "sh", "-c", 'printf "%s\\n" "${CLIPBOARD_STATE:-data}"'],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        bufsize=1,
        preexec_fn=_set_pdeathsig,
    )

    def _kill_watcher() -> None:
        if watch_proc.poll() is None:
            try:
                watch_proc.terminate()
                watch_proc.wait(timeout=0.5)
            except subprocess.TimeoutExpired:
                try:
                    watch_proc.kill()
                    watch_proc.wait(timeout=0.5)
                except Exception:
                    pass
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
                watch_proc.poll()
                return False
            line = watch_proc.stdout.readline()
            if not line:
                watch_proc.poll()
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
            elif cmd == "pin":
                mgr.toggle_pin(str(msg.get("id") or ""))
            elif cmd == "remove":
                mgr.remove(str(msg.get("id") or ""))
            elif cmd == "clear":
                mgr.clear(bool(msg.get("all", False)))
            elif cmd == "brightness-refresh":
                bright_mgr.sync_out()
            elif cmd == "brightness-set":
                bright_mgr.set_many(msg.get("items"))
            elif cmd == "sysmon-set":
                sysmon.set_enabled(bool(msg.get("enabled", False)))
            elif cmd == "sysmon-refresh":
                sysmon.sample_now()
            elif cmd == "stocks-fetch":
                stocks_fetcher.request_fetch(msg.get("symbols"))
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
