#!/usr/bin/env python3
"""Shade, unshade, or toggle KWin windows by handle (internalId) via KWin Scripting D-Bus."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

VALID_ACTIONS = ("shade", "unshade", "unshade-only", "toggle")


def normalize_handles(raw_handles):
    out = {}
    for item in raw_handles:
        h = str(item or "").strip()
        if h.startswith("{") and h.endswith("}"):
            h = h[1:-1]
        h = h.strip().lower()
        if not h or h == "undefined":
            continue
        out[h] = True
    return out


def build_js(action, targets):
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


def run_via_dbus(temp_path, plugin_name):
    import dbus

    bus = dbus.SessionBus()
    scripting = dbus.Interface(
        bus.get_object("org.kde.KWin", "/Scripting"),
        "org.kde.kwin.Scripting",
    )
    script_id = -1
    try:
        script_id = int(scripting.loadScript(temp_path, plugin_name, signature="ss"))
        if script_id >= 0:
            script_obj = bus.get_object("org.kde.KWin", f"/Scripting/Script{script_id}")
            dbus.Interface(script_obj, "org.kde.kwin.Script").run()
    finally:
        if script_id >= 0:
            try:
                scripting.unloadScript(plugin_name, signature="s")
            except Exception:
                pass


def run_via_qdbus(temp_path, plugin_name):
    qdbus = shutil.which("qdbus6") or shutil.which("qdbus") or "/usr/bin/qdbus6"
    loaded = False
    try:
        res = subprocess.run(
            [qdbus, "org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting.loadScript", temp_path, plugin_name],
            capture_output=True,
            text=True,
            timeout=3,
            check=False,
        )
        if res.returncode != 0:
            return
        try:
            script_id = int((res.stdout or "").strip())
        except ValueError:
            return
        if script_id >= 0:
            loaded = True
            subprocess.run(
                [qdbus, "org.kde.KWin", f"/Scripting/Script{script_id}", "org.kde.kwin.Script.run"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=3,
                check=False,
            )
    finally:
        if loaded:
            try:
                subprocess.run(
                    [qdbus, "org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting.unloadScript", plugin_name],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    timeout=3,
                    check=False,
                )
            except Exception:
                pass


def main():
    args = sys.argv[1:]
    dry_run = False
    if args and args[0] == "--dry-run":
        dry_run = True
        args = args[1:]

    if len(args) < 2:
        return 0

    action = str(args[0]).strip()
    if action not in VALID_ACTIONS:
        sys.stderr.write(f"kwin-shade: invalid action {action!r}\n")
        return 2

    targets = normalize_handles(args[1:])
    if not targets:
        return 0

    js_code = build_js(action, targets)
    if dry_run:
        sys.stdout.write(js_code)
        return 0

    temp_path = None
    plugin_name = f"future_dock_shade_{os.getpid()}_{time.time_ns()}"
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            prefix="future-dock-shade-",
            suffix=".js",
            delete=False,
            encoding="utf-8",
        ) as fp:
            fp.write(js_code)
            temp_path = fp.name

        try:
            run_via_dbus(temp_path, plugin_name)
        except ImportError:
            run_via_qdbus(temp_path, plugin_name)
    except Exception as exc:
        sys.stderr.write(f"kwin-shade: {exc}\n")
        return 1
    finally:
        if temp_path and os.path.exists(temp_path):
            try:
                os.unlink(temp_path)
            except OSError:
                pass

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
