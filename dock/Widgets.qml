pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// widgets/*.qml are optional dock cells. A file is picked up when it starts
// with a `// widget: 名字` line. Each one is an Item; implicitWidth is the
// cell width. Enable it from the settings panel.
Singleton {
    id: root

    property var available: []

    readonly property string dir: {
        const url = Qt.resolvedUrl("widgets").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    readonly property var enabledIds: {
        Config.widgets;
        const out = [];
        for (const widget of root.available) {
            if (Config.widgetOn(widget.id))
                out.push(widget.id);
        }
        return out;
    }

    function sourceFor(id) {
        return Qt.resolvedUrl("widgets/" + id + ".qml");
    }

    function titleFor(id) {
        for (const widget of root.available) {
            if (widget.id === id)
                return widget.title;
        }
        return id;
    }

    readonly property string scanner:
        "import os, sys\n"
        + "d = sys.argv[1]\n"
        + "if not os.path.isdir(d):\n"
        + "    raise SystemExit(0)\n"
        + "for name in sorted(os.listdir(d)):\n"
        + "    if not name.endswith('.qml') or name.startswith('.'):\n"
        + "        continue\n"
        + "    title = name[:-4]\n"
        + "    path = os.path.join(d, name)\n"
        + "    try:\n"
        + "        fh = open(path, encoding='utf-8')\n"
        + "    except OSError:\n"
        + "        continue\n"
        + "    with fh:\n"
        + "        for i, line in enumerate(fh):\n"
        + "            if i > 16:\n"
        + "                break\n"
        + "            s = line.strip()\n"
        + "            if s.startswith('// widget:'):\n"
        + "                title = s.split(':', 1)[1].strip() or title\n"
        + "                break\n"
        + "    print(name[:-4] + '\\t' + title)\n"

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
                    const tab = line.indexOf("\t");
                    const id = tab < 0 ? line.trim() : line.slice(0, tab).trim();
                    const title = tab < 0 ? id : line.slice(tab + 1).trim();
                    if (id !== "")
                        rows.push({ id: id, title: title || id });
                }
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
