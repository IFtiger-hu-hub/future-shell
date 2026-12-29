pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../shared"

Singleton {
    id: root

    property bool ready: false
    property int iconSize: 54
    property var screenIconSizes: ({})
    property int iconSpacing: 8
    property bool overflowAutoShrink: false
    property real glassOpacity: 1.0
    property bool lockLayout: false
    property real hoverScale: 1.62
    property real waveSpread: 3.3
    property bool hoverMagnify: true
    // sine 正弦波(macOS) · smooth 柔和跟随 · spring 弹性波浪
    property string magnifyStyle: "sine"
    // Unified single-body GPU liquid metaball transition feel: smooth 舒缓Q弹 · honey 慢流凝脂 · bouncy 灵动果冻
    property string popupAnim: "cellsplit"
    property string morphFeel: "smooth"
    property bool bounceOnLaunch: true
    property bool runningIndicator: true
    property bool showRunning: true
    // unpinned-and-grouped 未固定与分组内运行应用 · all 全部运行中应用独立成区 · unpinned 仅未固定应用
    property string runningMode: "unpinned-and-grouped"
    property bool runningZonePill: true
    property bool showTrash: true
    property bool showLauncher: true
    property string hideMode: "always"
    property var screenHideModes: ({})
    readonly property bool autoHide: hideMode === "auto"
    readonly property bool isAutoHide: hideMode !== "always"
    property bool fullscreenInhibit: true
    property int showDelay: 0
    property int hideDelay: 280
    property bool reserveSpace: false
    property string screenMode: "all"
    property string targetScreen: ""
    property var enabledScreens: []
    property var displayProfiles: ({})
    property bool filterByScreen: false
    property bool filterByDesktop: false
    property bool filterByActivity: false
    property string activeClick: "minimize"
    property string middleClick: "new"
    property bool wheelSwitch: true
    property bool hoverPreview: false
    property bool hoverFolder: true
    property int hoverPreviewDelay: 360
    // bottom | top | left | right
    property string position: "bottom"
    // Per-screen edge overrides: screenName -> "bottom" | "top" | "left" | "right".
    property var screenPositions: ({})
    property string ioStatus: ""
    // Empty until the user pins, unpins, or reorders. Then this list is the dock.
    property bool pinsCustom: false
    property var pinned: []
    property var folders: []
    property int bottomMargin: 6
    property string appearance: "auto"
    // capsule 胶囊 · rounded 圆角矩形 · inverted 贴边反向圆角 · square 贴边底角直角
    property string shape: "capsule"
    readonly property var defaultShapeRadii: ({
        rounded: 20,
        inverted: 18,
        square: 16
    })
    property var shapeCornerRadii: ({
        rounded: 20,
        inverted: 18,
        square: 16
    })
    readonly property int cornerRadius: {
        const map = shapeCornerRadii || defaultShapeRadii;
        const v = map[shape];
        if (typeof v === "number" && isFinite(v))
            return Math.max(0, Math.min(36, Math.round(v)));
        const dv = defaultShapeRadii[shape];
        return dv !== undefined ? dv : 20;
    }
    // Unified Material 3 Expressive Tonal theme
    property string theme: "md3"
    // preview 窗口预览 · overview 系统概览
    property string multiWindow: "preview"
    property int previewSize: 100
    // widget id -> enabled. Core widgets (Clock, Weather, Calendar) default on; custom widgets default off.
    property var widgets: ({ Clock: true, Weather: true, Calendar: true })
    property var widgetOrder: ["Clock", "Weather", "Calendar"]
    // widget id -> grid span units along dock axis (1 = 1x1, 2 = 2x1 default, 3 = 3x1)
    property var widgetSpans: ({})
    // splitKey -> { w: int, h: int } persisted custom popup panel sizes
    property var popupSizes: ({})
    // Persisted weather location: { name: string, admin: string, lat: real, lon: real, auto: bool }
    property var weatherCity: ({ name: "", admin: "", lat: 0, lon: 0, auto: true })
    // dot 圆点 · pill 药丸 · line 短线
    property string indicatorStyle: "dot"
    // grid 网格 · list 列表
    property string launcherView: "grid"
    // time 最近修改 · name 名称 · type 类型
    property string folderSort: "time"
    property string folderView: "grid"
    property bool folderShowHidden: false
    property var hiddenApps: []
    // desktop id -> { n: launches, t: last launch ms }. Usage data, survives 恢复默认.
    property var launchStats: ({})
    // Experimental: drag a pinned icon onto another to merge them into a 3×3 group.
    property bool experimentalGroups: false
    // group id -> { name, apps: [desktop ids] }. Pins reference groups as "__grp__:<id>".
    property var appGroups: ({})

    property bool settingsOpen: false
    property string settingsScreen: ""
    // Last visited settings page (session only).
    property string settingsPage: "appearance"
    // Last visited launcher category (session only).
    property string launcherCategory: "all"

    readonly property var defaults: ({
        iconSize: 54,
        screenIconSizes: ({}),
        iconSpacing: 8,
        overflowAutoShrink: false,
        glassOpacity: 1.0,
        lockLayout: false,
        hoverScale: 1.62,
        waveSpread: 3.3,
        hoverMagnify: true,
        magnifyStyle: "sine",
        popupAnim: "cellsplit",
        morphFeel: "smooth",
        bounceOnLaunch: true,
        runningIndicator: true,
        showRunning: true,
        runningMode: "unpinned-and-grouped",
        runningZonePill: true,
        showTrash: true,
        showLauncher: true,
        hideMode: "always",
        screenHideModes: ({}),
        fullscreenInhibit: true,
        showDelay: 0,
        hideDelay: 280,
        reserveSpace: false,
        screenMode: "all",
        targetScreen: "",
        enabledScreens: [],
        displayProfiles: ({}),
        filterByScreen: false,
        filterByDesktop: false,
        filterByActivity: false,
        activeClick: "minimize",
        middleClick: "new",
        wheelSwitch: true,
        hoverPreview: false,
        hoverFolder: true,
        hoverPreviewDelay: 360,
        position: "bottom",
        screenPositions: ({}),
        pinsCustom: false,
        pinned: [],
        folders: [],
        bottomMargin: 6,
        appearance: "auto",
        shape: "capsule",
        shapeCornerRadii: ({
            rounded: 20,
            inverted: 18,
            square: 16
        }),
        theme: "md3",
        multiWindow: "preview",
        previewSize: 100,
        widgets: ({ Clock: true, Weather: true, Calendar: true }),
        widgetOrder: ["Clock", "Weather", "Calendar"],
        widgetSpans: ({}),
        popupSizes: ({}),
        weatherCity: ({ name: "", admin: "", lat: 0, lon: 0, auto: true }),
        indicatorStyle: "dot",
        launcherView: "grid",
        folderSort: "time",
        folderView: "grid",
        folderShowHidden: false,
        hiddenApps: [],
        launchStats: ({}),
        experimentalGroups: false,
        appGroups: ({})
    })

    readonly property var persistedKeys: [
        "iconSize", "screenIconSizes", "iconSpacing", "overflowAutoShrink", "glassOpacity", "lockLayout",
        "hoverScale", "waveSpread", "hoverMagnify", "magnifyStyle", "popupAnim", "morphFeel", "bounceOnLaunch",
        "runningIndicator", "showRunning", "runningMode", "runningZonePill", "showTrash", "showLauncher",
        "hideMode", "screenHideModes", "fullscreenInhibit", "showDelay", "hideDelay", "reserveSpace",
        "screenMode", "targetScreen", "enabledScreens", "displayProfiles", "filterByScreen", "filterByDesktop", "filterByActivity",
        "activeClick", "middleClick", "wheelSwitch", "hoverPreview", "hoverFolder", "hoverPreviewDelay", "position", "screenPositions",
        "bottomMargin", "appearance", "shape", "shapeCornerRadii", "theme",
        "pinsCustom", "pinned", "folders", "widgets", "widgetOrder", "widgetSpans", "popupSizes", "weatherCity", "multiWindow", "previewSize",
        "indicatorStyle", "launcherView", "folderSort", "folderView", "folderShowHidden", "hiddenApps", "launchStats",
        "experimentalGroups", "appGroups"
    ]

    // ── Persisted Custom Popup Sizes ──
    function popupSizeFor(key) {
        if (!key)
            return null;
        const map = root.popupSizes || ({});
        const rec = map[key];
        if (!rec || typeof rec !== "object")
            return null;
        const w = Math.round(Number(rec.w) || 0);
        const h = Math.round(Number(rec.h) || 0);
        return (w >= 200 && h >= 180) ? { w: w, h: h } : null;
    }

    function setPopupSize(key, w, h) {
        if (!key)
            return;
        const nw = Math.round(Number(w) || 0);
        const nh = Math.round(Number(h) || 0);
        if (nw < 200 || nh < 180)
            return;
        const next = Object.assign({}, root.popupSizes || ({}));
        next[key] = { w: nw, h: nh };
        root.popupSizes = next;
        saveTimer.restart();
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
        saveTimer.restart();
    }

    // ── App groups ──
    function isGroup(id) {
        return String(id || "").indexOf("__grp__:") === 0;
    }

    function groupKey(token) {
        return String(token || "").slice("__grp__:".length);
    }

    function groupApps(token) {
        const g = (root.appGroups || ({}))[root.groupKey(token)];
        return g && Array.isArray(g.apps) ? g.apps.slice() : [];
    }

    function groupName(token) {
        const g = (root.appGroups || ({}))[root.groupKey(token)];
        return g && g.name ? String(g.name) : "分组";
    }

    function groupOf(appId) {
        const groups = root.appGroups || ({});
        for (const key in groups) {
            const apps = groups[key] && groups[key].apps;
            if (Array.isArray(apps) && apps.indexOf(appId) >= 0)
                return "__grp__:" + key;
        }
        return "";
    }

    function allGroupedApps() {
        const out = [];
        const groups = root.appGroups || ({});
        for (const key in groups) {
            const apps = groups[key] && groups[key].apps;
            if (Array.isArray(apps))
                for (let i = 0; i < apps.length; i++)
                    out.push(apps[i]);
        }
        return out;
    }

    function writeGroup(token, data) {
        const next = Object.assign({}, root.appGroups || ({}));
        if (data)
            next[root.groupKey(token)] = data;
        else
            delete next[root.groupKey(token)];
        root.appGroups = next;
    }

    // Drop `appId` onto `targetId` (an app or a group token) in the pinned list.
    function mergeIntoGroup(appId, targetId) {
        if (!appId || !targetId || appId === targetId || root.isGroup(appId) || root.isSeparator(appId) || root.isSeparator(targetId))
            return "";
        let list = root.listPins().filter(id => id !== appId);
        let token = targetId;
        if (root.isGroup(targetId)) {
            const apps = root.groupApps(targetId).filter(id => id !== appId);
            apps.push(appId);
            root.writeGroup(targetId, { name: root.groupName(targetId), apps: apps });
        } else {
            const at = list.indexOf(targetId);
            if (at < 0)
                return "";
            token = "__grp__:" + Date.now().toString(36) + Math.floor(Math.random() * 1296).toString(36);
            root.writeGroup(token, { name: "新建分组", apps: [targetId, appId] });
            list[at] = token;
        }
        root.commitPins(list);
        return token;
    }

    // Remove an app from its group; `placeBack` re-pins it right after the group.
    function removeFromGroup(token, appId, placeBack) {
        const apps = root.groupApps(token).filter(id => id !== appId);
        let list = root.listPins();
        const at = list.indexOf(token);
        if (apps.length <= 1) {
            root.writeGroup(token, null);
            if (at >= 0)
                list.splice(at, 1, ...apps);
        } else {
            root.writeGroup(token, { name: root.groupName(token), apps: apps });
        }
        if (placeBack && list.indexOf(appId) < 0) {
            const pos = list.indexOf(apps.length <= 1 ? (apps[0] || "") : token);
            list.splice(pos >= 0 ? pos + 1 : list.length, 0, appId);
        }
        root.commitPins(list);
    }

    function dissolveGroup(token) {
        const apps = root.groupApps(token);
        const list = root.listPins();
        const at = list.indexOf(token);
        if (at >= 0)
            list.splice(at, 1, ...apps.filter(id => list.indexOf(id) < 0));
        root.writeGroup(token, null);
        root.commitPins(list);
    }

    function renameGroup(token, name) {
        const clean = String(name || "").trim();
        if (!clean)
            return;
        root.writeGroup(token, { name: clean.slice(0, 24), apps: root.groupApps(token) });
        saveTimer.restart();
    }

    function recordLaunch(id) {
        const key = String(id || "").replace(/\.desktop$/, "");
        if (!key)
            return;
        const next = Object.assign({}, root.launchStats || ({}));
        const prev = next[key] || ({ n: 0, t: 0 });
        next[key] = { n: (Number(prev.n) || 0) + 1, t: Date.now() };
        // Keep the table small: drop the stalest entries past 200.
        const keys = Object.keys(next);
        if (keys.length > 200) {
            keys.sort((a, b) => (next[a].t || 0) - (next[b].t || 0));
            for (let i = 0; i < keys.length - 200; i++)
                delete next[keys[i]];
        }
        root.launchStats = next;
        saveTimer.restart();
    }

    // Frequency with a ~2 week half-life so new habits surface quickly.
    function launchScore(id) {
        const key = String(id || "").replace(/\.desktop$/, "");
        const rec = (root.launchStats || ({}))[key];
        if (!rec)
            return 0;
        const ageDays = Math.max(0, (Date.now() - (Number(rec.t) || 0)) / 86400000);
        return (Number(rec.n) || 0) * Math.pow(0.5, ageDays / 14) + 0.001;
    }

    function toast(msg) {
        root.flashIoStatus(msg);
    }

    function pickFolder() {
        pickProc.running = false;
        pickProc.command = [
            "sh", "-c",
            "command -v kdialog >/dev/null 2>&1 || exit 4; "
            + "kdialog --title '添加快捷文件夹' --getexistingdirectory \"$HOME\" 2>/dev/null"
        ];
        pickProc.running = true;
    }

    Process {
        id: pickProc
        stdout: StdioCollector { id: pickOut }
        onExited: code => {
            if (code === 0) {
                const p = root.normalizeFolder(pickOut.text.trim());
                if (!p)
                    return;
                if (root.hasFolder(p)) {
                    root.flashIoStatus("该文件夹已在程序坞中");
                    return;
                }
                root.addFolder(p);
                root.flashIoStatus("已添加文件夹：" + p);
            } else if (code === 4) {
                root.flashIoStatus("需要安装 kdialog 才能选择文件夹");
            }
        }
    }

    function validPosition(pos) {
        return pos === "bottom" || pos === "top" || pos === "left" || pos === "right";
    }

    function currentProfile() {
        const key = Screens.topologyKey;
        const map = root.displayProfiles;
        if (!key || !map || typeof map !== "object")
            return null;
        const prof = map[key];
        return (prof && typeof prof === "object" && !Array.isArray(prof)) ? prof : null;
    }

    function savedProfileCount() {
        return Object.keys(root.displayProfiles || ({})).length;
    }

    function updateCurrentProfile(mutator) {
        const key = Screens.topologyKey;
        if (!key)
            return false;
        const nextProfiles = Object.assign({}, root.displayProfiles || ({}));
        const cur = nextProfiles[key];
        const prof = (cur && typeof cur === "object" && !Array.isArray(cur)) ? Object.assign({}, cur) : ({});
        mutator(prof);
        nextProfiles[key] = prof;
        root.displayProfiles = nextProfiles;
        saveTimer.restart();
        return true;
    }

    function positionFor(screenName) {
        const prof = root.currentProfile();
        const did = Screens.displayIdFor(screenName);
        if (prof) {
            const pmap = prof.positions;
            if (pmap && typeof pmap === "object") {
                if (did && root.validPosition(pmap[did]))
                    return pmap[did];
                if (screenName && root.validPosition(pmap[screenName]))
                    return pmap[screenName];
            }
            if (root.validPosition(prof.defaultPosition))
                return prof.defaultPosition;
        }
        const map = root.screenPositions;
        if (screenName && map && typeof map === "object") {
            const p = map[screenName];
            if (root.validPosition(p))
                return p;
        }
        return root.validPosition(root.position) ? root.position : "bottom";
    }

    function setScreenPosition(screenName, pos) {
        if (!root.validPosition(pos))
            return;
        if (!screenName) {
            root.set("position", pos);
            return;
        }
        const did = Screens.displayIdFor(screenName);
        if (root.updateCurrentProfile(prof => {
            const map = Object.assign({}, (prof.positions && typeof prof.positions === "object") ? prof.positions : ({}));
            map[did || screenName] = pos;
            prof.positions = map;
        }))
            return;
        const next = Object.assign({}, root.screenPositions || ({}));
        next[screenName] = pos;
        root.screenPositions = next;
        saveTimer.restart();
    }

    function setAllScreensPosition(pos) {
        if (!root.validPosition(pos))
            return;
        if (root.updateCurrentProfile(prof => {
            prof.defaultPosition = pos;
            prof.positions = ({});
        }))
            return;
        root.position = pos;
        root.screenPositions = ({});
        saveTimer.restart();
    }

    function iconSizeFor(screenName) {
        const prof = root.currentProfile();
        const did = Screens.displayIdFor(screenName);
        if (prof) {
            const smap = prof.iconSizes;
            if (smap && typeof smap === "object") {
                const sv = Number(did && smap[did] !== undefined ? smap[did] : (screenName ? smap[screenName] : NaN));
                if (isFinite(sv) && sv >= 40 && sv <= 72)
                    return Math.round(sv);
            }
            const dv = Number(prof.defaultIconSize);
            if (isFinite(dv) && dv >= 40 && dv <= 72)
                return Math.round(dv);
        }
        const map = root.screenIconSizes;
        if (screenName && map && typeof map === "object") {
            const v = Number(map[screenName]);
            if (isFinite(v) && v >= 40 && v <= 72)
                return Math.round(v);
        }
        return Math.max(40, Math.min(72, Math.round(root.iconSize || 54)));
    }

    function setScreenIconSize(screenName, size) {
        const clamped = Math.max(40, Math.min(72, Math.round(Number(size) || 54)));
        if (!screenName) {
            root.set("iconSize", clamped);
            return;
        }
        const did = Screens.displayIdFor(screenName);
        if (root.updateCurrentProfile(prof => {
            const map = Object.assign({}, (prof.iconSizes && typeof prof.iconSizes === "object") ? prof.iconSizes : ({}));
            map[did || screenName] = clamped;
            prof.iconSizes = map;
        }))
            return;
        const next = Object.assign({}, root.screenIconSizes || ({}));
        next[screenName] = clamped;
        root.screenIconSizes = next;
        saveTimer.restart();
    }

    function setAllScreensIconSize(size) {
        const clamped = Math.max(40, Math.min(72, Math.round(Number(size) || 54)));
        if (root.updateCurrentProfile(prof => {
            prof.defaultIconSize = clamped;
            prof.iconSizes = ({});
        }))
            return;
        root.iconSize = clamped;
        root.screenIconSizes = ({});
        saveTimer.restart();
    }

    function validHideMode(m) {
        return m === "always" || m === "auto" || m === "dodge-active"
            || m === "dodge-maximized" || m === "dodge-windows";
    }

    function hideModeFor(screenName) {
        const prof = root.currentProfile();
        const did = Screens.displayIdFor(screenName);
        if (prof) {
            const hmap = prof.hideModes;
            if (hmap && typeof hmap === "object") {
                if (did && root.validHideMode(hmap[did]))
                    return hmap[did];
                if (screenName && root.validHideMode(hmap[screenName]))
                    return hmap[screenName];
            }
            if (root.validHideMode(prof.defaultHideMode))
                return prof.defaultHideMode;
        }
        const map = root.screenHideModes;
        if (screenName && map && typeof map === "object") {
            const m = map[screenName];
            if (root.validHideMode(m))
                return m;
        }
        return root.validHideMode(root.hideMode) ? root.hideMode : "always";
    }

    function setScreenHideMode(screenName, mode) {
        if (!root.validHideMode(mode))
            return;
        if (!screenName) {
            root.set("hideMode", mode);
            return;
        }
        const did = Screens.displayIdFor(screenName);
        if (root.updateCurrentProfile(prof => {
            const map = Object.assign({}, (prof.hideModes && typeof prof.hideModes === "object") ? prof.hideModes : ({}));
            map[did || screenName] = mode;
            prof.hideModes = map;
        }))
            return;
        const next = Object.assign({}, root.screenHideModes || ({}));
        next[screenName] = mode;
        root.screenHideModes = next;
        saveTimer.restart();
    }

    function setAllScreensHideMode(mode) {
        if (!root.validHideMode(mode))
            return;
        if (root.updateCurrentProfile(prof => {
            prof.defaultHideMode = mode;
            prof.hideModes = ({});
        }))
            return;
        root.hideMode = mode;
        root.screenHideModes = ({});
        saveTimer.restart();
    }

    function screenModeForCurrent() {
        const prof = root.currentProfile();
        if (prof && (prof.screenMode === "all" || prof.screenMode === "primary" || prof.screenMode === "specific"))
            return prof.screenMode;
        return root.screenMode;
    }

    function setScreenMode(mode) {
        if (mode !== "all" && mode !== "primary" && mode !== "specific")
            return;
        if (root.updateCurrentProfile(prof => {
            prof.screenMode = mode;
            if (mode === "specific" && (!Array.isArray(prof.enabledScreens) || prof.enabledScreens.length === 0)) {
                const seedName = Screens.effectivePrimary || (Screens.screenNames.length > 0 ? Screens.screenNames[0] : "");
                if (seedName)
                    prof.enabledScreens = [Screens.displayIdFor(seedName)];
            }
        }))
            return;
        if (mode === "specific" && (!root.enabledScreens || root.enabledScreens.length === 0) && Screens.screenNames.length > 0)
            root.set("enabledScreens", [Screens.effectivePrimary || Screens.screenNames[0]]);
        root.set("screenMode", mode);
    }

    function isScreenEnabled(name) {
        const did = Screens.displayIdFor(name);
        const prof = root.currentProfile();
        if (prof && Array.isArray(prof.enabledScreens) && prof.enabledScreens.length > 0)
            return (did && prof.enabledScreens.indexOf(did) >= 0) || prof.enabledScreens.indexOf(name) >= 0;
        const arr = Array.isArray(root.enabledScreens) ? root.enabledScreens : [];
        if (arr.length > 0)
            return (did && arr.indexOf(did) >= 0) || arr.indexOf(name) >= 0;
        return root.targetScreen !== "" ? root.targetScreen === name : name === Screens.effectivePrimary;
    }

    function toggleEnabledScreen(name) {
        if (!name)
            return;
        const available = Screens.screenNames || [];
        const targetId = Screens.displayIdFor(name) || name;
        if (Screens.topologyKey !== "") {
            let blocked = false;
            root.updateCurrentProfile(prof => {
                const enabledNow = [];
                for (let i = 0; i < available.length; i++) {
                    if (root.isScreenEnabled(available[i]))
                        enabledNow.push(Screens.displayIdFor(available[i]) || available[i]);
                }
                if (enabledNow.length === 0) {
                    const seed = Screens.effectivePrimary || available[0];
                    if (seed)
                        enabledNow.push(Screens.displayIdFor(seed) || seed);
                }
                const at = enabledNow.indexOf(targetId);
                if (at >= 0) {
                    if (enabledNow.length <= 1) {
                        blocked = true;
                        return;
                    }
                    enabledNow.splice(at, 1);
                } else {
                    enabledNow.push(targetId);
                }
                prof.enabledScreens = enabledNow;
            });
            if (blocked)
                root.toast("至少需要保留一块显示屏幕");
            return;
        }
        let list = (Array.isArray(root.enabledScreens) ? root.enabledScreens : []).filter(s => available.indexOf(s) >= 0);
        if (list.length === 0) {
            const seed = (root.targetScreen !== "" && available.indexOf(root.targetScreen) >= 0)
                ? root.targetScreen
                : Screens.effectivePrimary;
            if (seed)
                list = [seed];
        }
        const at = list.indexOf(name);
        if (at >= 0) {
            if (list.length <= 1) {
                root.toast("至少需要保留一块显示屏幕");
                return;
            }
            list.splice(at, 1);
        } else {
            list.push(name);
        }
        root.enabledScreens = list;
        if (list.length > 0)
            root.targetScreen = list[0];
        saveTimer.restart();
    }

    readonly property var coreWidgetDefaults: ({ Clock: true, Weather: true, Calendar: true })

    function widgetOn(id) {
        if (root.widgets && typeof root.widgets[id] === "boolean")
            return root.widgets[id];
        return root.coreWidgetDefaults[id] === true;
    }

    function setWidget(id, on) {
        const next = Object.assign({}, root.coreWidgetDefaults, root.widgets || ({}));
        next[id] = !!on;
        root.widgets = next;
        if (on) {
            const ord = Array.isArray(root.widgetOrder) ? root.widgetOrder.slice() : ["Clock", "Weather", "Calendar"];
            if (ord.indexOf(id) < 0) {
                ord.push(id);
                root.widgetOrder = ord;
            }
        }
        saveTimer.restart();
    }

    function widgetSpanFor(id, fallbackSpan) {
        const defSpan = (fallbackSpan >= 1 && fallbackSpan <= 3) ? Math.round(fallbackSpan) : 2;
        const map = root.widgetSpans || ({});
        const v = Number(map[id]);
        if (isFinite(v) && v >= 1 && v <= 3)
            return Math.round(v);
        return defSpan;
    }

    function setWidgetSpan(id, span) {
        const clamped = Math.max(1, Math.min(3, Math.round(Number(span) || 2)));
        const next = Object.assign({}, root.widgetSpans || ({}));
        next[id] = clamped;
        root.widgetSpans = next;
        saveTimer.restart();
    }

    function moveWidget(id, delta, allEnabledIds) {
        const base = Array.isArray(allEnabledIds) && allEnabledIds.length > 0
            ? allEnabledIds.slice()
            : (Array.isArray(root.widgetOrder) ? root.widgetOrder.slice() : ["Clock", "Weather", "Calendar"]);
        const from = base.indexOf(id);
        if (from < 0)
            return;
        const to = Math.max(0, Math.min(base.length - 1, from + delta));
        if (from === to)
            return;
        base.splice(from, 1);
        base.splice(to, 0, id);
        // Preserve disabled widget positions at tail
        const full = base.slice();
        const oldOrd = Array.isArray(root.widgetOrder) ? root.widgetOrder : [];
        for (let i = 0; i < oldOrd.length; i++) {
            if (full.indexOf(oldOrd[i]) < 0)
                full.push(oldOrd[i]);
        }
        root.widgetOrder = full;
        saveTimer.restart();
    }

    function setWeatherCity(cityObj) {
        if (!cityObj || typeof cityObj !== "object")
            return;
        root.weatherCity = {
            name: String(cityObj.name || ""),
            admin: String(cityObj.admin || ""),
            lat: Number(cityObj.lat) || 0,
            lon: Number(cityObj.lon) || 0,
            auto: cityObj.auto === true
        };
        saveTimer.restart();
    }

    function setCornerRadius(value) {
        if (root.shape === "capsule")
            return;
        const clamped = Math.max(0, Math.min(36, Math.round(Number(value) || 0)));
        const next = Object.assign({}, root.defaultShapeRadii, root.shapeCornerRadii || ({}));
        next[root.shape] = clamped;
        root.shapeCornerRadii = next;
        saveTimer.restart();
    }

    function set(key, value) {
        if (key === "cornerRadius") {
            root.setCornerRadius(value);
            return;
        }
        if (key === "morphFeel") {
            const norm = (value === "honey" || value === "bouncy") ? value : "smooth";
            if (root.morphFeel !== norm) {
                root.morphFeel = norm;
                saveTimer.restart();
            }
            ShellBridge.broadcastMorphFeel(norm);
            return;
        }
        if (!root.defaults.hasOwnProperty(key) && key !== "settingsOpen" && key !== "settingsScreen")
            return;
        root[key] = value;
        if (root.defaults.hasOwnProperty(key))
            saveTimer.restart();
    }

    function listPins() {
        if (root.pinsCustom && Array.isArray(root.pinned))
            return root.pinned.slice();
        return (Favorites.resolvedIds || []).slice();
    }

    function isPinned(id) {
        if (root.listPins().indexOf(id) >= 0)
            return true;
        return !root.isGroup(id) && root.groupOf(id) !== "";
    }

    function commitPins(list) {
        root.pinned = list;
        root.pinsCustom = true;
        saveTimer.restart();
    }

    function pin(id) {
        if (!id)
            return;
        const list = root.listPins();
        if (list.indexOf(id) < 0)
            list.push(id);
        root.commitPins(list);
    }

    function unpin(id) {
        if (root.isGroup(id)) {
            root.writeGroup(id, null);
            root.commitPins(root.listPins().filter(item => item !== id));
            return;
        }
        const grp = root.groupOf(id);
        if (grp !== "" && root.listPins().indexOf(id) < 0) {
            root.removeFromGroup(grp, id, false);
            return;
        }
        root.commitPins(root.listPins().filter(item => item !== id));
    }

    function togglePin(id) {
        if (root.isPinned(id))
            root.unpin(id);
        else
            root.pin(id);
    }

    function movePin(id, toIndex) {
        const list = root.listPins();
        const from = list.indexOf(id);
        if (from < 0)
            return;
        const dest = Math.max(0, Math.min(list.length - 1, toIndex));
        if (from === dest)
            return;
        list.splice(from, 1);
        list.splice(dest, 0, id);
        root.commitPins(list);
    }

    function pinAt(id, toIndex) {
        if (!id)
            return;
        let list = root.listPins().filter(item => item !== id);
        const dest = Math.max(0, Math.min(list.length, Math.round(toIndex)));
        list.splice(dest, 0, id);
        root.commitPins(list);
    }

    function moveInGroup(token, fromIdx, toIdx) {
        const apps = root.groupApps(token);
        if (fromIdx < 0 || fromIdx >= apps.length)
            return;
        const dest = Math.max(0, Math.min(apps.length - 1, toIdx));
        if (fromIdx === dest)
            return;
        const item = apps.splice(fromIdx, 1)[0];
        apps.splice(dest, 0, item);
        root.writeGroup(token, { name: root.groupName(token), apps: apps });
        saveTimer.restart();
    }

    function isAppHidden(id) {
        const key = String(id || "").replace(/\.desktop$/, "");
        return Array.isArray(root.hiddenApps) && root.hiddenApps.indexOf(key) >= 0;
    }

    function hideApp(id) {
        const key = String(id || "").replace(/\.desktop$/, "");
        if (!key)
            return;
        const list = Array.isArray(root.hiddenApps) ? root.hiddenApps.slice() : [];
        if (list.indexOf(key) >= 0)
            return;
        list.push(key);
        root.hiddenApps = list;
        saveTimer.restart();
    }

    function unhideApp(id) {
        const key = String(id || "").replace(/\.desktop$/, "");
        root.hiddenApps = (Array.isArray(root.hiddenApps) ? root.hiddenApps : []).filter(x => x !== key);
        saveTimer.restart();
    }

    function clearHiddenApps() {
        root.hiddenApps = [];
        saveTimer.restart();
    }

    function resetPins() {
        root.pinsCustom = false;
        root.pinned = [];
        saveTimer.restart();
    }

    function isSeparator(id) {
        return String(id || "").indexOf("__sep__:") === 0;
    }

    function insertSeparatorAfter(id) {
        const list = root.listPins();
        const at = list.indexOf(id);
        if (at < 0)
            return;
        const token = "__sep__:" + Date.now() + "-" + Math.floor(Math.random() * 1000);
        list.splice(at + 1, 0, token);
        root.commitPins(list);
    }

    function normalizeFolder(path) {
        let p = String(path || "").trim();
        if (p.length > 1 && p.endsWith("/"))
            p = p.slice(0, -1);
        return p;
    }

    function hasFolder(path) {
        const clean = root.normalizeFolder(path);
        return Array.isArray(root.folders) && root.folders.indexOf(clean) >= 0;
    }

    function addFolder(path) {
        const clean = root.normalizeFolder(path);
        if (!clean)
            return;
        const list = Array.isArray(root.folders) ? root.folders.slice() : [];
        if (list.indexOf(clean) >= 0)
            return;
        list.push(clean);
        root.folders = list;
        saveTimer.restart();
    }

    function removeFolder(path) {
        const clean = root.normalizeFolder(path);
        const list = (Array.isArray(root.folders) ? root.folders : []).filter(item => item !== clean);
        root.folders = list;
        saveTimer.restart();
    }

    function toggleFolder(path) {
        if (root.hasFolder(path))
            root.removeFolder(path);
        else
            root.addFolder(path);
    }

    function moveFolder(path, delta) {
        const clean = root.normalizeFolder(path);
        const list = Array.isArray(root.folders) ? root.folders.slice() : [];
        const from = list.indexOf(clean);
        if (from >= 0)
            root.moveFolderTo(clean, from + delta);
    }

    function moveFolderTo(path, toIndex) {
        const clean = root.normalizeFolder(path);
        const list = Array.isArray(root.folders) ? root.folders.slice() : [];
        const from = list.indexOf(clean);
        if (from < 0)
            return;
        const dest = Math.max(0, Math.min(list.length - 1, Math.round(toIndex)));
        if (from === dest)
            return;
        list.splice(from, 1);
        list.splice(dest, 0, clean);
        root.folders = list;
        saveTimer.restart();
    }

    function reset() {
        const d = root.defaults;
        for (const key of root.persistedKeys) {
            if (key === "launchStats")
                continue;
            if (key === "widgets")
                root[key] = Object.assign({}, root.coreWidgetDefaults);
            else if (key === "widgetOrder")
                root[key] = ["Clock", "Weather", "Calendar"];
            else if (key === "weatherCity")
                root[key] = ({ name: "", admin: "", lat: 0, lon: 0, auto: true });
            else if (key === "widgetSpans" || key === "appGroups" || key === "screenPositions"
                    || key === "screenIconSizes" || key === "screenHideModes" || key === "displayProfiles"
                    || key === "popupSizes")
                root[key] = ({});
            else if (key === "shapeCornerRadii")
                root[key] = Object.assign({}, root.defaultShapeRadii);
            else if (key === "pinned" || key === "folders" || key === "enabledScreens" || key === "hiddenApps")
                root[key] = [];
            else
                root[key] = d[key];
        }
        saveTimer.restart();
    }

    function persist() {
        if (!root.ready)
            return;
        const obj = ({});
        for (const key of root.persistedKeys)
            obj[key] = root[key];
        configFile.setText(JSON.stringify(obj, null, 2));
    }

    function flashIoStatus(msg) {
        root.ioStatus = msg;
        ioStatusTimer.restart();
    }

    function exportConfig() {
        root.persist();
        exportProc.running = false;
        exportProc.command = [
            "sh", "-c",
            "SRC=\"$1\"; DEFAULT=\"$HOME/future-dockbar-config.json\"; "
            + "if command -v kdialog >/dev/null 2>&1; then "
            + "DEST=$(kdialog --getsavefilename \"$DEFAULT\" \"*.json\" 2>/dev/null) || exit 2; "
            + "else DEST=\"$DEFAULT\"; fi; "
            + "[ -n \"$DEST\" ] || exit 2; "
            + "cp \"$SRC\" \"$DEST\" && printf '%s' \"$DEST\"",
            "sh", configFile.path
        ];
        exportProc.running = true;
    }

    function importConfig() {
        importProc.running = false;
        importProc.command = [
            "sh", "-c",
            "DEST=\"$1\"; DEFAULT=\"$HOME/future-dockbar-config.json\"; "
            + "if command -v kdialog >/dev/null 2>&1; then "
            + "SRC=$(kdialog --getopenfilename \"$HOME\" \"*.json\" 2>/dev/null) || exit 2; "
            + "else SRC=\"$DEFAULT\"; fi; "
            + "[ -f \"$SRC\" ] || exit 1; "
            + "python3 -m json.tool \"$SRC\" >/dev/null || exit 3; "
            + "cp \"$SRC\" \"$DEST\"",
            "sh", configFile.path
        ];
        importProc.running = true;
    }

    Timer {
        id: ioStatusTimer
        interval: 3200
        onTriggered: root.ioStatus = ""
    }

    Process {
        id: exportProc
        stdout: StdioCollector { id: exportOut }
        onExited: code => {
            if (code === 0)
                root.flashIoStatus("已导出配置: " + exportOut.text.trim());
            else if (code !== 2)
                root.flashIoStatus("导出失败");
        }
    }

    Process {
        id: importProc
        onExited: code => {
            if (code === 0) {
                configFile.reload();
                root.flashIoStatus("已导入配置");
            } else if (code === 3) {
                root.flashIoStatus("配置文件 JSON 格式无效");
            } else if (code !== 2) {
                root.flashIoStatus("导入失败或文件不存在");
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 180
        onTriggered: root.persist()
    }

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/future-shell"
    readonly property string dockConfigPath: configDir + "/dock.json"

    Process {
        running: true
        command: [
            "python3", "-c",
            "import glob, json, os, shutil, sys\n"
            + "dest = sys.argv[1]\n"
            + "os.makedirs(os.path.dirname(dest), exist_ok=True)\n"
            + "if os.path.exists(dest):\n"
            + "    sys.exit(0)\n"
            + "state = os.path.join(os.environ.get('XDG_STATE_HOME') or os.path.join(os.path.expanduser('~'), '.local', 'state'), 'quickshell', 'by-shell')\n"
            + "cnt = lambda d, k: len(d[k]) if isinstance(d.get(k), (list, dict)) else 0\n"
            + "best = None\n"
            + "for p in glob.glob(os.path.join(state, '*', 'config.json')):\n"
            + "    try:\n"
            + "        with open(p, 'r', encoding='utf-8') as f:\n"
            + "            d = json.load(f)\n"
            + "        if not isinstance(d, dict) or not isinstance(d.get('pinned'), list):\n"
            + "            continue\n"
            + "        st = os.stat(p)\n"
            + "        score = (\n"
            + "            bool(d.get('pinsCustom')),\n"
            + "            cnt(d, 'pinned'),\n"
            + "            cnt(d, 'folders'),\n"
            + "            cnt(d, 'launchStats'),\n"
            + "            cnt(d, 'displayProfiles'),\n"
            + "            cnt(d, 'screenIconSizes'),\n"
            + "            st.st_size,\n"
            + "            st.st_mtime,\n"
            + "        )\n"
            + "        if best is None or score > best[0]:\n"
            + "            best = (score, p)\n"
            + "    except Exception:\n"
            + "        pass\n"
            + "if best:\n"
            + "    shutil.copyfile(best[1], dest)\n",
            root.dockConfigPath
        ]
        onExited: configFile.reload()
    }

    FileView {
        id: configFile
        path: root.dockConfigPath
        atomicWrites: true
        printErrors: false

        onLoaded: {
            try {
                const parsed = JSON.parse(this.text());
                if (parsed && typeof parsed === "object") {
                    for (const key of root.persistedKeys) {
                        if (!parsed.hasOwnProperty(key))
                            continue;
                        if ((key === "pinned" || key === "folders" || key === "enabledScreens" || key === "hiddenApps" || key === "widgetOrder")
                                && !Array.isArray(parsed[key]))
                            continue;
                        if ((key === "launchStats" || key === "widgets" || key === "widgetSpans" || key === "weatherCity" || key === "appGroups" || key === "displayProfiles" || key === "popupSizes")
                                && (!parsed[key] || typeof parsed[key] !== "object" || Array.isArray(parsed[key])))
                            continue;
                        if (key === "widgets") {
                            root.widgets = Object.assign({}, root.coreWidgetDefaults, parsed.widgets);
                            continue;
                        }
                        if (key === "screenIconSizes") {
                            if (parsed[key] && typeof parsed[key] === "object" && !Array.isArray(parsed[key])) {
                                const clean = ({});
                                for (const s in parsed[key]) {
                                    const v = Number(parsed[key][s]);
                                    if (isFinite(v) && v >= 40 && v <= 72)
                                        clean[s] = Math.round(v);
                                }
                                root.screenIconSizes = clean;
                            }
                            continue;
                        }
                        if (key === "screenHideModes") {
                            if (parsed[key] && typeof parsed[key] === "object" && !Array.isArray(parsed[key])) {
                                const clean = ({});
                                for (const s in parsed[key]) {
                                    if (root.validHideMode(parsed[key][s]))
                                        clean[s] = parsed[key][s];
                                }
                                root.screenHideModes = clean;
                            }
                            continue;
                        }
                        if (key === "screenPositions") {
                            if (parsed[key] && typeof parsed[key] === "object" && !Array.isArray(parsed[key])) {
                                const clean = ({});
                                for (const s in parsed[key]) {
                                    if (root.validPosition(parsed[key][s]))
                                        clean[s] = parsed[key][s];
                                }
                                root.screenPositions = clean;
                            }
                            continue;
                        }
                        if (key === "shapeCornerRadii") {
                            if (parsed[key] && typeof parsed[key] === "object" && !Array.isArray(parsed[key]))
                                root[key] = Object.assign({}, root.defaultShapeRadii, parsed[key]);
                            continue;
                        }
                        root[key] = parsed[key];
                    }
                    if (!parsed.hasOwnProperty("shapeCornerRadii") && root.shape !== "capsule") {
                        let legacyRadius = null;
                        if (parsed.themeCornerRadii && typeof parsed.themeCornerRadii === "object" && !Array.isArray(parsed.themeCornerRadii)) {
                            const tv = parsed.themeCornerRadii[root.theme];
                            if (typeof tv === "number" && isFinite(tv))
                                legacyRadius = tv;
                        }
                        if (legacyRadius === null && typeof parsed.cornerRadius === "number" && isFinite(parsed.cornerRadius))
                            legacyRadius = parsed.cornerRadius;
                        if (legacyRadius !== null) {
                            const migrated = Object.assign({}, root.defaultShapeRadii);
                            migrated[root.shape] = Math.max(0, Math.min(36, Math.round(legacyRadius)));
                            root.shapeCornerRadii = migrated;
                        }
                    }
                    // Unified M3 Expressive surface system: migrate legacy theme values to "md3"
                    root.theme = "md3";
                    if (!parsed.hasOwnProperty("hideMode") && parsed.autoHide === true)
                        root.hideMode = "auto";
                    if (!parsed.hasOwnProperty("enabledScreens") && root.targetScreen !== "")
                        root.enabledScreens = [root.targetScreen];
                    root.iconSpacing = Math.max(4, Math.min(18, Math.round(Number(root.iconSpacing) || 8)));
                    root.glassOpacity = Math.max(0.55, Math.min(1.0, Number(root.glassOpacity) || 1.0));
                    if (root.runningMode !== "all" && root.runningMode !== "unpinned-and-grouped" && root.runningMode !== "unpinned")
                        root.runningMode = "unpinned-and-grouped";
                    if (root.morphFeel !== "smooth" && root.morphFeel !== "honey" && root.morphFeel !== "bouncy")
                        root.morphFeel = "smooth";
                    ShellBridge.broadcastMorphFeel(root.morphFeel);
                }
            } catch (e) {
                console.warn("future-dock: config parse failed:", e);
            }
            root.ready = true;
            root.maybeMigrateDisplayProfile();
        }

        onLoadFailed: root.ready = true
    }

    function maybeMigrateDisplayProfile() {
        if (!root.ready || !Screens.probeReady)
            return;
        if (Object.keys(root.displayProfiles || ({})).length > 0)
            return;
        const key = Screens.topologyKey;
        if (!key)
            return;
        const posMap = root.screenPositions || ({});
        const szMap = root.screenIconSizes || ({});
        const hideMap = root.screenHideModes || ({});
        const hasLegacy = Object.keys(posMap).length > 0
            || Object.keys(szMap).length > 0
            || Object.keys(hideMap).length > 0
            || root.screenMode !== "all"
            || (Array.isArray(root.enabledScreens) && root.enabledScreens.length > 0);
        if (!hasLegacy)
            return;
        const names = Screens.screenNames || [];
        const prof = {
            positions: ({}),
            iconSizes: ({}),
            hideModes: ({}),
            screenMode: root.screenMode
        };
        for (let i = 0; i < names.length; i++) {
            const sname = names[i];
            const did = Screens.displayIdFor(sname) || sname;
            if (root.validPosition(posMap[sname]))
                prof.positions[did] = posMap[sname];
            if (isFinite(Number(szMap[sname])) && Number(szMap[sname]) >= 40)
                prof.iconSizes[did] = Math.round(Number(szMap[sname]));
            if (root.validHideMode(hideMap[sname]))
                prof.hideModes[did] = hideMap[sname];
        }
        if (Array.isArray(root.enabledScreens) && root.enabledScreens.length > 0) {
            const mapped = [];
            for (let i = 0; i < root.enabledScreens.length; i++) {
                const sn = root.enabledScreens[i];
                const did = Screens.displayIdFor(sn) || sn;
                if (mapped.indexOf(did) < 0)
                    mapped.push(did);
            }
            prof.enabledScreens = mapped;
        }
        const next = Object.assign({}, root.displayProfiles || ({}));
        next[key] = prof;
        root.displayProfiles = next;
        // Clear flat legacy per-name overrides so new unseen display topologies start clean.
        root.screenPositions = ({});
        root.screenIconSizes = ({});
        root.screenHideModes = ({});
        saveTimer.restart();
    }

    Connections {
        target: Screens
        function onProbeReadyChanged() { root.maybeMigrateDisplayProfile(); }
    }

    Connections {
        target: ShellBridge
        function onMorphFeelChangedExternally(feel) {
            if ((feel === "smooth" || feel === "honey" || feel === "bouncy") && root.morphFeel !== feel) {
                root.morphFeel = feel;
                if (root.ready)
                    saveTimer.restart();
            }
        }
    }
}
