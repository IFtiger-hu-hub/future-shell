pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../shared"

// Listens to com.canonical.Unity.LauncherEntry Update signals on the session
// D-Bus so apps like Telegram, Discord, Chrome, or Dolphin can show unread
// badges and transfer progress bars.
Singleton {
    id: root

    property var entries: ({})
    property int revision: 0

    property bool inMsg: false
    property bool inArray: false
    property string appUri: ""
    property string curKey: ""
    property var pendingProps: ({})

    readonly property string pdeathExec:
        "import ctypes, os, signal, sys\n"
        + "ctypes.CDLL('libc.so.6').prctl(1, signal.SIGTERM)\n"
        + "os.execvp(sys.argv[1], sys.argv[1:])\n"

    function parseLine(raw) {
        const line = String(raw || "");
        if (line.indexOf("interface=com.canonical.Unity.LauncherEntry") >= 0 && line.indexOf("member=Update") >= 0) {
            root.inMsg = true;
            root.inArray = false;
            root.appUri = "";
            root.curKey = "";
            root.pendingProps = ({});
            return;
        }
        if (!root.inMsg)
            return;
        if (!root.inArray) {
            const sm = line.match(/^\s*string\s+"([^"]*)"/);
            if (sm && root.appUri === "") {
                root.appUri = sm[1];
                return;
            }
            if (/^\s*array\s*\[/.test(line))
                root.inArray = true;
            return;
        }
        if (/^\s*\]/.test(line)) {
            root.applyUpdate(root.appUri, root.pendingProps);
            root.inMsg = false;
            root.inArray = false;
            root.appUri = "";
            root.curKey = "";
            root.pendingProps = ({});
            return;
        }
        const km = line.match(/^\s*string\s+"([^"]*)"/);
        if (km) {
            root.curKey = km[1];
            return;
        }
        if (root.curKey !== "") {
            const vm = line.match(/^\s*variant\s+(\S+)\s+(.+)$/);
            if (vm) {
                const vtype = vm[1];
                const vraw = vm[2].trim();
                if (vtype === "boolean")
                    root.pendingProps[root.curKey] = (vraw === "true");
                else if (vtype === "int64" || vtype === "int32" || vtype === "uint32" || vtype === "uint64" || vtype === "double")
                    root.pendingProps[root.curKey] = Number(vraw);
                root.curKey = "";
            }
        }
    }

    function applyUpdate(uri, props) {
        const clean = Tasks.key(String(uri || "").replace(/^application:\/\//i, ""));
        if (!clean || !props)
            return;
        const prev = root.entries[clean] || ({
            count: 0,
            countVisible: false,
            progress: 0,
            progressVisible: false,
            urgent: false
        });
        const merged = {
            count: props.hasOwnProperty("count") ? Number(props["count"]) : prev.count,
            countVisible: props.hasOwnProperty("count-visible") ? !!props["count-visible"] : prev.countVisible,
            progress: props.hasOwnProperty("progress") ? Number(props["progress"]) : prev.progress,
            progressVisible: props.hasOwnProperty("progress-visible") ? !!props["progress-visible"] : prev.progressVisible,
            urgent: props.hasOwnProperty("urgent") ? !!props["urgent"] : prev.urgent
        };
        const next = Object.assign({}, root.entries);
        next[clean] = merged;
        root.entries = next;
        root.revision++;
    }

    function countFor(id) {
        const rec = root.entries[Tasks.key(id)];
        return (rec && rec.countVisible && rec.count > 0) ? Math.round(rec.count) : 0;
    }

    function progressFor(id) {
        const rec = root.entries[Tasks.key(id)];
        return (rec && rec.progressVisible) ? Math.max(0, Math.min(1, rec.progress)) : -1;
    }

    function urgentFor(id) {
        const rec = root.entries[Tasks.key(id)];
        return !!(rec && rec.urgent);
    }

    // Primary zero-process path: native D-Bus signal forwarded by resident shell-helper.py
    Connections {
        target: ShellBridge
        function onLauncherBadgeReceived(uri, props) {
            root.applyUpdate(uri, props);
        }
    }

    // Fallback dbus-monitor process only when resident shell-helper is unavailable
    Process {
        id: monitor
        running: !ShellBridge.helperReady
        command: [
            "python3", "-c", root.pdeathExec,
            "dbus-monitor", "--session",
            "type='signal',interface='com.canonical.Unity.LauncherEntry',member='Update'"
        ]
        stdout: SplitParser {
            onRead: line => root.parseLine(line)
        }
    }

    Component.onDestruction: monitor.running = false
}
