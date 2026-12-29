pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string selectionText: ""
    property string inputText: ""
    property string translatedText: ""
    property string targetLang: "auto"  // "auto" | "zh" | "en"
    property string detectedLang: ""
    property string sourceName: ""
    property string lastError: ""
    property bool loading: false
    property bool watchSelection: true
    property bool hasPendingSelection: false

    readonly property string helperPath: {
        const url = Qt.resolvedUrl("../shared/helper/translate-cli.py").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    function setTargetLang(lang) {
        if (lang === "auto" || lang === "zh" || lang === "en")
            root.targetLang = lang;
    }

    function translateText(text) {
        const cleaned = String(text || "").trim();
        if (cleaned === "") {
            root.translatedText = "";
            root.lastError = "";
            return;
        }
        root.inputText = cleaned;
        root.hasPendingSelection = false;
        root.loading = true;
        root.lastError = "";
        if (transProc.running)
            transProc.running = false;
        transProc.command = ["python3", root.helperPath, root.targetLang, cleaned];
        transProc.running = true;
    }

    function translateSelection() {
        if (root.selectionText !== "")
            translateText(root.selectionText);
    }

    function copyResult() {
        if (root.translatedText === "")
            return;
        copyProc.command = ["wl-copy", root.translatedText];
        copyProc.running = false;
        copyProc.running = true;
        Config.toast("已复制译文");
    }

    // Read Wayland Primary Selection directly from `wl-paste --watch` stdin (avoids spawning a second wl-paste per selection).
    readonly property string _primaryWatchPy:
        "import ctypes, os, shutil, signal\n"
        + "exe = shutil.which('wl-paste')\n"
        + "if not exe:\n"
        + "    raise SystemExit(0)\n"
        + "ctypes.CDLL('libc.so.6').prctl(1, signal.SIGTERM)\n"
        + "os.execv(exe, [exe, '--primary', '--watch', 'sh', '-c', 'head -c 1200 2>/dev/null; printf \"\\n__FS_END__\\n\"'])\n"

    Process {
        id: watchProc
        running: root.watchSelection && Config.widgetOn("Translate")
        command: ["python3", "-c", root._primaryWatchPy]
        property string _buf: ""
        property bool _seeded: false
        onRunningChanged: {
            _buf = "";
            _seeded = false;
        }
        stdout: SplitParser {
            onRead: line => {
                if (line === "__FS_END__") {
                    const txt = watchProc._buf.trim();
                    watchProc._buf = "";
                    // Absorb the pre-existing Primary Selection snapshot emitted immediately when
                    // `wl-paste --primary --watch` starts so shell startup/upgrade never pops a stale pill.
                    if (!watchProc._seeded) {
                        watchProc._seeded = true;
                        if (txt.length >= 2)
                            root.selectionText = txt;
                        return;
                    }
                    if (txt.length >= 2 && txt !== root.selectionText) {
                        root.selectionText = txt;
                        root.hasPendingSelection = true;
                    }
                } else {
                    watchProc._buf += (watchProc._buf === "" ? "" : "\n") + line;
                }
            }
        }
    }

    Process {
        id: transProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const data = JSON.parse(this.text || "{}");
                    if (data && data.ok) {
                        root.translatedText = String(data.text || "");
                        root.detectedLang = String(data.detected || "");
                        root.sourceName = String(data.source || "");
                        root.lastError = "";
                    } else {
                        root.lastError = String((data && data.error) || "翻译失败");
                    }
                } catch (e) {
                    root.lastError = "解析译文失败";
                }
            }
        }
        onExited: code => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Process {
        id: copyProc
    }
}
