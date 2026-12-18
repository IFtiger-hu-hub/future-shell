pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Recent files for a desktop id. KDE keeps the useful list in the activity
// score cache; recently-used.xbel fills in apps that only write the XBEL file.
Singleton {
    id: root

    property var records: []
    property int revision: 0
    property double loadedAt: 0

    readonly property string home: Quickshell.env("HOME")
    readonly property string xbelPath: home + "/.local/share/recently-used.xbel"
    readonly property string dbPath: home + "/.local/share/kactivitymanagerd/resources/database"

    readonly property string python:
        "import json, os, sqlite3, re\n"
        + "from urllib.parse import unquote, urlparse\n"
        + "home, xbel, db = sys_args\n"
        + "rows, seen = [], set()\n"
        + "def title_of(url):\n"
        + "    if url.startswith('file://'):\n"
        + "        path = unquote(url[7:])\n"
        + "        return os.path.basename(path.rstrip('/')) or path\n"
        + "    if url.startswith('/'):\n"
        + "        return os.path.basename(url.rstrip('/')) or url\n"
        + "    parsed = urlparse(url)\n"
        + "    if parsed.scheme:\n"
        + "        name = os.path.basename(unquote(parsed.path.rstrip('/')))\n"
        + "        return name or parsed.netloc or url\n"
        + "    return url\n"
        + "def as_url(res):\n"
        + "    if '://' in res or res.startswith('file:'):\n"
        + "        return res\n"
        + "    if res.startswith('/'):\n"
        + "        return 'file://' + res\n"
        + "    return res\n"
        + "def push(agent, url, title):\n"
        + "    if not agent or not url:\n"
        + "        return\n"
        + "    if url.startswith(('applications:', 'kcm:', 'preferred:', 'trash:')):\n"
        + "        return\n"
        + "    key = (agent.lower(), url)\n"
        + "    if key in seen:\n"
        + "        return\n"
        + "    seen.add(key)\n"
        + "    if title and '/' in title:\n"
        + "        title = os.path.basename(title.rstrip('/')) or title\n"
        + "    rows.append({'a': agent, 'u': url, 't': title or title_of(url)})\n"
        + "if os.path.exists(db):\n"
        + "    con = sqlite3.connect('file:' + db + '?mode=ro', uri=True)\n"
        + "    q = 'SELECT initiatingAgent, targettedResource FROM ResourceScoreCache ORDER BY lastUpdate DESC LIMIT 500'\n"
        + "    for agent, res in con.execute(q):\n"
        + "        push(agent, as_url(res), '')\n"
        + "if os.path.exists(xbel):\n"
        + "    text = open(xbel, encoding='utf-8', errors='replace').read()\n"
        + "    for href, body in re.findall(r'<bookmark href=\"([^\"]+)\"[^>]*>(.*?)</bookmark>', text, re.S):\n"
        + "        for name in re.findall(r'bookmark:application name=\"([^\"]+)\"', body):\n"
        + "            push(name, href, '')\n"
        + "print(json.dumps(rows, ensure_ascii=False))\n"

    function touch() {
        if (scan.running)
            return;
        if (records.length > 0 && Date.now() - loadedAt < 10000)
            return;
        scan.running = true;
    }

    function norm(value) {
        let s = String(value ?? "").trim().toLowerCase();
        if (s.endsWith(".desktop"))
            s = s.slice(0, -8);
        const slash = Math.max(s.lastIndexOf("/"), s.lastIndexOf("\\"));
        if (slash >= 0)
            s = s.slice(slash + 1);
        return s;
    }

    function forApp(id) {
        root.revision;
        const entry = Favorites.lookup(id) || Tasks.resolveEntry(id);
        const keys = ({});
        const add = value => {
            const name = root.norm(value);
            if (!name)
                return;
            keys[name] = true;
            const dot = name.lastIndexOf(".");
            if (dot > 0 && dot < name.length - 1)
                keys[name.slice(dot + 1)] = true;
        };
        add(id);
        if (entry) {
            add(entry.id);
            add(entry.name);
            let cmd = "";
            try {
                cmd = entry.command;
            } catch (e) {
                cmd = "";
            }
            if (Array.isArray(cmd) && cmd.length > 0)
                add(cmd[0]);
            else if (typeof cmd === "string")
                add(cmd.split(" ")[0]);
        }
        const out = [];
        const seen = ({});
        const rows = root.records || [];
        for (let i = 0; i < rows.length && out.length < 8; i++) {
            const row = rows[i];
            if (!row || !root.matches(row.a, keys))
                continue;
            const url = row.u || "";
            if (!url || seen[url])
                continue;
            seen[url] = true;
            out.push({ url: url, title: row.t || url });
        }
        return out;
    }

    function matches(agent, keys) {
        const name = root.norm(agent);
        if (!name || keys[name])
            return !!name && !!keys[name];
        for (const key in keys) {
            if (!key || key.length < 3)
                continue;
            if (name === key || name.endsWith("." + key) || name.endsWith("-" + key))
                return true;
        }
        return false;
    }

    function open(appId, url) {
        let target = String(url || "");
        if (target.startsWith("file://")) {
            try {
                target = decodeURIComponent(target.slice("file://".length));
            } catch (e) {
                target = target.slice("file://".length);
            }
        }
        const entry = Favorites.lookup(appId) || Tasks.resolveEntry(appId);
        if (entry && entry.id && DesktopEntries.byId(entry.id)) {
            Launch.openWithDesktop(entry.id, [target]);
            return;
        }
        Launch.openUrl(String(url || target));
    }

    Process {
        id: scan
        command: ["python3", "-c", "import sys\nsys_args = sys.argv[1:]\n" + root.python, root.home, root.xbelPath, root.dbPath]
        onExited: code => {
            if (code !== 0)
                console.warn("future-dock: recents query failed", code);
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(this.text || "[]");
                    if (Array.isArray(parsed)) {
                        root.records = parsed;
                        root.revision++;
                        root.loadedAt = Date.now();
                    }
                } catch (e) {
                    console.warn("future-dock: recents parse failed:", e);
                }
            }
        }
    }

    FileView {
        path: root.xbelPath
        watchChanges: true
        printErrors: false
        onFileChanged: root.loadedAt = 0
    }
}
