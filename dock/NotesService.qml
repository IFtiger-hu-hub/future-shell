pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var items: []
    property bool loading: false
    property string lastError: ""

    readonly property string helperPath: {
        const url = Qt.resolvedUrl("../shared/helper/notes-store.py").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    readonly property var pinnedItem: {
        const list = root.items || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].pinned)
                return list[i];
        }
        return null;
    }

    readonly property int pendingTodoCount: {
        const list = root.items || [];
        let c = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].kind === "todo" && !list[i].done)
                c++;
        }
        return c;
    }

    readonly property int totalCount: (root.items || []).length

    readonly property int doneTodoCount: {
        const list = root.items || [];
        let c = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].kind === "todo" && list[i].done)
                c++;
        }
        return c;
    }

    function _run(args) {
        if (storeProc.running) {
            queueTimer.pendingQueue.push(args);
            queueTimer.restart();
            return;
        }
        root.loading = true;
        storeProc.command = ["python3", root.helperPath].concat(args);
        storeProc.running = true;
    }

    function reload() { _run(["list"]); }
    function add(kind, text) {
        const t = String(text || "").trim();
        if (t !== "")
            _run(["add", kind === "note" ? "note" : "todo", t]);
    }
    function toggle(id) { _run(["toggle", String(id)]); }
    function pin(id) { _run(["pin", String(id)]); }
    function update(id, text) {
        const t = String(text || "").trim();
        if (t !== "")
            _run(["update", String(id), t]);
    }
    function remove(id) { _run(["delete", String(id)]); }
    function clearDone() { _run(["clear_done"]); }

    Timer {
        id: queueTimer
        property var pendingQueue: []
        interval: 40
        repeat: false
        onTriggered: {
            if (storeProc.running) {
                restart();
                return;
            }
            if (pendingQueue.length > 0) {
                const next = pendingQueue.shift();
                root._run(next);
                if (pendingQueue.length > 0)
                    restart();
            }
        }
    }

    Process {
        id: storeProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const data = JSON.parse(this.text || "{}");
                    if (data && data.ok && Array.isArray(data.items)) {
                        root.items = data.items;
                        root.lastError = "";
                    } else {
                        root.lastError = String((data && data.error) || "读取失败");
                    }
                } catch (e) {
                    root.lastError = "解析失败";
                }
            }
        }
        onExited: code => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Component.onCompleted: reload()
}
