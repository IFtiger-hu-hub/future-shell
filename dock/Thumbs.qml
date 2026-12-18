pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Window pictures come from KWin's ScreenShot2 interface encoded directly as
// in-memory PNG data URIs (zero disk I/O). Minimized windows often have no
// pixels; the preview then falls back to the app icon.
Singleton {
    id: root

    property var shots: ({})
    property int revision: 0
    property var queue: []
    property string activeHandle: ""
    property string activeDataUrl: ""
    property bool recorded: false

    readonly property string legacyDir: Quickshell.statePath("thumbs")
    readonly property string script: {
        const url = Qt.resolvedUrl("../shared/helper/capture-window.py").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    function pathFor(handle) {
        const shot = root.shots[handle];
        return (shot && shot.ok && shot.dataUrl) ? shot.dataUrl : "";
    }

    function clear() {
        idleClear.stop();
        if (Object.keys(root.shots).length === 0)
            return;
        root.shots = ({});
        root.revision++;
        Qt.callLater(gc);
    }

    function scheduleClear() {
        idleClear.restart();
    }

    function cancelClear() {
        idleClear.stop();
    }

    function invalidate(handle) {
        const id = String(handle || "");
        if (id === "" || id === "undefined")
            return;
        const cur = root.shots[id];
        if (!cur)
            return;
        const next = Object.assign({}, root.shots);
        next[id] = Object.assign({}, cur, { stamp: 0 });
        root.shots = next;
    }

    function request(handle) {
        idleClear.stop();
        const id = String(handle || "");
        if (id === "" || id === "undefined")
            return;
        const shot = root.shots[id];
        if (shot && Date.now() - shot.stamp < 1800)
            return;
        if (root.activeHandle === id || root.queue.indexOf(id) >= 0)
            return;
        const next = root.queue.slice();
        next.push(id);
        root.queue = next;
        root.pump();
    }

    function pump() {
        if (grab.running || root.queue.length === 0)
            return;
        const handle = root.queue[0];
        root.queue = root.queue.slice(1);
        root.activeHandle = handle;
        root.activeDataUrl = "";
        root.recorded = false;
        grab.command = ["python3", root.script, handle, "-"];
        grab.running = true;
    }

    function finish(ok, dataUrl) {
        if (root.recorded || root.activeHandle === "")
            return;
        root.recorded = true;
        const next = Object.assign({}, root.shots);
        next[root.activeHandle] = {
            ok: ok && !!dataUrl,
            dataUrl: (ok && dataUrl) ? dataUrl : "",
            stamp: Date.now()
        };
        const keys = Object.keys(next);
        if (keys.length > 12) {
            keys.sort((a, b) => next[a].stamp - next[b].stamp);
            for (let i = 0; i < keys.length - 12; i++)
                delete next[keys[i]];
        }
        root.shots = next;
        root.revision++;
        root.activeHandle = "";
        root.activeDataUrl = "";
        Qt.callLater(root.pump);
    }

    Process {
        running: true
        command: ["rm", "-rf", root.legacyDir]
    }

    Timer {
        id: idleClear
        interval: 10000
        onTriggered: root.clear()
    }

    Process {
        id: grab
        stdout: StdioCollector { id: grabOut }
        onExited: code => {
            let ok = false;
            let dataUrl = "";
            if (code === 0) {
                try {
                    const parsed = JSON.parse(grabOut.text || "{}");
                    ok = !!(parsed && parsed.ok);
                    dataUrl = (parsed && parsed.dataUrl) ? String(parsed.dataUrl) : "";
                } catch (e) {
                    ok = false;
                }
            } else {
                console.warn("future-dock: window capture failed", code, grabOut.text);
            }
            root.finish(ok, dataUrl);
        }
    }
}
