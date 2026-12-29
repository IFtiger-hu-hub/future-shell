pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../../shared"

Singleton {
    id: root

    // Core persisted preferences (unified Material 3 Expressive Tonal system)
    property string mode: "light"          // "light" | "dark"
    property string surfaceStyle: "tonal"  // Unified M3 Expressive Tonal
    property string seedHex: "#6750A4"     // M3 Expressive Lavender default
    readonly property var presetSeeds: [
        { name: "薰衣草紫", hex: "#6750A4" },
        { name: "湖光青绿", hex: "#00A6A6" },
        { name: "晴空谷歌蓝", hex: "#1A73E8" },
        { name: "暖金琥珀", hex: "#C48A1A" },
        { name: "森林翠绿", hex: "#1FB954" },
        { name: "陶土砖红", hex: "#C84B2A" },
        { name: "莓果玫粉", hex: "#C71F66" }
    ]
    property string barEdge: "right"       // "right" | "left" | "top" | "bottom"
    property var screenEdges: ({})         // fallback screenName -> edge
    property real barOffset: 0.5           // 0.0 .. 1.0 along-edge position (0.5 centered)
    property var screenOffsets: ({})       // fallback screenName -> real offset
    property var displayProfiles: ({})     // topologyKey -> { label, defaultEdge, edges: { displayId -> edge }, defaultOffset, offsets: { displayId -> real } }
    property string barShape: "capsule"    // "capsule" | "inverted"
    property string wallpaperMode: "kde"   // "kde" | "md3"
    property string kdeWallpaperPath: ""
    property bool trayExpanded: true
    property string barHideMode: "always"  // "always" | "auto" | "dodge-active" | "dodge-maximized" | "dodge-windows"
    property bool barFullscreenInhibit: true
    property var hideFullscreenWhitelist: []
    property var hideMaximizedWhitelist: []
    property int barShowDelay: 0
    property int barHideDelay: 520

    function _normalizeAppKey(name) {
        return String(name || "").trim().toLowerCase();
    }

    function isWindowWhitelisted(kind, appClass) {
        const key = _normalizeAppKey(appClass);
        if (key === "")
            return false;
        const list = (kind === "fullscreen") ? (hideFullscreenWhitelist || []) : (hideMaximizedWhitelist || []);
        for (let i = 0; i < list.length; i++) {
            const entry = _normalizeAppKey(list[i]);
            if (entry !== "" && (key === entry || key.indexOf(entry) >= 0))
                return true;
        }
        return false;
    }

    function addWhitelist(kind, appClass) {
        const key = _normalizeAppKey(appClass);
        if (key === "")
            return;
        const prop = (kind === "fullscreen") ? "hideFullscreenWhitelist" : "hideMaximizedWhitelist";
        const cur = Array.isArray(root[prop]) ? root[prop].slice() : [];
        if (cur.indexOf(key) < 0) {
            cur.push(key);
            root[prop] = cur;
            root.saveState();
        }
    }

    function removeWhitelist(kind, appClass) {
        const key = _normalizeAppKey(appClass);
        const prop = (kind === "fullscreen") ? "hideFullscreenWhitelist" : "hideMaximizedWhitelist";
        const cur = Array.isArray(root[prop]) ? root[prop] : [];
        const next = cur.filter(item => _normalizeAppKey(item) !== key);
        if (next.length !== cur.length) {
            root[prop] = next;
            root.saveState();
        }
    }
    property bool dnd: false
    property bool nightLight: false
    property real uiScale: 1.0
    property string morphFeel: "smooth"    // "smooth" (A·舒缓Q弹) | "honey" (B·慢流凝脂) | "bouncy" (C·灵动果冻)
    property var popupSizes: ({})          // popupName -> { w: int, h: int }

    function popupSizeFor(key) {
        if (!key)
            return null;
        const map = root.popupSizes || ({});
        const rec = map[key];
        if (!rec || typeof rec !== "object")
            return null;
        const w = Math.round(Number(rec.w) || 0);
        const h = Math.round(Number(rec.h) || 0);
        return (w >= 220 && h >= 180) ? { w: w, h: h } : null;
    }

    function setPopupSize(key, w, h) {
        if (!key)
            return;
        const nw = Math.round(Number(w) || 0);
        const nh = Math.round(Number(h) || 0);
        if (nw < 220 || nh < 180)
            return;
        const next = Object.assign({}, root.popupSizes || ({}));
        next[key] = { w: nw, h: nh };
        root.popupSizes = next;
        root.saveState();
    }

    function resetPopupSize(key) {
        if (!key)
            return;
        const cur = root.popupSizes || ({});
        if (!cur[key])
            return;
        const next = Object.assign({}, cur);
        delete next[key];
        root.popupSizes = next;
        root.saveState();
    }

    // Runtime display hardware & topology state
    property string primaryScreenName: ""
    property var outputUuids: ({})
    property bool displayProbeReady: false

    readonly property int screenCount: Quickshell.screens.length
    onScreenCountChanged: displayProbeTimer.restart()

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
    onGeometrySignatureChanged: displayProbeTimer.restart()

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

    readonly property string effectivePrimary: {
        const list = Quickshell.screens;
        if (root.primaryScreenName !== "") {
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].name === root.primaryScreenName)
                    return root.primaryScreenName;
            }
        }
        return (list.length > 0 && list[0] && list[0].name) ? list[0].name : "";
    }

    function displayLabelFor(screenName) {
        const isPri = screenName !== "" && screenName === root.effectivePrimary;
        return screenName + (isPri ? " (主)" : "");
    }

    readonly property string displayArrangement: {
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
    }[root.displayArrangement] || "单屏")

    readonly property string topologyKey: {
        root.outputUuids;
        root.geometrySignature;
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
        return ids.length > 0 ? (root.displayArrangement + ":" + ids.join("+")) : "";
    }

    readonly property string topologySummary: {
        const n = root.screenNames.length;
        if (n <= 1)
            return "单屏模式";
        return n + " 块屏幕 · " + root.arrangementLabel;
    }

    readonly property int savedProfileCount: Object.keys(root.displayProfiles || ({})).length

    function _parseOutputs(text) {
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
        if (foundPrimary !== "" && foundPrimary !== root.primaryScreenName)
            root.primaryScreenName = foundPrimary;
        if (JSON.stringify(uuids) !== JSON.stringify(root.outputUuids || ({})))
            root.outputUuids = uuids;
        root.displayProbeReady = true;
    }

    Timer {
        id: displayProbeTimer
        interval: 250
        repeat: false
        onTriggered: {
            displayProbeProc.running = false;
            displayProbeProc.running = true;
        }
    }

    Process {
        id: displayProbeProc
        running: true
        command: ["kscreen-doctor", "-o"]
        stdout: StdioCollector {
            onStreamFinished: root._parseOutputs(this.text)
        }
        onExited: root.displayProbeReady = true
    }

    function validEdge(edge) {
        return edge === "left" || edge === "right" || edge === "top" || edge === "bottom";
    }

    function edgeShortLabel(edge) {
        return ({ "left": "左", "right": "右", "top": "顶", "bottom": "底" }[edge] || "左");
    }

    function currentProfile() {
        const key = root.topologyKey;
        const map = root.displayProfiles;
        if (!key || !map || typeof map !== "object")
            return null;
        const prof = map[key];
        return (prof && typeof prof === "object" && !Array.isArray(prof)) ? prof : null;
    }

    function _updateCurrentProfile(mutator) {
        const key = root.topologyKey;
        if (!key)
            return false;
        const nextProfiles = Object.assign({}, root.displayProfiles || ({}));
        const cur = nextProfiles[key];
        const prof = (cur && typeof cur === "object" && !Array.isArray(cur)) ? Object.assign({}, cur) : ({});
        prof.label = root.topologySummary + " (" + root.screenNames.join(" + ") + ")";
        mutator(prof);
        nextProfiles[key] = prof;
        root.displayProfiles = nextProfiles;
        root.saveState();
        return true;
    }

    function edgeFor(screenName) {
        root.displayProfiles;
        root.screenEdges;
        root.barEdge;
        root.topologyKey;
        root.outputUuids;
        const prof = root.currentProfile();
        const did = screenName ? root.displayIdFor(screenName) : "";
        if (prof) {
            const emap = prof.edges;
            if (emap && typeof emap === "object") {
                if (did && root.validEdge(emap[did]))
                    return emap[did];
                if (screenName && root.validEdge(emap[screenName]))
                    return emap[screenName];
            }
            if (root.validEdge(prof.defaultEdge))
                return prof.defaultEdge;
        }
        const map = root.screenEdges;
        if (screenName && map && typeof map === "object" && root.validEdge(map[screenName]))
            return map[screenName];
        return root.validEdge(root.barEdge) ? root.barEdge : "left";
    }

    function setScreenEdge(screenName, edge) {
        if (!root.validEdge(edge))
            return;
        if (!screenName) {
            root.setAllScreensEdge(edge);
            return;
        }
        const did = root.displayIdFor(screenName);
        const nextFallback = Object.assign({}, root.screenEdges || ({}));
        nextFallback[screenName] = edge;
        root.screenEdges = nextFallback;
        if (root.screenCount <= 1)
            root.barEdge = edge;
        if (!root._updateCurrentProfile(prof => {
            const emap = Object.assign({}, (prof.edges && typeof prof.edges === "object" && !Array.isArray(prof.edges)) ? prof.edges : ({}));
            emap[did || screenName] = edge;
            prof.edges = emap;
        })) {
            root.saveState();
        }
    }

    function setAllScreensEdge(edge) {
        if (!root.validEdge(edge))
            return;
        root.barEdge = edge;
        root.screenEdges = ({});
        if (!root._updateCurrentProfile(prof => {
            prof.defaultEdge = edge;
            prof.edges = ({});
        })) {
            root.saveState();
        }
    }

    function clampOffset(v) {
        const n = Number(v);
        if (!isFinite(n))
            return 0.5;
        return Math.round(Math.max(0.0, Math.min(1.0, n)) * 1000) / 1000;
    }

    function offsetFor(screenName) {
        root.displayProfiles;
        root.screenOffsets;
        root.barOffset;
        root.topologyKey;
        root.outputUuids;
        const prof = root.currentProfile();
        const did = screenName ? root.displayIdFor(screenName) : "";
        if (prof) {
            const omap = prof.offsets;
            if (omap && typeof omap === "object") {
                if (did && typeof omap[did] === "number" && isFinite(omap[did]))
                    return root.clampOffset(omap[did]);
                if (screenName && typeof omap[screenName] === "number" && isFinite(omap[screenName]))
                    return root.clampOffset(omap[screenName]);
            }
            if (typeof prof.defaultOffset === "number" && isFinite(prof.defaultOffset))
                return root.clampOffset(prof.defaultOffset);
        }
        const map = root.screenOffsets;
        if (screenName && map && typeof map === "object" && typeof map[screenName] === "number" && isFinite(map[screenName]))
            return root.clampOffset(map[screenName]);
        return root.clampOffset(root.barOffset);
    }

    function setScreenOffset(screenName, value) {
        const clamped = root.clampOffset(value);
        if (!screenName) {
            root.setAllScreensOffset(clamped);
            return;
        }
        const did = root.displayIdFor(screenName);
        const nextFallback = Object.assign({}, root.screenOffsets || ({}));
        nextFallback[screenName] = clamped;
        root.screenOffsets = nextFallback;
        if (root.screenCount <= 1)
            root.barOffset = clamped;
        if (!root._updateCurrentProfile(prof => {
            const omap = Object.assign({}, (prof.offsets && typeof prof.offsets === "object" && !Array.isArray(prof.offsets)) ? prof.offsets : ({}));
            omap[did || screenName] = clamped;
            prof.offsets = omap;
        })) {
            root.saveState();
        }
    }

    function setAllScreensOffset(value) {
        const clamped = root.clampOffset(value);
        root.barOffset = clamped;
        root.screenOffsets = ({});
        if (!root._updateCurrentProfile(prof => {
            prof.defaultOffset = clamped;
            prof.offsets = ({});
        })) {
            root.saveState();
        }
    }

    function resetScreenOffset(screenName) {
        root.setScreenOffset(screenName, 0.5);
    }

    function sc(px) { return Math.round(px * uiScale); }
    function sf(px) { return Math.max(9, Math.round(px * uiScale)); }
    function setUiScale(v) {
        const clamped = Math.round(Math.max(0.75, Math.min(1.35, Number(v) || 1.0)) * 20) / 20;
        setSetting("uiScale", clamped);
    }

    // Transient UI coordination
    property string activePopup: ""        // "" | "quicksettings" | "settings" | "notifications" | "clipboard" | "traymenu" | "launcher"
    onActivePopupChanged: {
        if (activePopup !== "sound-osd" && activePopup !== "brightness-osd" && osdPopupHovered)
            osdPopupHovered = false;
        if (activePopup !== "")
            ShellBridge.requestDismissDock();
    }
    property double lastSwitchMs: 0
    property var _hoveredBars: ({})
    readonly property bool barHovered: Object.keys(_hoveredBars).length > 0
    property string activeScreenName: ""
    property bool trayLauncherHold: false
    property string trayLauncherScreen: ""
    property var activeTrayMenuHandle: null
    property var activeTrayMenuActions: []
    property bool osdPopupHovered: false

    Timer {
        id: osdAutoCloseTimer
        interval: 1350
        repeat: false
        onTriggered: {
            if ((root.activePopup === "sound-osd" || root.activePopup === "brightness-osd") && !root.osdPopupHovered)
                root.closePopups();
        }
    }

    onOsdPopupHoveredChanged: {
        if (!osdPopupHovered && (activePopup === "sound-osd" || activePopup === "brightness-osd"))
            osdAutoCloseTimer.restart();
        else if (osdPopupHovered)
            osdAutoCloseTimer.stop();
    }

    function bumpOsdAutoClose() {
        if (activePopup === "sound-osd" || activePopup === "brightness-osd")
            osdAutoCloseTimer.restart();
    }

    function showOsdPopup(name, screenName, anchor) {
        if (name !== "sound-osd" && name !== "brightness-osd")
            return;
        // Keep full sound/brightness/quicksettings open if the user explicitly opened them.
        if (activePopup === "sound" || activePopup === "brightness" || activePopup === "quicksettings")
            return;
        if (activePopup !== name || activeScreenName !== (screenName || activeScreenName)) {
            lastSwitchMs = Date.now();
            applyAnchor(anchor);
            activeScreenName = screenName || activeScreenName;
            activePopup = name;
            activeTrayMenuHandle = null;
            activeTrayMenuActions = [];
            ShellBridge.claimSurface("tray", name, activeScreenName);
        }
        osdAutoCloseTimer.restart();
    }
    property real trayMenuAnchorX: 0
    property real trayMenuAnchorY: 0
    property string activeTrayMenuTitle: ""
    property string popupAnchorEdge: ""
    property real popupAnchorRim: -1
    property real popupAnchorAlong: -1
    property real popupBarStart: 0
    property real popupBarSpan: 0
    property real popupBarRadius: 26
    property real popupIconSpan: 38

    readonly property bool isLight: mode === "light"
    readonly property bool useBlur: false
    readonly property int cornerRadius: sc(26)

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/future-shell"
    readonly property string statePath: configDir + "/tray.json"
    readonly property string rootDir: {
        const d = Quickshell.shellDir ? String(Quickshell.shellDir) : "";
        if (d && d.startsWith("/"))
            return d.replace(/\/+$/, "");
        const u = decodeURIComponent(Qt.resolvedUrl("../..").toString().replace(/^file:\/\//, "")).replace(/\/+$/, "");
        return u.startsWith("/") ? u : configDir;
    }
    readonly property string appDir: rootDir + "/tray"

    // ---- Official MD3 Fonts (FontLoader) ----
    FontLoader {
        id: sansLoader
        source: Qt.resolvedUrl("../assets/fonts/GoogleSansFlex.ttf")
    }
    FontLoader {
        id: iconLoader
        source: Qt.resolvedUrl("../assets/fonts/MaterialSymbolsRounded.ttf")
    }

    readonly property string uiFont: sansLoader.status === FontLoader.Ready ? sansLoader.name : "Noto Sans"
    readonly property string iconFont: iconLoader.status === FontLoader.Ready ? iconLoader.name : "Material Symbols Rounded"

    // ---- Material 3 Expressive Motion Specs ----
    readonly property var curveFastSpatial: [0.42, 1.67, 0.21, 0.90, 1, 1]
    readonly property var curveDefaultSpatial: [0.38, 1.21, 0.22, 1.0, 1, 1]
    readonly property var curveFastEffects: [0.31, 0.94, 0.34, 1.0, 1, 1]
    readonly property var curveDefaultEffects: [0.34, 0.80, 0.34, 1.0, 1, 1]
    readonly property var curveEmphasizedDecel: [0.05, 0.7, 0.1, 1.0, 1, 1]
    readonly property var curveStandard: [0.2, 0.0, 0.0, 1.0, 1, 1]

    readonly property int durFastSpatial: 320
    readonly property int durDefaultSpatial: 420
    readonly property int durFastEffects: 150
    readonly property int durDefaultEffects: 200
    readonly property int durStandard: 260

    property bool _suppressSave: true
    property bool configReady: false

    function applyAnchor(anchor) {
        const fallbackEdge = edgeFor(activeScreenName);
        if (!anchor) {
            popupAnchorEdge = fallbackEdge;
            popupAnchorRim = -1;
            popupAnchorAlong = -1;
            popupBarStart = 0;
            popupBarSpan = 0;
            popupIconSpan = sc(38);
            return;
        }
        popupAnchorEdge = anchor.edge || fallbackEdge;
        popupAnchorRim = (anchor.rim !== undefined) ? anchor.rim : -1;
        popupAnchorAlong = (anchor.along !== undefined) ? anchor.along : -1;
        popupBarStart = (anchor.barStart !== undefined) ? anchor.barStart : 0;
        popupBarSpan = (anchor.barSpan !== undefined) ? anchor.barSpan : 0;
        popupBarRadius = (anchor.barRadius !== undefined) ? anchor.barRadius : 26;
        popupIconSpan = (anchor.iconSpan !== undefined && anchor.iconSpan > 0) ? anchor.iconSpan : sc(38);
    }

    signal requestBarPopup(string name, string screenName)

    function openBarPopup(name, screenName) {
        const scr = screenName || activeScreenName || effectivePrimary || "";
        requestBarPopup(name, scr);
    }

    function togglePopup(name, screenName, anchor) {
        if (activePopup === name && (!screenName || activeScreenName === screenName)) {
            closePopups();
            return;
        }
        lastSwitchMs = Date.now();
        applyAnchor(anchor);
        activeScreenName = screenName || activeScreenName;
        activePopup = name;
        activeTrayMenuHandle = null;
        activeTrayMenuActions = [];
        ShellBridge.claimSurface("tray", name, activeScreenName);
    }

    function openPopupPreservingAnchor(name, screenName) {
        lastSwitchMs = Date.now();
        activeScreenName = screenName || activeScreenName;
        if (popupAnchorRim < 0)
            popupAnchorEdge = edgeFor(activeScreenName);
        activePopup = name;
        activeTrayMenuHandle = null;
        activeTrayMenuActions = [];
        ShellBridge.claimSurface("tray", name, activeScreenName);
    }

    function openTrayMenu(handle, title, anchorX, anchorY, screenName, anchor) {
        if (activePopup === "traymenu" && activeTrayMenuHandle === handle && handle !== null) {
            closePopups();
            return;
        }
        lastSwitchMs = Date.now();
        applyAnchor(anchor);
        activeTrayMenuHandle = handle;
        activeTrayMenuTitle = title || "";
        trayMenuAnchorX = anchorX;
        trayMenuAnchorY = anchorY;
        activeScreenName = screenName || activeScreenName;
        activePopup = "traymenu";
        activeTrayMenuActions = [];
        ShellBridge.claimSurface("tray", "traymenu", activeScreenName);
    }

    function openTrayActionMenu(title, actions, anchorX, anchorY, screenName, anchor) {
        if (activePopup === "traymenu"
                && activeTrayMenuActions.length > 0
                && activeTrayMenuTitle === (title || "")
                && (activeScreenName === "" || activeScreenName === (screenName || activeScreenName))) {
            const dist = Math.hypot((anchorX || 0) - trayMenuAnchorX, (anchorY || 0) - trayMenuAnchorY);
            if (dist < 28) {
                closePopups();
                return;
            }
            lastSwitchMs = Date.now();
            trayMenuAnchorX = anchorX;
            trayMenuAnchorY = anchorY;
            activeScreenName = screenName || activeScreenName;
            applyAnchor(anchor);
            return;
        }
        lastSwitchMs = Date.now();
        applyAnchor(anchor);
        activeTrayMenuActions = actions || [];
        activeTrayMenuTitle = title || "";
        trayMenuAnchorX = anchorX;
        trayMenuAnchorY = anchorY;
        activeScreenName = screenName || activeScreenName;
        activePopup = "traymenu";
        activeTrayMenuHandle = null;
        ShellBridge.claimSurface("tray", "traymenu", activeScreenName);
    }

    function closePopups() {
        const hadPopup = activePopup !== "";
        osdPopupHovered = false;
        osdAutoCloseTimer.stop();
        activePopup = "";
        activeTrayMenuHandle = null;
        activeTrayMenuActions = [];
        if (hadPopup)
            ShellBridge.releaseSurface("tray", "");
    }

    property var _alivePopups: ({})

    function setBarHovered(screenName, hovered) {
        const key = String(screenName || "0");
        const cur = !!_hoveredBars[key];
        if (cur === !!hovered)
            return;
        const next = Object.assign({}, _hoveredBars);
        if (hovered)
            next[key] = true;
        else
            delete next[key];
        _hoveredBars = next;
    }

    function setPopupAlive(key, isAlive) {
        const cur = !!_alivePopups[key];
        if (cur === !!isAlive)
            return;
        const next = Object.assign({}, _alivePopups);
        if (isAlive)
            next[key] = true;
        else
            delete next[key];
        _alivePopups = next;
    }

    function isPopupWanted(name) {
        if (activePopup === name)
            return true;
        const prefix = name + ":";
        for (const k in _alivePopups) {
            if (k === name || k.indexOf(prefix) === 0)
                return true;
        }
        return false;
    }

    function setTrayLauncherHold(screenName, held) {
        trayLauncherHold = !!held;
        trayLauncherScreen = held ? (screenName || "") : "";
    }

    function setSetting(key, value) {
        if (key === "morphFeel")
            value = (value === "honey" || value === "bouncy") ? value : "smooth";
        else if (key === "barShowDelay")
            value = Math.max(0, Math.min(2000, Math.round(Number(value) || 0)));
        else if (key === "barHideDelay")
            value = Math.max(0, Math.min(3000, Math.round(Number(value) || 0)));
        if (root[key] === value)
            return;
        root[key] = value;
        saveState();
        if (key === "morphFeel")
            ShellBridge.broadcastMorphFeel(value);
    }

    function extractSeedFromWallpaper() {
        seedProc.command = ["/usr/bin/python3", root.rootDir + "/shared/helper/extract_seed.py", root.kdeWallpaperPath];
        seedProc.running = true;
    }

    Process {
        id: seedProc
        stdout: StdioCollector { id: seedOut }
        onExited: code => {
            if (code === 0) {
                const hex = seedOut.text.trim();
                if (hex.startsWith("#") && hex.length === 7)
                    root.setSetting("seedHex", hex);
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 150
        repeat: false
        onTriggered: root._persistStateNow()
    }

    function saveState() {
        if (_suppressSave)
            return;
        saveTimer.restart();
    }

    function _persistStateNow() {
        if (_suppressSave)
            return;
        const payload = JSON.stringify({
            mode: root.mode,
            surfaceStyle: root.surfaceStyle,
            seedHex: root.seedHex,
            barEdge: root.barEdge,
            screenEdges: root.screenEdges,
            barOffset: root.barOffset,
            screenOffsets: root.screenOffsets,
            displayProfiles: root.displayProfiles,
            barShape: root.barShape,
            wallpaperMode: root.wallpaperMode,
            kdeWallpaperPath: root.kdeWallpaperPath,
            trayExpanded: root.trayExpanded,
            barHideMode: root.barHideMode,
            barShowDelay: root.barShowDelay,
            barHideDelay: root.barHideDelay,
            barFullscreenInhibit: root.barFullscreenInhibit,
            hideFullscreenWhitelist: root.hideFullscreenWhitelist,
            hideMaximizedWhitelist: root.hideMaximizedWhitelist,
            dnd: root.dnd,
            nightLight: root.nightLight,
            uiScale: root.uiScale,
            morphFeel: root.morphFeel,
            popupSizes: root.popupSizes || ({})
        }, null, 2);
        saveProc.command = [
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1.tmp" && mv -f "$1.tmp" "$1"',
            "sh",
            root.statePath,
            payload
        ];
        saveProc.running = false;
        saveProc.running = true;
    }

    function loadFromText(raw) {
        if (!raw || !raw.trim()) {
            _suppressSave = false;
            configReady = true;
            return;
        }
        try {
            const d = JSON.parse(raw);
            _suppressSave = true;
            if (d.mode === "light" || d.mode === "dark")
                mode = d.mode;
            // Unified Material 3 Expressive Tonal style
            surfaceStyle = "tonal";
            if (typeof d.seedHex === "string" && d.seedHex.startsWith("#"))
                seedHex = d.seedHex;
            if (["right", "left", "top", "bottom"].indexOf(d.barEdge) !== -1)
                barEdge = d.barEdge;
            if (d.screenEdges && typeof d.screenEdges === "object" && !Array.isArray(d.screenEdges))
                screenEdges = d.screenEdges;
            if (typeof d.barOffset === "number" && isFinite(d.barOffset))
                barOffset = clampOffset(d.barOffset);
            if (d.screenOffsets && typeof d.screenOffsets === "object" && !Array.isArray(d.screenOffsets))
                screenOffsets = d.screenOffsets;
            if (d.displayProfiles && typeof d.displayProfiles === "object" && !Array.isArray(d.displayProfiles))
                displayProfiles = d.displayProfiles;
            if (d.barShape === "capsule" || d.barShape === "inverted")
                barShape = d.barShape;
            if (d.wallpaperMode === "kde" || d.wallpaperMode === "md3")
                wallpaperMode = d.wallpaperMode;
            if (typeof d.kdeWallpaperPath === "string" && d.kdeWallpaperPath.length > 0)
                kdeWallpaperPath = d.kdeWallpaperPath;
            if (typeof d.trayExpanded === "boolean")
                trayExpanded = d.trayExpanded;
            if (["always", "auto", "dodge-active", "dodge-maximized", "dodge-windows"].indexOf(d.barHideMode) !== -1)
                barHideMode = d.barHideMode;
            if (typeof d.barShowDelay === "number" && isFinite(d.barShowDelay))
                barShowDelay = Math.max(0, Math.min(2000, Math.round(d.barShowDelay)));
            if (typeof d.barHideDelay === "number" && isFinite(d.barHideDelay))
                barHideDelay = Math.max(0, Math.min(3000, Math.round(d.barHideDelay)));
            if (typeof d.barFullscreenInhibit === "boolean")
                barFullscreenInhibit = d.barFullscreenInhibit;
            if (Array.isArray(d.hideFullscreenWhitelist))
                hideFullscreenWhitelist = d.hideFullscreenWhitelist;
            if (Array.isArray(d.hideMaximizedWhitelist))
                hideMaximizedWhitelist = d.hideMaximizedWhitelist;
            if (typeof d.dnd === "boolean")
                dnd = d.dnd;
            if (typeof d.nightLight === "boolean")
                nightLight = d.nightLight;
            if (typeof d.uiScale === "number" && isFinite(d.uiScale))
                uiScale = Math.round(Math.max(0.75, Math.min(1.35, d.uiScale)) * 20) / 20;
            if (d.morphFeel === "smooth" || d.morphFeel === "honey" || d.morphFeel === "bouncy")
                morphFeel = d.morphFeel;
            if (d.popupSizes && typeof d.popupSizes === "object" && !Array.isArray(d.popupSizes))
                popupSizes = d.popupSizes;
        } catch (e) {}
        _suppressSave = false;
        configReady = true;
    }

    Process { id: saveProc }

    Process {
        running: true
        command: [
            "sh", "-c",
            'DEST="$1"; LEGACY="$2"; mkdir -p "$(dirname "$DEST")"; '
            + 'if [ ! -f "$DEST" ] && [ -f "$LEGACY" ]; then cp -f "$LEGACY" "$DEST" 2>/dev/null || true; fi',
            "sh",
            root.statePath,
            (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/md3-shell/state.json"
        ]
        onExited: stateFile.reload()
    }

    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: true
        printErrors: false
        onLoaded: root.loadFromText(text())
        onFileChanged: reload()
    }

    Component.onCompleted: initTimer.start()

    Connections {
        target: ShellBridge
        function onMorphFeelChangedExternally(feel) {
            if ((feel === "smooth" || feel === "honey" || feel === "bouncy") && root.morphFeel !== feel) {
                root.morphFeel = feel;
                root.saveState();
            }
        }
        function onSurfacePreempted(prevOwner, prevId, newOwner, newId) {
            if (prevOwner === "tray" && newOwner !== "tray" && root.activePopup !== "") {
                root.activePopup = "";
                root.activeTrayMenuHandle = null;
                root.activeTrayMenuActions = [];
            }
        }
    }

    Timer {
        id: initTimer
        interval: 250
        repeat: false
        onTriggered: {
            root._suppressSave = false;
            root.configReady = true;
            if (!stateFile.text || !stateFile.text().trim())
                root.saveState();
        }
    }

    // ---- Material 3 Tonal Palette Derivation ----
    function _hexToHsl(hex) {
        const clean = (hex || "#1A73E8").replace("#", "");
        const r = parseInt(clean.slice(0, 2), 16) / 255;
        const g = parseInt(clean.slice(2, 4), 16) / 255;
        const b = parseInt(clean.slice(4, 6), 16) / 255;
        const max = Math.max(r, g, b);
        const min = Math.min(r, g, b);
        let h = 0;
        let s = 0;
        const l = (max + min) / 2;
        if (max !== min) {
            const d = max - min;
            s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
            if (max === r)
                h = (g - b) / d + (g < b ? 6 : 0);
            else if (max === g)
                h = (b - r) / d + 2;
            else
                h = (r - g) / d + 4;
            h /= 6;
        }
        return { h: h * 360, s: s * 100, l: l * 100 };
    }

    function _hslColor(h, s, l, alpha) {
        const hh = ((h % 360) + 360) % 360;
        const ss = Math.max(0, Math.min(100, s)) / 100;
        const ll = Math.max(0, Math.min(100, l)) / 100;
        const c = (1 - Math.abs(2 * ll - 1)) * ss;
        const x = c * (1 - Math.abs(((hh / 60) % 2) - 1));
        const m = ll - c / 2;
        let r = 0, g = 0, b = 0;
        if (hh < 60) { r = c; g = x; }
        else if (hh < 120) { r = x; g = c; }
        else if (hh < 180) { g = c; b = x; }
        else if (hh < 240) { g = x; b = c; }
        else if (hh < 300) { r = x; b = c; }
        else { r = c; b = x; }
        return Qt.rgba(r + m, g + m, b + m, alpha === undefined ? 1.0 : alpha);
    }

    readonly property var _hsl: _hexToHsl(seedHex)
    readonly property real _h: _hsl.h
    readonly property real _sat: Math.max(36, Math.min(_hsl.s + 6, 86))
    readonly property real _nSat: Math.min(24, Math.max(12, _sat * 0.28))

    // IMPORTANT: prefix ALL MD3 color tokens with `m3` so `onSurface`, `onPrimary`,
    // `onPrimaryContainer`, etc. NEVER collide with QML's implicit `on<Signal>` parser!
    readonly property color m3surfaceLowest: isLight ? _hslColor(_h, Math.max(6, _nSat - 4), 99.4) : _hslColor(_h, _nSat, 7.2)
    readonly property color m3surface: isLight ? _hslColor(_h, _nSat, 98.0) : _hslColor(_h, _nSat, 9.5)
    readonly property color m3surfaceLow: isLight ? _hslColor(_h, _nSat + 4, 95.2) : _hslColor(_h, _nSat + 2, 11.4)
    readonly property color m3surfaceContainer: isLight ? _hslColor(_h, _nSat + 8, 92.4) : _hslColor(_h, _nSat + 4, 12.2)
    readonly property color m3surfaceHigh: isLight ? _hslColor(_h, _nSat + 10, 88.8) : _hslColor(_h, _nSat + 6, 17.8)
    readonly property color m3surfaceHighest: isLight ? _hslColor(_h, _nSat + 12, 84.8) : _hslColor(_h, _nSat + 8, 23.2)

    readonly property color m3primary: isLight ? _hslColor(_h, Math.min(_sat + 6, 88), 46) : _hslColor(_h, Math.min(_sat + 12, 90), 78)
    readonly property color m3onPrimary: isLight ? "#FFFFFF" : _hslColor(_h, _sat, 16)
    readonly property color m3primaryContainer: isLight ? _hslColor(_h, Math.min(_sat + 16, 90), 88.5) : _hslColor(_h, Math.max(_sat - 4, 34), 28)
    readonly property color m3onPrimaryContainer: isLight ? _hslColor(_h, _sat, 14) : _hslColor(_h, 84, 92)

    readonly property color m3secondary: isLight ? _hslColor(_h + 14, Math.min(_nSat + 28, 56), 44) : _hslColor(_h + 16, Math.min(_nSat + 34, 64), 76)
    readonly property color m3onSecondary: isLight ? "#FFFFFF" : _hslColor(_h + 16, 36, 16)
    readonly property color m3secondaryContainer: isLight ? _hslColor(_h + 14, Math.min(_nSat + 26, 54), 89.0) : _hslColor(_h + 16, Math.max(_nSat + 14, 28), 25)
    readonly property color m3onSecondaryContainer: isLight ? _hslColor(_h + 14, 42, 18) : _hslColor(_h + 16, 52, 91)

    readonly property color m3tertiary: isLight ? _hslColor(_h + 58, Math.min(_sat, 72), 45) : _hslColor(_h + 58, Math.min(_sat + 8, 78), 76)
    readonly property color m3onTertiary: isLight ? "#FFFFFF" : _hslColor(_h + 58, 40, 16)
    readonly property color m3tertiaryContainer: isLight ? _hslColor(_h + 58, 52, 87.5) : _hslColor(_h + 58, 36, 26)
    readonly property color m3onTertiaryContainer: isLight ? _hslColor(_h + 58, 46, 16) : _hslColor(_h + 58, 58, 91)

    readonly property color m3onSurface: isLight ? _hslColor(_h, 18, 11) : _hslColor(_h, 10, 93)
    readonly property color m3onSurfaceVariant: isLight ? _hslColor(_h, 14, 34) : _hslColor(_h, 12, 75)
    readonly property color m3outline: isLight ? _hslColor(_h, _nSat, 50) : _hslColor(_h, _nSat, 56)
    readonly property color m3outlineVariant: isLight
        ? _hslColor(_h, _nSat + 4, 81, useBlur ? 0.50 : 0.85)
        : _hslColor(_h, _nSat, 30, useBlur ? 0.50 : 0.85)

    readonly property color m3error: isLight ? "#B3261E" : "#F2B8B5"
    readonly property color m3onError: isLight ? "#FFFFFF" : "#601410"
    readonly property color m3errorContainer: isLight ? "#F9DEDC" : "#8C1D18"
    readonly property color m3onErrorContainer: isLight ? "#410E0B" : "#F9DEDC"

    // Surface layers calibrated for authentic MD3 Expressive borderless Tonal & Frosted Glass hierarchy:
    //   popupBg : Seed-tinted Surface Container sheet (92.4% light / 12.2% dark)
    //   tileBg  : Elevated crisp Surface Container Lowest card in light (99.4%) / High card in dark (17.8%) -> ZERO 1px wireframe borders needed!
    //   wellInCardBg : Recessed track inside cards (90.8% light / 11.2% dark)
    readonly property color plateBg: useBlur
        ? (isLight ? _hslColor(_h, _nSat + 10, 95.5, 0.78) : _hslColor(_h, _nSat + 4, 12.5, 0.78))
        : m3surfaceContainer

    readonly property color popupBg: useBlur
        ? (isLight ? _hslColor(_h, _nSat + 10, 94.2, 0.85) : _hslColor(_h, _nSat + 4, 12.0, 0.86))
        : m3surfaceContainer

    readonly property color wellBg: useBlur
        ? (isLight ? Qt.rgba(1, 1, 1, 0.66) : Qt.rgba(1, 1, 1, 0.095))
        : (isLight ? m3surfaceLowest : m3surfaceHigh)

    readonly property color tileBg: useBlur
        ? (isLight ? Qt.rgba(1, 1, 1, 0.72) : Qt.rgba(1, 1, 1, 0.10))
        : (isLight ? m3surfaceLowest : m3surfaceHigh)

    readonly property color tileHoverBg: useBlur
        ? (isLight ? Qt.rgba(1, 1, 1, 0.88) : Qt.rgba(1, 1, 1, 0.16))
        : (isLight ? m3surfaceLow : m3surfaceHighest)

    readonly property color wellInCardBg: useBlur
        ? (isLight ? _hslColor(_h, _nSat + 10, 89.5, 0.62) : Qt.rgba(0, 0, 0, 0.28))
        : (isLight ? _hslColor(_h, _nSat + 10, 91.2) : _hslColor(_h, _nSat + 4, 11.4))

    readonly property color glassBorder: useBlur
        ? (isLight ? Qt.rgba(1, 1, 1, 0.90) : Qt.rgba(1, 1, 1, 0.18))
        : m3outlineVariant

    readonly property color sheenTop: useBlur
        ? (isLight ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.10))
        : "transparent"

    readonly property color sheenBottom: useBlur
        ? (isLight ? Qt.rgba(0, 0, 0, 0.03) : Qt.rgba(0, 0, 0, 0.20))
        : "transparent"

    readonly property color shadowColor: isLight ? Qt.rgba(0.06, 0.10, 0.18, 0.16) : Qt.rgba(0, 0, 0, 0.48)

    // Wallpaper gradient helpers
    readonly property color wpBase: isLight ? _hslColor(_h, _nSat + 10, 93) : _hslColor(_h, _nSat + 8, 9)
    readonly property color wpBlob1: isLight ? _hslColor(_h, Math.min(_sat + 10, 84), 76) : _hslColor(_h, _sat, 30)
    readonly property color wpBlob2: isLight ? _hslColor(_h + 34, _sat, 80) : _hslColor(_h + 36, _sat, 26)
}
