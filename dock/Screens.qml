pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property string primaryName: ""
    property var outputUuids: ({})
    property bool probeReady: false

    readonly property int screenCount: Quickshell.screens.length
    onScreenCountChanged: probeTimer.restart()

    readonly property string geometrySignature: {
        const list = Quickshell.screens;
        const parts = [];
        for (let i = 0; i < list.length; i++) {
            const s = list[i];
            if (!s)
                continue;
            parts.push([s.name || "", s.x, s.y, s.width, s.height, s.model || "", s.serialNumber || ""].join(","));
        }
        return parts.join(";");
    }
    onGeometrySignatureChanged: probeTimer.restart()

    readonly property var screenNames: {
        const out = [];
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name)
                out.push(list[i].name);
        }
        return out;
    }

    function screenByName(screenName) {
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === screenName)
                return list[i];
        }
        return null;
    }

    function rawDisplayId(s) {
        if (!s)
            return "";
        const name = String(s.name || "");
        const uuids = root.outputUuids || ({});
        if (name && uuids[name])
            return String(uuids[name]);
        const model = String(s.model || "").trim();
        const serial = String(s.serialNumber || "").trim();
        const hw = [model, serial].filter(v => v !== "").join("|");
        return hw !== "" ? hw : name;
    }

    function displayIdFor(screenName) {
        if (!screenName)
            return "";
        const list = Quickshell.screens;
        const target = root.screenByName(screenName);
        if (!target)
            return screenName;
        const base = root.rawDisplayId(target);
        if (!base)
            return screenName;
        let dup = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && root.rawDisplayId(list[i]) === base)
                dup++;
        }
        return dup > 1 ? (base + "@" + screenName) : base;
    }

    function displayLabelFor(screenName) {
        const s = root.screenByName(screenName);
        if (!s)
            return screenName;
        const model = String(s.model || "").trim();
        if (model !== "" && model.toLowerCase().indexOf(String(screenName).toLowerCase()) < 0 && model.length <= 24)
            return screenName + " · " + model;
        return screenName;
    }

    readonly property string arrangement: {
        const list = Quickshell.screens;
        if (list.length <= 1)
            return "single";
        let hasH = false;
        let hasV = false;
        for (let i = 0; i < list.length; i++) {
            for (let j = i + 1; j < list.length; j++) {
                const a = list[i];
                const b = list[j];
                if (!a || !b)
                    continue;
                const dx = Math.abs((a.x + a.width / 2) - (b.x + b.width / 2));
                const dy = Math.abs((a.y + a.height / 2) - (b.y + b.height / 2));
                const hThresh = (a.width + b.width) * 0.35;
                const vThresh = (a.height + b.height) * 0.35;
                if (dy >= vThresh && dx < hThresh)
                    hasV = true;
                else if (dx >= hThresh && dy < vThresh)
                    hasH = true;
                else if (dy > dx)
                    hasV = true;
                else
                    hasH = true;
            }
        }
        if (hasH && hasV)
            return "mixed";
        return hasV ? "vertical" : "horizontal";
    }

    readonly property string arrangementLabel: ({
        "single": "单屏",
        "horizontal": "左右排列",
        "vertical": "上下排列",
        "mixed": "混合排列"
    }[root.arrangement] || "单屏")

    readonly property string topologyKey: {
        root.outputUuids;
        const list = Quickshell.screens;
        const ids = [];
        for (let i = 0; i < list.length; i++) {
            if (!list[i] || !list[i].name)
                continue;
            const did = root.displayIdFor(list[i].name);
            if (did)
                ids.push(did);
        }
        ids.sort();
        return ids.length > 0 ? (root.arrangement + ":" + ids.join("+")) : "";
    }

    readonly property string topologySummary: {
        const n = root.screenNames.length;
        if (n <= 1)
            return "单屏模式";
        return n + " 块屏幕 · " + root.arrangementLabel;
    }

    readonly property string effectivePrimary: {
        const list = Quickshell.screens;
        if (root.primaryName !== "") {
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].name === root.primaryName)
                    return root.primaryName;
            }
        }
        return (list.length > 0 && list[0]) ? list[0].name : "";
    }

    readonly property var activeScreens: {
        Config.screenMode;
        Config.targetScreen;
        Config.enabledScreens;
        Config.displayProfiles;
        root.primaryName;
        root.topologyKey;
        root.outputUuids;
        const list = Quickshell.screens;
        const mode = Config.screenModeForCurrent();
        if (mode === "all" || list.length <= 1)
            return list;
        if (mode === "primary") {
            const matched = [];
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].name === root.effectivePrimary)
                    matched.push(list[i]);
            }
            return matched.length > 0 ? matched : (list.length > 0 ? [list[0]] : []);
        }
        const matched = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && Config.isScreenEnabled(list[i].name))
                matched.push(list[i]);
        }
        if (matched.length > 0)
            return matched;
        return list.length > 0 ? [list[0]] : [];
    }

    function parseOutputs(text) {
        const clean = String(text || "").replace(/\x1b\[[0-9;]*m/g, "");
        const lines = clean.split("\n");
        let current = "";
        let foundPrimary = "";
        const uuids = ({});
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            const outMatch = line.match(/^\s*Output:\s+\d+\s+(\S+)(?:\s+([0-9a-fA-F-]{8,}))?/);
            if (outMatch) {
                current = outMatch[1];
                if (outMatch[2])
                    uuids[current] = outMatch[2];
                continue;
            }
            if (current !== "" && /\bpriority\s+1\b/.test(line) && foundPrimary === "")
                foundPrimary = current;
        }
        if (foundPrimary !== "" && foundPrimary !== root.primaryName)
            root.primaryName = foundPrimary;
        if (JSON.stringify(uuids) !== JSON.stringify(root.outputUuids || ({})))
            root.outputUuids = uuids;
        root.probeReady = true;
    }

    Timer {
        id: probeTimer
        interval: 250
        onTriggered: {
            probe.running = false;
            probe.running = true;
        }
    }

    Process {
        id: probe
        running: true
        command: ["kscreen-doctor", "-o"]
        stdout: StdioCollector {
            onStreamFinished: root.parseOutputs(this.text)
        }
        onExited: root.probeReady = true
    }
}
