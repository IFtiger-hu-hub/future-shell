pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property int count: 0
    readonly property bool isEmpty: count <= 0
    property bool busy: false

    function refresh() {
        lister.running = false;
        lister.running = true;
    }

    function open() {
        Launch.openUrl("trash:/");
    }

    function emptyTrash() {
        if (root.busy)
            return;
        root.busy = true;
        emptier.running = true;
    }

    function trashUrls(urls) {
        if (!urls || urls.length === 0)
            return;
        const args = ["move"];
        for (let i = 0; i < urls.length; i++) {
            const u = String(urls[i] || "").trim();
            if (u)
                args.push(u);
        }
        if (args.length <= 1)
            return;
        args.push("trash:/");
        trasher.command = ["kioclient"].concat(args);
        trasher.running = true;
    }

    Process {
        id: lister
        command: ["kioclient", "ls", "trash:/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n").filter(l => l !== "" && l !== "." && l !== "..");
                root.count = lines.length;
            }
        }
    }


    Process {
        id: emptier
        command: ["sh", "-c", "if command -v ktrash6 >/dev/null 2>&1; then exec ktrash6 --empty; else exec gio trash --empty; fi"]
        onExited: code => {
            root.busy = false;
            if (code !== 0)
                console.warn("future-dock: empty trash failed", code);
            root.refresh();
        }
    }

    Process {
        id: trasher
        onExited: code => {
            if (code !== 0)
                console.warn("future-dock: move to trash failed", code);
            root.refresh();
        }
    }

    // Live updates: watch the XDG trash directory instead of waiting for the
    // slow fallback poll. Falls back silently when inotifywait is missing.
    readonly property string trashDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/Trash/files"
    readonly property string watchScript:
        "import ctypes, os, shutil, signal, sys\n"
        + "exe = shutil.which('inotifywait')\n"
        + "if not exe:\n"
        + "    raise SystemExit(0)\n"
        + "os.makedirs(sys.argv[1], exist_ok=True)\n"
        + "ctypes.CDLL('libc.so.6').prctl(1, signal.SIGTERM)\n"
        + "os.execv(exe, [exe, '-m', '-q', '-e', 'create,delete,moved_to,moved_from', sys.argv[1]])\n"

    Process {
        id: watcher
        running: true
        command: ["python3", "-c", root.watchScript, root.trashDir]
        stdout: SplitParser {
            onRead: refreshDebounce.restart()
        }
    }

    Component.onDestruction: watcher.running = false

    Timer {
        id: refreshDebounce
        interval: 300
        onTriggered: root.refresh()
    }

    Timer {
        interval: 120000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Component.onCompleted: root.refresh()
}
