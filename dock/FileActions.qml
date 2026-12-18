pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// System-style file actions for folder stacks: KDE "open with" apps,
// Dolphin service menus (kio/servicemenus), reveal, terminal, clipboard,
// Ark compress/extract, trash and the KIO properties dialog.
Singleton {
    id: root

    property var pendingCallback: null
    property string pendingPath: ""

    readonly property string home: Quickshell.env("HOME")

    readonly property string probeScript:
        "import json, os, sys, subprocess, shlex, urllib.parse\n"
        + "path = sys.argv[1]\n"
        + "is_dir = os.path.isdir(path)\n"
        + "mime = 'inode/directory' if is_dir else ''\n"
        + "if not mime:\n"
        + "    try:\n"
        + "        mime = subprocess.run(['xdg-mime', 'query', 'filetype', path], capture_output=True, text=True, timeout=3).stdout.strip()\n"
        + "    except Exception:\n"
        + "        mime = ''\n"
        + "mime = mime or 'application/octet-stream'\n"
        + "home = os.path.expanduser('~')\n"
        + "data_dirs = [os.environ.get('XDG_DATA_HOME') or os.path.join(home, '.local/share')]\n"
        + "data_dirs += (os.environ.get('XDG_DATA_DIRS') or '/usr/local/share:/usr/share').split(':')\n"
        + "lang = (os.environ.get('LANG') or 'zh_CN').split('.')[0]\n"
        + "def parse(p):\n"
        + "    groups, cur = {}, None\n"
        + "    try:\n"
        + "        with open(p, encoding='utf-8', errors='replace') as fh:\n"
        + "            for raw in fh:\n"
        + "                line = raw.strip()\n"
        + "                if not line or line.startswith('#'):\n"
        + "                    continue\n"
        + "                if line.startswith('[') and line.endswith(']'):\n"
        + "                    cur = line[1:-1]; groups.setdefault(cur, {}); continue\n"
        + "                if cur is None or '=' not in line:\n"
        + "                    continue\n"
        + "                k, v = line.split('=', 1)\n"
        + "                groups[cur][k.strip()] = v.strip()\n"
        + "    except OSError:\n"
        + "        pass\n"
        + "    return groups\n"
        + "def loc(g, key):\n"
        + "    for k in (key + '[' + lang + ']', key + '[' + lang.split('_')[0] + ']', key):\n"
        + "        if g.get(k):\n"
        + "            return g[k]\n"
        + "    return ''\n"
        + "def split(v):\n"
        + "    return [x.strip() for x in (v or '').split(';') if x.strip()]\n"
        + "def mime_ok(types):\n"
        + "    base = mime.split('/')[0]\n"
        + "    for t in types:\n"
        + "        if t == mime or t == 'all/all' or (t == 'all/allfiles' and not is_dir):\n"
        + "            return True\n"
        + "        if t.endswith('/*') and t[:-2] == base:\n"
        + "            return True\n"
        + "        if not is_dir and t == 'application/octet-stream':\n"
        + "            return True\n"
        + "        if not is_dir and base == 'text' and t == 'text/plain':\n"
        + "            return True\n"
        + "    return False\n"
        + "apps, seen = {}, set()\n"
        + "for d in data_dirs:\n"
        + "    adir = os.path.join(d, 'applications')\n"
        + "    if not os.path.isdir(adir):\n"
        + "        continue\n"
        + "    for dp, _, files in os.walk(adir):\n"
        + "        for f in files:\n"
        + "            if not f.endswith('.desktop'):\n"
        + "                continue\n"
        + "            did = os.path.relpath(os.path.join(dp, f), adir).replace('/', '-')\n"
        + "            if did in seen:\n"
        + "                continue\n"
        + "            seen.add(did)\n"
        + "            e = parse(os.path.join(dp, f)).get('Desktop Entry', {})\n"
        + "            if e.get('Hidden') == 'true' or e.get('Type', 'Application') != 'Application':\n"
        + "                continue\n"
        + "            if not mime_ok(split(e.get('MimeType'))):\n"
        + "                continue\n"
        + "            if not e.get('Exec'):\n"
        + "                continue\n"
        + "            apps[did] = {'id': did, 'name': loc(e, 'Name') or did, 'icon': e.get('Icon', '')}\n"
        + "order = []\n"
        + "for d in [os.environ.get('XDG_CONFIG_HOME') or os.path.join(home, '.config')] + [os.path.join(x, 'applications') for x in data_dirs]:\n"
        + "    ma = parse(os.path.join(d, 'mimeapps.list'))\n"
        + "    for grp in ('Default Applications', 'Added Associations'):\n"
        + "        for did in split(ma.get(grp, {}).get(mime)):\n"
        + "            if did in apps and did not in order:\n"
        + "                order.append(did)\n"
        + "rest = sorted([k for k in apps if k not in order], key=lambda k: apps[k]['name'].lower())\n"
        + "app_list, names = [], set()\n"
        + "for k in order + rest:\n"
        + "    n = apps[k]['name'].lower()\n"
        + "    if n in names:\n"
        + "        continue\n"
        + "    names.add(n)\n"
        + "    app_list.append(apps[k])\n"
        + "app_list = app_list[:10]\n"
        + "url = 'file://' + urllib.parse.quote(path)\n"
        + "def expand(ex):\n"
        + "    q, qu = shlex.quote(path), shlex.quote(url)\n"
        + "    for a, b in (('%f', q), ('%F', q), ('%u', qu), ('%U', qu), ('%i', ''), ('%c', ''), ('%k', ''), ('%%', '%')):\n"
        + "        ex = ex.replace(a, b)\n"
        + "    return ex\n"
        + "services = []\n"
        + "for d in data_dirs:\n"
        + "    sdir = os.path.join(d, 'kio', 'servicemenus')\n"
        + "    if not os.path.isdir(sdir):\n"
        + "        continue\n"
        + "    for f in sorted(os.listdir(sdir)):\n"
        + "        if not f.endswith('.desktop'):\n"
        + "            continue\n"
        + "        g = parse(os.path.join(sdir, f))\n"
        + "        e = g.get('Desktop Entry', {})\n"
        + "        if not mime_ok(split(e.get('MimeType'))):\n"
        + "            continue\n"
        + "        protos = split(e.get('X-KDE-Protocols'))\n"
        + "        if protos and 'file' not in protos:\n"
        + "            continue\n"
        + "        for act in split(e.get('Actions')):\n"
        + "            a = g.get('Desktop Action ' + act, {})\n"
        + "            if a.get('Exec'):\n"
        + "                services.append({'name': loc(a, 'Name') or act, 'icon': a.get('Icon', ''), 'exec': expand(a['Exec'])})\n"
        + "archive = mime in ('application/zip', 'application/x-tar', 'application/x-compressed-tar', 'application/x-bzip-compressed-tar',\n"
        + "    'application/x-xz-compressed-tar', 'application/x-7z-compressed', 'application/vnd.rar', 'application/x-rar',\n"
        + "    'application/zstd', 'application/x-zstd-compressed-tar', 'application/gzip', 'application/x-xz')\n"
        + "print(json.dumps({'path': path, 'mime': mime, 'isDir': is_dir, 'archive': archive, 'apps': app_list, 'services': services[:12]}, ensure_ascii=False))\n"

    function query(path, callback) {
        pendingPath = path;
        pendingCallback = callback;
        probe.running = false;
        probe.command = ["python3", "-c", probeScript, path];
        probe.running = true;
    }

    Process {
        id: probe
        stdout: StdioCollector {
            onStreamFinished: {
                let info = null;
                try {
                    info = JSON.parse(this.text || "null");
                } catch (e) {
                    info = null;
                }
                const cb = root.pendingCallback;
                root.pendingCallback = null;
                if (cb && info && info.path === root.pendingPath)
                    cb(info);
            }
        }
    }

    function url(path) {
        return "file://" + encodeURI(path);
    }

    function open(path) {
        Launch.openUrl(path);
    }

    function openWith(appId, path) {
        Launch.openWithDesktop(appId, [path]);
    }

    function reveal(path) {
        Launch.exec([
            "gdbus", "call", "--session",
            "--dest", "org.freedesktop.FileManager1",
            "--object-path", "/org/freedesktop/FileManager1",
            "--method", "org.freedesktop.FileManager1.ShowItems",
            "['" + url(path).replace(/'/g, "\\'") + "']", ""
        ], "");
    }

    function terminal(dir) {
        Launch.exec([
            "sh", "-c",
            "T=$(kreadconfig6 --group General --key TerminalApplication 2>/dev/null); "
            + "[ -n \"$T\" ] || T=konsole; exec $T"
        ], dir);
    }

    function copyFile(path) {
        Launch.exec(["wl-copy", "-t", "text/uri-list", url(path) + "\r\n"], "");
    }

    function copyPath(path) {
        Launch.exec(["wl-copy", path], "");
    }

    function compress(path) {
        Launch.exec(["ark", "--add", "--changetofirstpath", "--autofilename", "zip", path], "");
    }

    function extract(path) {
        Launch.exec(["ark", "--batch", "--autodestination", path], "");
    }

    function trash(path) {
        Launch.exec(["kioclient", "move", path, "trash:/"], "");
    }

    function hasDropUrls(drag) {
        if (!drag)
            return false;
        if (drag.hasUrls)
            return true;
        return Array.isArray(drag.formats) && drag.formats.indexOf("text/uri-list") >= 0;
    }

    function extractDropUrls(drop) {
        if (!drop)
            return [];
        if (drop.urls && drop.urls.length > 0) {
            const out = [];
            for (let i = 0; i < drop.urls.length; i++) {
                const u = String(drop.urls[i] || "").trim();
                if (u)
                    out.push(u);
            }
            if (out.length > 0)
                return out;
        }
        let raw = "";
        try {
            raw = drop.getDataAsString ? String(drop.getDataAsString("text/uri-list") || "") : "";
        } catch (e) {
            raw = "";
        }
        if (!raw)
            return [];
        const lines = raw.split(/\r?\n/);
        const list = [];
        for (let i = 0; i < lines.length; i++) {
            const s = lines[i].trim();
            if (s !== "" && !s.startsWith("#"))
                list.push(s);
        }
        return list;
    }

    function moveToFolder(urls, destDir) {
        if (!urls || urls.length === 0 || !destDir)
            return false;
        const clean = [];
        for (let i = 0; i < urls.length; i++) {
            const u = String(urls[i] || "").trim();
            if (u)
                clean.push(u);
        }
        if (clean.length === 0)
            return false;
        Launch.exec(["kioclient", "move"].concat(clean).concat([destDir]), "");
        return true;
    }

    function properties(path) {
        Launch.exec(["kioclient", "openProperties", path], "");
    }

    function runService(cmd, cwd) {
        Launch.exec(["sh", "-c", cmd], cwd || home);
    }

    // Build the PopMenu item list from a probe result.
    function menuFor(info, extra) {
        const isDir = info.isDir;
        const apps = info.apps || [];
        const items = [];
        if (isDir) {
            items.push({ id: "enter", label: "打开", icon: "folder" });
            items.push({ id: "fm", label: "在文件管理器中打开", icon: "external" });
        } else {
            const def = apps.length > 0 ? apps[0] : null;
            items.push({ id: "open", label: def ? "用「" + def.name + "」打开" : "打开", icon: "external",
                         iconSource: def ? iconSrc(def.icon) : "" });
        }
        const others = isDir ? apps : apps.slice(1);
        if (others.length > 0) {
            items.push({
                id: "openwith", label: "打开方式", icon: "apps",
                children: others.map(a => ({ id: "app", appId: a.id, label: a.name, iconSource: iconSrc(a.icon), icon: "box" }))
            });
        }
        if (!isDir)
            items.push({ id: "reveal", label: "在文件管理器中显示", icon: "folder" });
        items.push({ id: "terminal", label: "在终端中打开", icon: "terminal",
                     target: isDir ? info.path : info.path.slice(0, Math.max(1, info.path.lastIndexOf("/"))) });
        items.push({ divider: true });
        items.push({ id: "copy", label: "复制", icon: "archive" });
        items.push({ id: "copypath", label: "复制路径", icon: "code" });
        if (info.archive)
            items.push({ id: "extract", label: "解压到此处", icon: "download" });
        else
            items.push({ id: "compress", label: "压缩为 ZIP", icon: "box" });
        const svc = info.services || [];
        if (svc.length > 0) {
            items.push({ divider: true });
            items.push({
                id: "services", label: "更多操作", icon: "sliders",
                children: svc.map(s => ({ id: "service", exec: s.exec, label: s.name, iconSource: iconSrc(s.icon), icon: "chevronRight" }))
            });
        }
        if (extra && extra.length > 0) {
            items.push({ divider: true });
            for (let i = 0; i < extra.length; i++)
                items.push(extra[i]);
        }
        items.push({ divider: true });
        items.push({ id: "trash", label: "移到废纸篓", icon: "trash", destructive: true });
        items.push({ divider: true });
        items.push({ id: "properties", label: "属性", icon: "info" });
        return items;
    }

    // Runs a menu item for `path`. Returns true when the host popover should close.
    function run(item, path) {
        if (!item)
            return false;
        const dir = path.slice(0, Math.max(1, path.lastIndexOf("/")));
        switch (item.id) {
        case "open": open(path); return true;
        case "fm": open(path); return true;
        case "app": openWith(item.appId, path); return true;
        case "reveal": reveal(path); return true;
        case "terminal": terminal(item.target || dir); return true;
        case "copy": copyFile(path); Config.toast("已复制，可在文件管理器中粘贴"); return false;
        case "copypath": copyPath(path); Config.toast("已复制路径"); return false;
        case "compress": compress(path); return false;
        case "extract": extract(path); return false;
        case "service": runService(item.exec, dir); return true;
        case "trash": trash(path); return false;
        case "properties": properties(path); return true;
        }
        return false;
    }

    function iconSrc(icon) {
        if (!icon)
            return "";
        if (String(icon).startsWith("/"))
            return "file://" + icon;
        return Quickshell.iconPath(icon, true);
    }
}
