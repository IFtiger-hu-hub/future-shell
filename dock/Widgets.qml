pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// widgets/*.qml are modular dock cells (default 2x1: 2 * iconSize + 1 * iconSpacing).
// A file is discovered when it starts with `// widget: 名称` (and optional `// span: 2`,
// `// minSpan: 1`, `// priority: 50`, `// popup: FooPopup.qml`, `// desc: ...`).
Singleton {
    id: root

    property var available: [
        { id: "Clock",         title: "时间",     defaultSpan: 2, minSpan: 1, priority: 90, popup: "ClockPopup.qml",     desc: "实时时钟 · 世界时间 · 倒计时与秒表" },
        { id: "Weather",       title: "天气",     defaultSpan: 2, minSpan: 1, priority: 60, popup: "WeatherPopup.qml",   desc: "实时天气 · 逐时与 7 日预报 · 城市搜索" },
        { id: "Calendar",      title: "日历",     defaultSpan: 2, minSpan: 1, priority: 50, popup: "CalendarPopup.qml",  desc: "公历与农历节气 · 交互式月历面板" },
        { id: "Media",         title: "媒体播放", defaultSpan: 2, minSpan: 1, priority: 80, popup: "",                   desc: "M3 波浪音乐胶囊 · MPRIS 播放控制" },
        { id: "Battery",       title: "分段电量", defaultSpan: 2, minSpan: 1, priority: 75, popup: "",                   desc: "M3 分段胶囊电量条 · 充电状态" },
        { id: "SystemMonitor", title: "系统监控", defaultSpan: 2, minSpan: 1, priority: 55, popup: "",                   desc: "CPU 负载 · 温度 · 内存实时监测" },
        { id: "QuickToggles",  title: "快捷开关", defaultSpan: 2, minSpan: 1, priority: 65, popup: "",                   desc: "深色模式 · 勿扰 · 护眼夜览一键切换" },
        { id: "Water",         title: "喝水打卡", defaultSpan: 2, minSpan: 1, priority: 48, popup: "",                   desc: "点击 +250 ml · 与桌面喝水卡实时同步" },
        { id: "Focus",         title: "番茄专注", defaultSpan: 2, minSpan: 1, priority: 68, popup: "ClockPopup.qml",     desc: "波浪倒计时进度 · 联动时钟专注模式" },
        { id: "Stocks",        title: "盯盘",     defaultSpan: 2, minSpan: 1, priority: 45, popup: "StocksPopup.qml",    desc: "A股/港股/美股混合自选 · 低调模式 · 腾讯/新浪双源回退" },
        { id: "Notes",         title: "随手记",   defaultSpan: 2, minSpan: 1, priority: 70, popup: "NotesPopup.qml",     desc: "便签与待办合一 · 置顶到胶囊 · SQLite 本地保存" },
        { id: "Translate",     title: "翻译",     defaultSpan: 1, minSpan: 1, priority: 40, popup: "TranslatePopup.qml", desc: "划词取词监听（不污染剪贴板）· 点击才发请求翻译" }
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

    function minSpanFor(id) {
        const m = metaFor(id);
        const def = defaultSpanFor(id);
        const raw = (m && m.minSpan >= 1 && m.minSpan <= 3) ? m.minSpan : 1;
        return Math.min(def, raw);
    }

    function priorityFor(id) {
        const m = metaFor(id);
        return (m && typeof m.priority === "number" && isFinite(m.priority)) ? m.priority : 50;
    }

    function sourceFor(id) {
        return Qt.resolvedUrl("widgets/" + id + ".qml");
    }

    function titleFor(id) {
        const m = metaFor(id);
        return m ? m.title : id;
    }

    function popupFor(id) {
        const m = metaFor(id);
        return (m && m.popup) ? String(m.popup).trim() : "";
    }

    function popupSourceFor(id) {
        const p = popupFor(id);
        if (p === "")
            return "";
        return Qt.resolvedUrl(p);
    }

    function hasPopupFor(id) {
        return popupFor(id) !== "";
    }

    // Width-budget auto-degradation: when enabled widgets exceed `budgetUnits`,
    // step lower-priority widgets down toward their `minSpan` (preserving higher-priority ones).
    function resolveSpanMap(ids, budgetUnits) {
        const list = Array.isArray(ids) ? ids : [];
        const map = {};
        const items = [];
        let total = 0;
        for (let i = 0; i < list.length; i++) {
            const wid = list[i];
            const wanted = Config.widgetSpanFor(wid, defaultSpanFor(wid));
            const minS = Math.min(wanted, minSpanFor(wid));
            map[wid] = wanted;
            total += wanted;
            items.push({ id: wid, index: i, priority: priorityFor(wid), minSpan: minS });
        }
        if (typeof budgetUnits !== "number" || !isFinite(budgetUnits) || budgetUnits <= 0 || total <= budgetUnits)
            return map;
        // Lowest priority first; break ties by collapsing later items first.
        items.sort((a, b) => (a.priority !== b.priority) ? (a.priority - b.priority) : (b.index - a.index));
        let guard = 0;
        while (total > budgetUnits && guard < 32) {
            let shrunk = false;
            for (let i = 0; i < items.length && total > budgetUnits; i++) {
                const it = items[i];
                if (map[it.id] > it.minSpan) {
                    map[it.id] -= 1;
                    total -= 1;
                    shrunk = true;
                }
            }
            if (!shrunk)
                break;
            guard++;
        }
        return map;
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
        + "    min_span = 1\n"
        + "    priority = 50\n"
        + "    popup = ''\n"
        + "    desc = ''\n"
        + "    path = os.path.join(d, name)\n"
        + "    try:\n"
        + "        with open(path, encoding='utf-8') as fh:\n"
        + "            for i, line in enumerate(fh):\n"
        + "                if i > 24:\n"
        + "                    break\n"
        + "                s = line.strip()\n"
        + "                if s.startswith('// widget:'):\n"
        + "                    title = s.split(':', 1)[1].strip() or title\n"
        + "                elif s.startswith('// span:'):\n"
        + "                    try:\n"
        + "                        span = max(1, min(3, int(s.split(':', 1)[1].strip())))\n"
        + "                    except Exception:\n"
        + "                        pass\n"
        + "                elif s.startswith('// minSpan:'):\n"
        + "                    try:\n"
        + "                        min_span = max(1, min(3, int(s.split(':', 1)[1].strip())))\n"
        + "                    except Exception:\n"
        + "                        pass\n"
        + "                elif s.startswith('// priority:'):\n"
        + "                    try:\n"
        + "                        priority = int(s.split(':', 1)[1].strip())\n"
        + "                    except Exception:\n"
        + "                        pass\n"
        + "                elif s.startswith('// popup:'):\n"
        + "                    popup = s.split(':', 1)[1].strip()\n"
        + "                elif s.startswith('// desc:'):\n"
        + "                    desc = s.split(':', 1)[1].strip()\n"
        + "    except OSError:\n"
        + "        continue\n"
        + "    print(f'{wid}\\t{title}\\t{span}\\t{min_span}\\t{priority}\\t{popup}\\t{desc}')\n"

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
                    const minSpan = Math.max(1, Math.min(span, parseInt(parts[3] || "1", 10) || 1));
                    const parsedPrio = parseInt(parts[4] || "50", 10);
                    const priority = isNaN(parsedPrio) ? 50 : parsedPrio;
                    const popup = (parts[5] || "").trim();
                    const desc = (parts[6] || "").trim();
                    if (id !== "")
                        rows.push({ id: id, title: title || id, defaultSpan: span, minSpan: minSpan, priority: priority, popup: popup, desc: desc });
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

    // Only spawn inotifywait for live hot-reload when running from a writable dev checkout (not read-only /usr/share)
    Process {
        id: dirWatch
        running: !root.dir.startsWith("/usr/")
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
