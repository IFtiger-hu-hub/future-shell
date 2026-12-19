pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// widgets/*.qml are modular dock cells (default 2x1: 2 * iconSize + 1 * iconSpacing).
// A file is discovered when it starts with `// widget: 名称` (and optional `// span: 2`, `// desc: ...`).
Singleton {
    id: root

    property var available: [
        { id: "Clock",    title: "时间", defaultSpan: 2, desc: "实时时钟 · 世界时间 · 倒计时与秒表" },
        { id: "Weather",  title: "天气", defaultSpan: 2, desc: "实时天气 · 逐时与 7 日预报 · 城市搜索" },
        { id: "Calendar", title: "日历", defaultSpan: 2, desc: "公历与农历节气 · 交互式月历面板" }
    ]

    readonly property string dir: {
        const url = Qt.resolvedUrl("widgets").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    readonly property var orderedAvailable: {
        Config.widgetOrder;
        const list = Array.isArray(root.available) ? root.available.slice() : [];
        const ord = Array.isArray(Config.widgetOrder) ? Config.widgetOrder : ["Clock", "Weather", "Calendar"];
        list.sort((a, b) => {
            const ia = ord.indexOf(a.id);
            const ib = ord.indexOf(b.id);
            if (ia >= 0 && ib >= 0) return ia - ib;
            if (ia >= 0) return -1;
            if (ib >= 0) return 1;
            return String(a.id).localeCompare(String(b.id));
        });
        return list;
    }

    readonly property var enabledIds: {
        Config.widgets;
        Config.widgetOrder;
        const out = [];
        for (const widget of root.orderedAvailable) {
            if (Config.widgetOn(widget.id))
                out.push(widget.id);
        }
        return out;
    }

    readonly property int totalEnabledUnits: {
        Config.widgets;
        Config.widgetSpans;
        let sum = 0;
        for (const widget of root.orderedAvailable) {
            if (Config.widgetOn(widget.id))
                sum += Config.widgetSpanFor(widget.id, widget.defaultSpan || 2);
        }
        return sum;
    }

    function metaFor(id) {
        for (const widget of root.available) {
            if (widget.id === id)
                return widget;
        }
        return null;
    }

    function defaultSpanFor(id) {
        const m = metaFor(id);
        return (m && m.defaultSpan >= 1 && m.defaultSpan <= 3) ? m.defaultSpan : 2;
    }

    function sourceFor(id) {
        return Qt.resolvedUrl("widgets/" + id + ".qml");
    }

    function titleFor(id) {
        const m = metaFor(id);
        return m ? m.title : id;
    }

    function hasPopupFor(id) {
        return id === "Clock" || id === "Weather" || id === "Calendar";
    }

    readonly property string scanner:
        "import os, sys\n"
        + "d = sys.argv[1]\n"
        + "if not os.path.isdir(d):\n"
        + "    raise SystemExit(0)\n"
        + "for name in sorted(os.listdir(d)):\n"
        + "    if not name.endswith('.qml') or name.startswith('.'):\n"
        + "        continue\n"
        + "    wid = name[:-4]\n"
        + "    title = wid\n"
        + "    span = 2\n"
        + "    desc = ''\n"
        + "    path = os.path.join(d, name)\n"
        + "    try:\n"
        + "        with open(path, encoding='utf-8') as fh:\n"
        + "            for i, line in enumerate(fh):\n"
        + "                if i > 18:\n"
        + "                    break\n"
        + "                s = line.strip()\n"
        + "                if s.startswith('// widget:'):\n"
        + "                    title = s.split(':', 1)[1].strip() or title\n"
        + "                elif s.startswith('// span:'):\n"
        + "                    try:\n"
        + "                        span = max(1, min(3, int(s.split(':', 1)[1].strip())))\n"
        + "                    except Exception:\n"
        + "                        pass\n"
        + "                elif s.startswith('// desc:'):\n"
        + "                    desc = s.split(':', 1)[1].strip()\n"
        + "    except OSError:\n"
        + "        continue\n"
        + "    print(f'{wid}\\t{title}\\t{span}\\t{desc}')\n"

    function rescan() {
        scan.running = false;
        scan.running = true;
    }

    Process {
        id: scan
        running: true
        command: ["python3", "-c", root.scanner, root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = [];
                for (const line of this.text.split("\n")) {
                    if (line.trim() === "")
                        continue;
                    const parts = line.split("\t");
                    const id = (parts[0] || "").trim();
                    const title = (parts[1] || id).trim();
                    const span = Math.max(1, Math.min(3, parseInt(parts[2] || "2", 10) || 2));
                    const desc = (parts[3] || "").trim();
                    if (id !== "")
                        rows.push({ id: id, title: title || id, defaultSpan: span, desc: desc });
                }
                if (rows.length > 0)
                    root.available = rows;
            }
        }
    }

    readonly property string pdeathWatch:
        "import ctypes, os, shutil, signal, sys\n"
        + "exe = shutil.which('inotifywait')\n"
        + "if not exe:\n"
        + "    raise SystemExit(0)\n"
        + "ctypes.CDLL('libc.so.6').prctl(1, signal.SIGTERM)\n"
        + "os.execv(exe, [exe, '-m', '-e', 'create,delete,move,close_write', sys.argv[1]])\n"

    Process {
        id: dirWatch
        running: true
        command: ["python3", "-c", root.pdeathWatch, root.dir]
        stdout: SplitParser {
            onRead: rescanTimer.restart()
        }
    }

    Component.onDestruction: dirWatch.running = false

    Timer {
        id: rescanTimer
        interval: 250
        onTriggered: root.rescan()
    }
}
