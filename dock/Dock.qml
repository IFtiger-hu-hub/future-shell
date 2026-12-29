import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "../tray/theme"
import "../shared"

PanelWindow {
    id: dock

    required property var modelData
    screen: modelData

    readonly property string screenName: screen ? screen.name : ""
    readonly property bool configSettled: Config.ready && Screens.probeReady && Tasks.ready
    readonly property string edge: {
        Config.position;
        Config.screenPositions;
        Config.displayProfiles;
        Screens.topologyKey;
        Screens.outputUuids;
        return Config.positionFor(dock.screenName);
    }
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property int targetIconSize: {
        Config.iconSize;
        Config.screenIconSizes;
        Config.displayProfiles;
        Screens.topologyKey;
        Screens.outputUuids;
        return Config.iconSizeFor(dock.screenName);
    }
    readonly property int iconSize: {
        const base = dock.targetIconSize;
        if (!Config.overflowAutoShrink || dock.maxBody <= 0)
            return base;
        const favs = dock.pinnedIds || [];
        let pinApps = 0;
        let pinSeps = 0;
        for (let i = 0; i < favs.length; i++) {
            if (Config.isSeparator(favs[i]))
                pinSeps++;
            else
                pinApps++;
        }
        const slots = (Config.showLauncher ? 1 : 0) + pinApps + dock.runLive + dock.folderLive + (Config.showTrash ? 1 : 0) + 1;
        const autoSeps = (dock.beforePins ? 1 : 0) + (dock.beforeRunning ? 1 : 0) + (dock.beforeWidgets ? 1 : 0) + (dock.beforeTail ? 1 : 0);
        const est = slots * (base + Config.iconSpacing) + pinSeps * 20 + autoSeps * 16 + dock.effectiveWidgetSpanUnits * (base + Config.iconSpacing) + 32;
        if (est <= dock.maxBody)
            return base;
        return Math.max(28, Math.floor(base * Math.max(0.55, dock.maxBody / est)));
    }
    // Width-budget auto-degradation for widgets (computed from unscaled base icon size to avoid binding loops).
    readonly property int widgetSpanBudget: {
        const base = Config.iconSize;
        const step = Math.max(1, base + Config.iconSpacing);
        const favs = dock.pinnedIds || [];
        let pinApps = 0;
        let pinSeps = 0;
        for (let i = 0; i < favs.length; i++) {
            if (Config.isSeparator(favs[i]))
                pinSeps++;
            else
                pinApps++;
        }
        const slots = (Config.showLauncher ? 1 : 0) + pinApps + dock.runLive + dock.folderLive + (Config.showTrash ? 1 : 0) + 1;
        const autoSeps = (dock.beforePins ? 1 : 0) + (dock.beforeRunning ? 1 : 0) + (dock.beforeWidgets ? 1 : 0) + (dock.beforeTail ? 1 : 0);
        const fixedEst = slots * step + pinSeps * 20 + autoSeps * 16 + 32;
        const remain = dock.maxBody - fixedEst;
        return Math.max(0, Math.floor(remain / step));
    }
    readonly property var effectiveWidgetSpans: {
        Widgets.available;
        Config.widgetSpans;
        const ids = dock.widgetIds || [];
        if (ids.length === 0)
            return ({});
        return Widgets.resolveSpanMap(ids, dock.widgetSpanBudget > 0 ? dock.widgetSpanBudget : ids.length);
    }
    readonly property int effectiveWidgetSpanUnits: {
        const map = dock.effectiveWidgetSpans || ({});
        const ids = dock.widgetIds || [];
        let sum = 0;
        for (let i = 0; i < ids.length; i++) {
            const wid = ids[i];
            sum += (map[wid] !== undefined) ? map[wid] : Config.widgetSpanFor(wid, Widgets.defaultSpanFor(wid));
        }
        return sum;
    }
    readonly property string hideMode: {
        Config.hideMode;
        Config.screenHideModes;
        Config.displayProfiles;
        Screens.topologyKey;
        Screens.outputUuids;
        return Config.hideModeFor(dock.screenName);
    }
    readonly property int plateHeight: iconSize + 20
    readonly property int cellHeight: plateHeight
    readonly property int iconProtrusion: Config.hoverMagnify
        ? Math.ceil(Math.max(0, iconSize * Math.max(0, Config.hoverScale - 1) - 10))
        : 0
    readonly property int headroom: Config.hoverMagnify
        ? Math.ceil(iconSize * Math.max(0, Config.hoverScale - 1) + 48)
        : (vertical ? 64 : 44)
    readonly property int iconPopupGap: Config.popupAnim === "cellsplit" ? 18 : Math.max(16, iconProtrusion + 12)
    readonly property int peek: 4
    readonly property bool flush: Config.shape === "inverted" || Config.shape === "square"
    readonly property bool autoHideMode: hideMode !== "always"
    // Auto-hide, dodge modes, and the two flush shapes sit on the screen edge.
    readonly property int edgeGap: (autoHideMode || flush) ? 0 : Config.bottomMargin
    readonly property int barWindowHeight: plateHeight + headroom + edgeGap + 12
    readonly property real plateRadius: Config.shape === "capsule"
            ? plateHeight / 2
            : Math.min(Config.cornerRadius, plateHeight / 2)
    readonly property real flare: {
        if (Config.shape !== "inverted")
            return 0;
        const room = Math.max(0, plateHeight - plateRadius - 2);
        return Math.max(0, Math.min(Config.cornerRadius, room));
    }

    readonly property var pinnedIds: {
        Favorites.resolvedIds;
        Config.pinsCustom;
        Config.pinned;
        if (Config.pinsCustom && Array.isArray(Config.pinned))
            return Config.pinned;
        return Favorites.resolvedIds;
    }
    readonly property int screenSpan: vertical ? (screen ? screen.height : 800) : (screen ? screen.width : 1280)
    readonly property int maxBody: Math.max(plateHeight + 48, screenSpan - 24)
    readonly property int edgePad: 16
    readonly property real headSpan: headRow.contentSpan
    readonly property real tailSpan: tailRow.contentSpan
    readonly property real totalContentSpan: headSpan + row.contentSpan + tailSpan
    readonly property real naturalBody: Math.max(plateHeight, totalContentSpan + edgePad * 2)
    readonly property real bodyWidth: Math.min(maxBody, naturalBody)
    readonly property bool overflowing: naturalBody > maxBody + 1
    readonly property real midViewportSpan: overflowing
        ? Math.max(iconSize, bodyWidth - headSpan - tailSpan - edgePad * 2)
        : row.contentSpan
    readonly property real scrollMax: overflowing
        ? Math.max(0, row.contentSpan - midViewportSpan)
        : 0
    readonly property real headStart: overflowing
        ? edgePad
        : Math.round((bodyWidth - totalContentSpan) / 2)
    property real scroll: 0
    property real scrollGoal: 0
    property bool reordering: false
    readonly property var runningIds: {
        Tasks.revision;
        Config.showRunning;
        Config.runningMode;
        Config.filterByScreen;
        Config.filterByDesktop;
        Config.filterByActivity;
        Config.appGroups;
        pinnedIds;
        if (!Config.showRunning)
            return [];
        const pinByKey = ({});
        const groupedPinned = ({});
        const directPinned = ({});
        const grouped = Config.allGroupedApps();
        for (let i = 0; i < grouped.length; i++) {
            const k = Tasks.key(grouped[i]);
            groupedPinned[k] = true;
            if (!pinByKey[k])
                pinByKey[k] = grouped[i];
        }
        const favs = pinnedIds || [];
        for (let i = 0; i < favs.length; i++) {
            if (Config.isSeparator(favs[i]) || Config.isGroup(favs[i]))
                continue;
            const k = Tasks.key(favs[i]);
            directPinned[k] = true;
            pinByKey[k] = favs[i];
        }
        const mode = Config.runningMode || "unpinned-and-grouped";
        const out = [];
        const keys = Tasks.runningKeysFor(dock.screen);
        for (let i = 0; i < keys.length; i++) {
            const key = keys[i];
            if (mode === "unpinned" && (directPinned[key] || groupedPinned[key]))
                continue;
            if (mode === "unpinned-and-grouped" && directPinned[key])
                continue;
            out.push(pinByKey[key] || key);
        }
        return out;
    }
    readonly property var widgetIds: Widgets.enabledIds
    readonly property var folderIds: Config.folders || []
    readonly property bool beforePins: Config.showLauncher && (pinLive + runLive + widgetLive + folderLive) > 0
    readonly property bool beforeRunning: pinLive > 0 && runLive > 0
    readonly property bool beforeWidgets: widgetLive > 0 && (pinLive + runLive) > 0
    readonly property bool beforeFolders: folderLive > 0 && (pinLive + runLive + widgetLive) > 0
    readonly property bool beforeTail: (pinLive + runLive + widgetLive + folderLive) > 0

    property real pointerX: -10000
    // Pointer mapped back into the unmagnified layout, so icon sizes don't
    // chase their own shifting centers.
    property real restPointer: -10000
    property real pointerScreen: -10000
    property real lensAmount: 0
    property real lensRampFrom: 0
    property real lensRampTarget: 0
    property real lensRampElapsed: 0
    property real lensRampDuration: 0
    property bool labelReady: false
    // Disable fisheye icon magnification cleanly whenever any cell-split popup is open or closing
    readonly property Item lockedMagnifyAnchor: null
    readonly property bool magnifyActive: overIcons
        && Config.hoverMagnify && !popupOpen && !overlayBusy && !reordering && revealed
    readonly property bool overIcons: clusterHover.hovered
    property bool overPreview: false
    property bool overFolder: false
    property bool overGroup: false
    property bool overWidget: false
    property Item hoverCandidate: null
    property bool menuOpen: false
    property double lastPopupSwitchMs: 0
    property double lastWheelSwitchMs: 0
    property string menuAppId: ""
    property string menuKind: ""
    property Item menuAnchor: null
    property int menuSeq: 0
    property var menuSnap: null
    property bool previewOpen: false
    property bool previewPinned: false
    property string previewAppId: ""
    property Item previewAnchor: null
    property var previewSnap: null
    property bool launcherOpen: false
    property bool launcherCustomAnchor: false
    property string launcherCustomEdge: ""
    property real launcherCustomRim: -1
    property real launcherCustomAlong: -1
    property real launcherCustomBarStart: 0
    property real launcherCustomBarSpan: 0
    property real launcherCustomBarRadius: 26
    property var launcherSnap: null
    property var settingsSnap: null
    property bool folderOpen: false
    property bool folderPinned: false
    property string folderPath: ""
    property Item folderAnchor: null
    property var folderSnap: null
    property bool groupOpen: false
    property bool groupPinned: false
    property string groupToken: ""
    property Item groupAnchor: null
    property var groupSnap: null
    property bool widgetOpen: false
    property bool widgetPinned: false
    onWidgetOpenChanged: if (!widgetOpen) widgetPinned = false
    property string activeWidgetId: ""
    property Item widgetAnchor: null
    property var widgetSnap: null
    readonly property bool hasHoverPopup: (previewOpen && !previewPinned)
        || (folderOpen && !folderPinned)
        || (groupOpen && !groupPinned)
    readonly property bool hasGlidablePopup: previewOpen || folderOpen || groupOpen
    readonly property bool hasBlockingModal: menuOpen || launcherOpen || settingsHere || (widgetOpen && !widgetPinned)
    // Drag-to-merge (experimental groups)
    property int mergeCandidate: -1
    property int mergeIndex: -1
    property bool overlayBusy: false
    readonly property Item launcherAnchor: launcherIcon
    readonly property Item settingsAnchor: settingsIcon
    readonly property real dockRimCoord: {
        const screenW = screen ? screen.width : dock.width;
        const screenH = screen ? screen.height : dock.height;
        if (edge === "top")
            return plateTop + plateH;
        if (edge === "left")
            return plateLeft + plateW;
        if (edge === "right")
            return (screenW - dock.width) + plateLeft;
        return (screenH - dock.height) + plateTop;
    }
    readonly property bool trayLauncherActive: launcherOpen && launcherCustomAnchor
    onTrayLauncherActiveChanged: ThemeState.setTrayLauncherHold(dock.screenName, dock.trayLauncherActive)
    onLauncherOpenChanged: {
        if (launcherOpen)
            DockBus.activeLauncherScreen = dock.screenName;
        else if (DockBus.activeLauncherScreen === dock.screenName)
            DockBus.activeLauncherScreen = "";
    }

    property bool trashArmed: false
    property Item tipIcon: null
    property string tipShown: ""
    property real lastTipX: 0
    property real lastTipY: 0
    property bool revealed: true
    readonly property real edgeTarget: revealed ? (plateHeight + edgeGap) : peek
    property bool settled: false
    property bool slotsReady: false
    property bool layoutLive: false
    property int settlingSlots: 0
    property int magnifyingSlots: 0
    property int layoutTick: 0
    property int pinLive: 0
    property int runLive: 0
    property int widgetLive: 0
    property int folderLive: 0
    property int dragFromIndex: -1
    property int dragToIndex: -1
    property real dragSlotWidth: 0
    property bool dragFromRun: false
    property bool dragFromFolder: false
    property bool dragPinArmed: false
    property bool ipcReveal: false
    property bool dropHint: false
    property Item dropTargetIcon: null

    Connections {
        target: DockBus
        function onInvoked(action, target) {
            if (action === "dismiss-all") {
                dock.dismissPopups();
                dock.ipcReveal = false;
                return;
            }
            if (!DockBus.targets(target, dock.screenName))
                return;
            if (action === "launcher") {
                dock.ipcReveal = true;
                ipcRevealTimer.restart();
                dock.toggleLauncher();
            } else if (action === "close-launcher") {
                dock.launcherOpen = false;
            } else if (action === "launcher-at") {
                dock.openLauncherAt(
                    DockBus.pendingLauncherEdge,
                    DockBus.pendingLauncherRim,
                    DockBus.pendingLauncherAlong,
                    DockBus.pendingLauncherBarStart,
                    DockBus.pendingLauncherBarSpan,
                    DockBus.pendingLauncherBarRadius
                );
            } else if (action === "settings") {
                dock.toggleSettings();
            } else if (action === "settings-open") {
                if (!dock.settingsHere)
                    dock.toggleSettings();
            } else if (action === "reveal") {
                dock.ipcReveal = true;
                ipcRevealTimer.restart();
            } else if (action === "dismiss") {
                dock.dismissPopups();
                dock.ipcReveal = false;
            } else if (action === "folder") {
                dock.ipcReveal = true;
                ipcRevealTimer.restart();
                Qt.callLater(() => dock.openFolderPath(DockBus.pendingArg));
            } else if (action === "group") {
                dock.ipcReveal = true;
                ipcRevealTimer.restart();
                Qt.callLater(() => dock.openGroupByName(DockBus.pendingArg));
            } else if (action === "slot") {
                dock.ipcReveal = true;
                ipcRevealTimer.restart();
                Qt.callLater(() => dock.activateSlot(parseInt(DockBus.pendingArg, 10)));
            } else if (action === "widget") {
                dock.ipcReveal = true;
                ipcRevealTimer.restart();
                Qt.callLater(() => dock.openWidgetById(DockBus.pendingArg));
            }
        }
    }

    Timer {
        id: ipcRevealTimer
        interval: 3000
        onTriggered: dock.ipcReveal = false
    }

    function allSlotItems() {
        const out = [];
        const secs = [headRow, row, tailRow];
        for (let i = 0; i < secs.length; i++) {
            const kids = secs[i] ? secs[i].children : [];
            for (let j = 0; j < kids.length; j++)
                out.push(kids[j]);
        }
        return out;
    }

    function sectionRestSpan(container) {
        let sum = 0;
        const kids = container ? container.children : [];
        for (let i = 0; i < kids.length; i++) {
            const s = kids[i];
            if (!s || !s.visible)
                continue;
            const cw = dock.vertical ? s.height : s.width;
            if (!(cw > 0))
                continue;
            sum += s.restWidth !== undefined ? s.restWidth : cw;
        }
        return sum;
    }

    function sectionPointerToRest(container, px) {
        const base = (container && container.restBaseOffset !== undefined) ? container.restBaseOffset : 0;
        let current = 0;
        let rest = 0;
        const kids = container ? container.children : [];
        for (let i = 0; i < kids.length; i++) {
            const s = kids[i];
            if (!s || !s.visible)
                continue;
            const cw = dock.vertical ? s.height : s.width;
            if (!(cw > 0))
                continue;
            const rw = s.restWidth !== undefined ? s.restWidth : cw;
            if (px <= current + cw) {
                const t = cw > 0 ? (px - current) / cw : 0;
                return base + rest + Math.max(0, Math.min(1, t)) * rw;
            }
            current += cw;
            rest += rw;
        }
        return base + rest;
    }

    function hitAnyIcon(cx, cy) {
        const items = allSlotItems();
        for (let i = 0; i < items.length; i++) {
            const k = items[i];
            if (!k || !k.visible || k.leaving || k.isManualSep || k.kind === "settings")
                continue;
            if (k.parent === row && dock.overflowing) {
                const sp = cluster.mapToItem(scrollClip, cx, cy);
                if (sp.x < 0 || sp.x > scrollClip.width || sp.y < 0 || sp.y > scrollClip.height)
                    continue;
            }
            const lp = cluster.mapToItem(k, cx, cy);
            if (lp.x >= 0 && lp.x <= k.width && lp.y >= 0 && lp.y <= k.height)
                return true;
        }
        return false;
    }

    function findDropIcon(vx, vy) {
        const kids = allSlotItems();
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            if (!k || !k.visible || k.leaving || !k.handleDrop)
                continue;
            if (!(k.isApp || k.isGroup || k.kind === "folder" || k.kind === "trash"))
                continue;
            if (k.parent === row && dock.overflowing) {
                const sp = viewport.mapToItem(scrollClip, vx, vy);
                if (sp.x < 0 || sp.x > scrollClip.width || sp.y < 0 || sp.y > scrollClip.height)
                    continue;
            }
            const lp = viewport.mapToItem(k, vx, vy);
            if (dock.vertical) {
                if (lp.x >= -6 && lp.x <= k.width + 6 && lp.y >= 0 && lp.y <= k.height)
                    return k;
            } else {
                if (lp.x >= 0 && lp.x <= k.width && lp.y >= -6 && lp.y <= k.height + 6)
                    return k;
            }
        }
        return null;
    }

    function updateExternalDrop(vx, vy) {
        const next = dock.findDropIcon(vx, vy);
        if (next === dock.dropTargetIcon)
            return;
        dock.dropTargetIcon = next;
        springDropTimer.stop();
        if (next && (next.kind === "folder" || (next.isApp && next.windows > 0)))
            springDropTimer.restart();
    }

    Timer {
        id: springDropTimer
        interval: 520
        onTriggered: {
            if (!dock.dropHint || !dock.dropTargetIcon)
                return;
            if (dock.dropTargetIcon.kind === "folder")
                dock.openFolder(dock.dropTargetIcon);
            else if (dock.dropTargetIcon.isApp && dock.dropTargetIcon.windows > 0)
                Tasks.raiseApp(dock.dropTargetIcon.taskKey);
        }
    }

    // Dropped onto empty dock space: .desktop files pin, directories become
    // quick folders, anything else is ignored.
    function acceptDrop(urls) {
        const paths = [];
        let pinned = 0;
        for (let i = 0; i < urls.length; i++) {
            const u = String(urls[i] || "");
            if (u.endsWith(".desktop")) {
                const slash = u.lastIndexOf("/");
                const base = (slash >= 0 ? u.slice(slash + 1) : u).slice(0, -".desktop".length);
                if (base) {
                    Config.pin(base);
                    pinned++;
                }
                continue;
            }
            if (u.startsWith("file://")) {
                try {
                    paths.push(decodeURIComponent(u.slice("file://".length)));
                } catch (e) {
                    paths.push(u.slice("file://".length));
                }
            }
        }
        if (pinned > 0)
            Config.toast(pinned > 1 ? ("已固定 " + pinned + " 个应用") : "已固定到程序坞");
        if (paths.length > 0) {
            dirProbe.running = false;
            dirProbe.command = ["python3", "-c",
                "import os, sys\nfor p in sys.argv[1:]:\n    if os.path.isdir(p):\n        print(p)\n"].concat(paths);
            dirProbe.running = true;
        }
    }

    Process {
        id: dirProbe
        stdout: StdioCollector {
            onStreamFinished: {
                const dirs = this.text.split("\n").map(s => s.trim()).filter(s => s !== "");
                for (let i = 0; i < dirs.length; i++)
                    Config.addFolder(dirs[i]);
                if (dirs.length > 0)
                    Config.toast("已添加快捷文件夹");
            }
        }
    }
    readonly property bool settingsHere: Config.settingsOpen && Config.settingsScreen === screenName
    onSettingsHereChanged: {
        if (settingsHere && (!settingsSnap || !settingsSnap.valid || settingsSnap.edge !== dock.edge))
            settingsSnap = captureAnchor(settingsIcon);
    }
    readonly property bool popupOpen: menuOpen || settingsHere || previewOpen || launcherOpen || folderOpen || groupOpen || widgetOpen
    readonly property string activePopupId: {
        if (settingsHere) return "settings";
        if (launcherOpen) return "launcher";
        if (widgetOpen) return "widget:" + activeWidgetId;
        if (folderOpen) return "folder";
        if (groupOpen) return "group";
        if (previewOpen) return "preview";
        if (menuOpen) return "menu";
        return "";
    }
    onPopupOpenChanged: {
        popupSwitchHoldTimer.restart();
        if (popupOpen) {
            hideTimer.stop();
            showTimer.stop();
            revealed = true;
            ShellBridge.claimSurface("dock", dock.activePopupId, dock.screenName);
        } else {
            if (ShellBridge.activeSurfaceOwner === "dock" && (ShellBridge.activeSurfaceScreen === "" || ShellBridge.activeSurfaceScreen === dock.screenName))
                ShellBridge.releaseSurface("dock", "");
        }
    }
    onActivePopupIdChanged: {
        if (popupOpen && activePopupId !== "")
            ShellBridge.claimSurface("dock", activePopupId, dock.screenName);
    }
    Connections {
        target: ShellBridge
        function onSurfacePreempted(prevOwner, prevId, newOwner, newId) {
            const preemptedByTray = prevOwner === "dock" && newOwner !== "dock";
            const preemptedByOtherScreen = prevOwner === "dock" && newOwner === "dock" && ShellBridge.activeSurfaceScreen !== "" && ShellBridge.activeSurfaceScreen !== dock.screenName;
            if ((preemptedByTray || preemptedByOtherScreen) && dock.popupOpen)
                dock.dismissPopups();
        }
    }
    onGroupPinnedChanged: if (groupPinned) {
        popupSwitchHoldTimer.restart();
        hideTimer.stop();
        showTimer.stop();
        revealed = true;
    }
    onFolderPinnedChanged: if (folderPinned) {
        popupSwitchHoldTimer.restart();
        hideTimer.stop();
        showTimer.stop();
        revealed = true;
    }
    onPreviewPinnedChanged: if (previewPinned) {
        popupSwitchHoldTimer.restart();
        hideTimer.stop();
        showTimer.stop();
        revealed = true;
    }
    Timer {
        id: popupSwitchHoldTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (!dock.wantShow && dock.autoHideMode && !dock.popupOpen && !dock.overlayBusy) {
                if (Config.hideDelay <= 0)
                    dock.revealed = false;
                else {
                    hideTimer.interval = Config.hideDelay;
                    hideTimer.restart();
                }
            }
        }
    }
    readonly property string previewIcon: {
        const entry = Favorites.lookup(previewAppId) || Tasks.resolveEntry(previewAppId);
        const sources = Icons.forEntry(entry);
        return sources.length > 0 ? sources[0] : "";
    }
    readonly property string previewAppName: {
        const entry = Favorites.lookup(previewAppId) || Tasks.resolveEntry(previewAppId);
        return entry && entry.name ? entry.name : previewAppId;
    }
    readonly property var dockScreenRect: {
        const sx = screen ? screen.x : 0;
        const sy = screen ? screen.y : 0;
        const sw = screen ? screen.width : 1280;
        const sh = screen ? screen.height : 800;
        const span = plateHeight + edgeGap;
        const along = Math.max(plateHeight, bodyWidth);
        if (edge === "top")
            return { x: sx + Math.round((sw - along) / 2), y: sy, w: along, h: span };
        if (edge === "left")
            return { x: sx, y: sy + Math.round((sh - along) / 2), w: span, h: along };
        if (edge === "right")
            return { x: sx + sw - span, y: sy + Math.round((sh - along) / 2), w: span, h: along };
        return { x: sx + Math.round((sw - along) / 2), y: sy + sh - span, w: along, h: span };
    }
    readonly property bool fullscreenBlocked: Config.fullscreenInhibit && !popupOpen && !overlayBusy && Tasks.hasFullscreenOn(screen)
    readonly property bool dodged: {
        Tasks.revision;
        dock.hideMode;
        return Tasks.shouldDodge(screen, dock.hideMode, dockScreenRect);
    }
    readonly property bool wantShow: !fullscreenBlocked && (
        !dodged || overIcons || overPreview || overFolder || overGroup || overWidget || settingsHere || menuOpen || previewOpen || launcherOpen || folderOpen || groupOpen || widgetOpen || overlayBusy || popupSwitchHoldTimer.running || reordering || ipcReveal || dropHint
    )
    readonly property bool tipBlocked: menuOpen || previewOpen || folderOpen || groupOpen || widgetOpen || launcherOpen || settingsHere || overlayBusy
    readonly property string tipText: (tipIcon && overIcons && !tipBlocked) ? tipIcon.tipText : ""
    readonly property var tipPos: {
        if (!tipIcon)
            return null;
        const pt = tipIcon.iconEdgePoint;
        tipIcon.x;
        tipIcon.y;
        return tipIcon.mapToItem(surface, pt.x, pt.y);
    }
    readonly property var menuItems: {
        menuOpen;
        menuKind;
        menuAppId;
        trashArmed;
        Tasks.revision;
        Launch.hasDiscreteGpu;
        if (!menuOpen)
            return [];
        if (menuKind === "dock") {
            return [
                { id: "dock-settings", label: "打开程序坞设置", icon: "sliders" },
                { id: "dock-launcher", label: "打开应用启动器", icon: "apps" },
                { id: "div-dock", divider: true },
                { id: "dock-lock", label: Config.lockLayout ? "解锁程序坞布局" : "锁定程序坞布局", icon: Config.lockLayout ? "refresh" : "sliders" },
                { id: "dock-toggle-hide", label: dock.hideMode === "always" ? "当前屏设为自动隐藏" : "当前屏设为始终显示", icon: "eye" }
            ];
        }
        if (menuKind === "launcher") {
            return [
                { id: "launcher-open", label: "打开应用启动器", icon: "apps" },
                { id: "launcher-hide", label: "隐藏启动器图标", icon: "eye" }
            ];
        }
        if (menuKind === "folder") {
            return [
                { id: "folder-open", label: "在文件管理器中打开", icon: "external" },
                { id: "folder-terminal", label: "在终端中打开", icon: "terminal" },
                { id: "folder-copypath", label: "复制路径", icon: "list" },
                { id: "folder-properties", label: "属性", icon: "info" },
                { id: "div-folder", divider: true },
                { id: "folder-remove", label: "从程序坞移除文件夹", icon: "trash", destructive: true }
            ];
        }
        if (menuKind === "group") {
            return [
                { id: "group-open", label: "打开分组", icon: "apps" },
                { id: "group-dissolve", label: "解散分组", icon: "refresh" },
                { id: "div-group", divider: true },
                { id: "group-remove", label: "从程序坞移除分组", icon: "trash", destructive: true }
            ];
        }
        if (Config.isSeparator(menuAppId)) {
            return [
                { id: "remove-sep", label: "移除分隔符", icon: "close", destructive: true }
            ];
        }
        if (menuKind === "trash") {
            return [
                { id: "trash-open", label: "打开废纸篓", icon: "trash" },
                { id: "trash-empty", label: trashArmed ? "确认清倒" : "清倒废纸篓", icon: "trash", destructive: trashArmed, keepOpen: !trashArmed, badge: trashArmed ? "再次点击" : "" }
            ];
        }
        if (menuKind === "widget") {
            Config.widgetSpans;
            Config.widgetOrder;
            const curSpan = Config.widgetSpanFor(menuAppId, Widgets.defaultSpanFor(menuAppId));
            const enabledList = Widgets.enabledIds || [];
            const idx = enabledList.indexOf(menuAppId);
            const wItems = [];
            if (Widgets.hasPopupFor(menuAppId))
                wItems.push({ id: "widget-open", label: "展开" + Widgets.titleFor(menuAppId) + "面板", icon: "external" });
            wItems.push({
                id: "widget-span",
                label: "卡片规格",
                icon: "layout",
                children: [
                    { id: "widget-span:1", label: "1×1 紧凑 (单图标)", icon: curSpan === 1 ? "check" : "" },
                    { id: "widget-span:2", label: "2×1 标准 (2 图标 + 1 间距)", icon: curSpan === 2 ? "check" : "" },
                    { id: "widget-span:3", label: "3×1 宽幅 (3 图标 + 2 间距)", icon: curSpan === 3 ? "check" : "" }
                ]
            });
            if (enabledList.length > 1) {
                if (idx > 0)
                    wItems.push({ id: "widget-prev", label: dock.vertical ? "向上移动" : "向左移动", icon: dock.vertical ? "chevronUp" : "chevronLeft" });
                if (idx >= 0 && idx < enabledList.length - 1)
                    wItems.push({ id: "widget-next", label: dock.vertical ? "向下移动" : "向右移动", icon: dock.vertical ? "chevronDown" : "chevronRight" });
            }
            wItems.push({ id: "div-widget", divider: true });
            wItems.push({ id: "widget-manage", label: "管理小组件...", icon: "sliders" });
            wItems.push({ id: "widget-hide", label: "从程序坞隐藏", icon: "eye", destructive: true });
            return wItems;
        }
        const items = [{ id: "open", label: "打开", icon: "external" }];
        const windows = Tasks.windowCount(menuAppId);
        if (windows > 1)
            items.push({ id: "overview", label: "窗口概览", icon: "windows" });
        if (windows > 0)
            items.push({ id: "new", label: "新窗口", icon: "plus" });
        const entry = Favorites.lookup(menuAppId) || Tasks.resolveEntry(menuAppId);
        if (Launch.hasDiscreteGpu && entry)
            items.push({ id: "launch-dgpu", label: "使用独立显卡运行", icon: "rocket" });

        if (entry && entry.actions && entry.actions.length > 0) {
            const actChildren = [];
            const cap = Math.min(8, entry.actions.length);
            for (let i = 0; i < cap; i++) {
                const act = entry.actions[i];
                if (act && act.name)
                    actChildren.push({ id: "action:" + i, label: String(act.name), icon: "chevronRight", actionIdx: i });
            }
            if (actChildren.length > 0)
                items.push({ id: "app-actions", label: "应用操作", icon: "apps", children: actChildren });
        }

        if (windows > 0) {
            const flags = Tasks.windowFlags(menuAppId);
            const winOps = [
                { id: "win-minimize", label: Tasks.isAllMinimized(menuAppId) ? "恢复全部窗口" : "最小化全部窗口", icon: Tasks.isAllMinimized(menuAppId) ? "arrowUp" : "minus" },
                { id: "win-shade", label: "折叠 / 展开窗口", icon: "chevronUp" },
                { id: "win-maximize", label: Tasks.isMaximized(menuAppId) ? "取消最大化" : "最大化窗口", icon: "windows" },
                { id: "win-keep-above", label: Tasks.isKeepAbove(menuAppId) ? "取消置顶" : "窗口置顶", icon: "pin" },
                { id: "win-keep-below", label: (flags && flags.keepBelow) ? "取消置底" : "窗口置底", icon: "chevronDown" },
                { id: "win-fullscreen", label: (flags && flags.fullScreen) ? "退出全屏" : "全屏显示", icon: "monitor" }
            ];
            items.push({ id: "win-ops", label: "窗口操作", icon: "windows", children: winOps });
            const deskChildren = Tasks.desktopChildren(flags);
            if (deskChildren.length > 0)
                items.push({ id: "to-desktop", label: "移至桌面", icon: "windows", children: deskChildren });
            const actChildren2 = Tasks.activityChildren(flags);
            if (actChildren2.length > 0)
                items.push({ id: "to-activity", label: "移至活动", icon: "sparkles", children: actChildren2 });
        }

        items.push({ id: "div-pin", divider: true });
        const pinned = Config.isPinned(menuAppId);
        items.push({ id: "pin", label: pinned ? "从程序坞移除" : "固定到程序坞", icon: "pin" });
        if (pinned && menuAnchor && menuAnchor.slotKind === "pin")
            items.push({ id: "add-sep", label: "在右侧添加分隔符", icon: "plus" });

        const recents = Recents.forApp(menuAppId);
        if (recents.length > 0) {
            const recChildren = [];
            for (let i = 0; i < recents.length; i++)
                recChildren.push({ id: "recent:" + i, label: recents[i].title, icon: "clock", url: recents[i].url });
            items.push({ id: "app-recents", label: "最近打开", icon: "clock", children: recChildren });
        }
        if (windows > 0) {
            items.push({ id: "div-quit", divider: true });
            items.push({ id: "quit", label: "退出", icon: "close", destructive: true });
        }
        return items;
    }

    function fishDurationMs(sizeDelta) {
        return Math.floor(1 + 42 * Math.log(1 + Math.abs(sizeDelta) / 2));
    }

    function fishTransition(from, to, elapsed, duration) {
        const t = duration > 0 ? Math.max(0, Math.min(1, elapsed / duration)) : 1;
        return from + (to - from) * (0.5 - 0.5 * Math.cos(Math.PI * t));
    }

    function fishDisplacement(distance, radius, amplitude) {
        const clamped = Math.max(-1, Math.min(1, distance / radius));
        return amplitude * Math.sin(clamped * Math.PI * 0.5);
    }

    function syncRestPointerFromScreen() {
        if (pointerScreen < -5000)
            return;
        const vpt = dock.vertical
            ? surface.mapToItem(viewport, 0, dock.pointerScreen)
            : surface.mapToItem(viewport, dock.pointerScreen, 0);
        const vp = dock.vertical ? vpt.y : vpt.x;
        dock.pointerX = vp;
        const headEnd = dock.headStart + dock.headSpan;
        const midEnd = headEnd + dock.midViewportSpan;
        if (vp <= headEnd) {
            dock.restPointer = dock.sectionPointerToRest(headRow, vp - dock.headStart);
        } else if (vp >= midEnd) {
            dock.restPointer = dock.sectionPointerToRest(tailRow, vp - midEnd);
        } else {
            const mp = vp - headEnd + (dock.overflowing ? dock.scroll : 0);
            dock.restPointer = dock.sectionPointerToRest(row, mp);
        }
    }

    onMagnifyActiveChanged: {
        if (Config.magnifyStyle === "sine") {
            lensRampFrom = lensAmount;
            lensRampTarget = magnifyActive ? 1 : 0;
            lensRampElapsed = 0;
            lensRampDuration = fishDurationMs(
                (dock.iconSize + Config.iconSpacing) * Math.max(0.05, Config.hoverScale - 1) * (lensRampTarget - lensRampFrom)
            ) / 1000.0;
            if (magnifyActive)
                labelDelayTimer.restart();
            else {
                labelDelayTimer.stop();
                labelReady = false;
            }
        } else {
            lensAmount = magnifyActive ? 1 : 0;
            lensRampElapsed = 0;
            lensRampDuration = 0;
            labelDelayTimer.stop();
            labelReady = magnifyActive;
        }
    }

    Connections {
        target: Config
        function onMagnifyStyleChanged() {
            dock.lensRampElapsed = 0;
            dock.lensRampDuration = 0;
            dock.lensAmount = dock.magnifyActive ? 1 : 0;
            dock.labelReady = dock.magnifyActive;
            if (!dock.overIcons) {
                dock.pointerScreen = -10000;
                dock.restPointer = -10000;
            }
        }
    }

    Timer {
        id: labelDelayTimer
        interval: 150
        onTriggered: dock.labelReady = true
    }

    FrameAnimation {
        running: Config.magnifyStyle === "sine" && dock.lensRampElapsed < dock.lensRampDuration
        onTriggered: {
            const dt = Math.max(0, frameTime > 0 ? frameTime : 0.016);
            dock.lensRampElapsed = Math.min(dock.lensRampDuration, dock.lensRampElapsed + dt);
            dock.lensAmount = dock.fishTransition(dock.lensRampFrom, dock.lensRampTarget, dock.lensRampElapsed, dock.lensRampDuration);
            if (dock.lensRampElapsed >= dock.lensRampDuration && !dock.overIcons && !dock.lockedMagnifyAnchor) {
                dock.pointerScreen = -10000;
                dock.restPointer = -10000;
            }
        }
    }

    onLockedMagnifyAnchorChanged: {
        if (lockedMagnifyAnchor) {
            if (!overIcons)
                restPointer = lockedMagnifyAnchor.restCenter;
        } else if (!overIcons && Config.magnifyStyle !== "sine") {
            pointerScreen = -10000;
            restPointer = -10000;
        }
    }

    function scaleForRest(restCenter, slotRestWidth) {
        if (popupOpen || overlayBusy)
            return 1;
        if (Config.magnifyStyle === "sine") {
            if (!Config.hoverMagnify || menuOpen || settingsHere || launcherOpen || reordering || lensAmount <= 0.0005 || restPointer < -5000)
                return 1;
            const tile = (slotRestWidth && slotRestWidth > 0) ? slotRestWidth : (dock.iconSize + Config.iconSpacing);
            const radius = Math.max(tile * 1.2, tile * Config.waveSpread);
            const peak = Math.max(1, Math.min(2, Config.hoverScale));
            const denom = 2 * Math.sin((Math.PI * tile) / (4 * radius));
            if (!(denom > 0.0001))
                return 1;
            const amplitude = (peak - 1) * tile * lensAmount / denom;
            const d = restCenter - restPointer;
            return 1 + Math.max(0, (fishDisplacement(d + tile * 0.5, radius, amplitude)
                - fishDisplacement(d - tile * 0.5, radius, amplitude)) / tile);
        }
        if (!magnifyActive)
            return 1;
        const dist = Math.abs(restPointer - restCenter);
        const range = (dock.iconSize + Config.iconSpacing) * Config.waveSpread;
        if (dist >= range || range <= 0)
            return 1;
        const t = dist / range;
        const raised = 0.5 * (1 + Math.cos(Math.PI * t));
        return 1 + Math.pow(raised, 0.72) * (Config.hoverScale - 1);
    }

    function toggleSettings() {
        lastPopupSwitchMs = Date.now();
        if (settingsHere) {
            menuOpen = false;
            previewOpen = false;
            previewPinned = false;
            launcherOpen = false;
            folderOpen = false;
            folderPinned = false;
            groupOpen = false;
            groupPinned = false;
            widgetOpen = false;
            Config.set("settingsOpen", false);
            return;
        }
        settingsSnap = captureAnchor(settingsIcon);
        Config.settingsScreen = screenName;
        Config.set("settingsOpen", true);
        menuOpen = false;
        previewOpen = false;
        previewPinned = false;
        launcherOpen = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        Widgets.rescan();
    }

    function toggleLauncher() {
        lastPopupSwitchMs = Date.now();
        if (launcherOpen && launcherCustomAnchor) {
            launcherCustomAnchor = false;
            launcherSnap = captureAnchor(launcherIcon);
            menuOpen = false;
            previewOpen = false;
            previewPinned = false;
            folderOpen = false;
            folderPinned = false;
            groupOpen = false;
            groupPinned = false;
            widgetOpen = false;
            hoverPreviewTimer.stop();
            hoverCloseTimer.stop();
            if (settingsHere)
                Config.set("settingsOpen", false);
            return;
        }
        if (launcherOpen) {
            launcherOpen = false;
            return;
        }
        launcherCustomAnchor = false;
        launcherSnap = captureAnchor(launcherIcon);
        launcherOpen = true;
        menuOpen = false;
        previewOpen = false;
        previewPinned = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openLauncherAt(customEdge, rimCoord, alongCoord, barStart, barSpan, barRadius) {
        lastPopupSwitchMs = Date.now();
        const targetEdge = customEdge || "right";
        if (launcherOpen && launcherCustomAnchor && launcherCustomEdge === targetEdge) {
            launcherOpen = false;
            return;
        }
        launcherCustomEdge = targetEdge;
        launcherCustomRim = rimCoord;
        launcherCustomAlong = alongCoord;
        launcherCustomBarStart = barStart || 0;
        launcherCustomBarSpan = barSpan || 0;
        launcherCustomBarRadius = barRadius > 0 ? barRadius : 26;
        launcherCustomAnchor = true;
        launcherSnap = {
            valid: true,
            custom: true,
            edge: targetEdge,
            rim: rimCoord,
            along: alongCoord,
            barStart: barStart || 0,
            barSpan: barSpan || 0,
            barThickness: 52,
            barRadius: barRadius > 0 ? barRadius : 26
        };
        launcherOpen = true;
        menuOpen = false;
        previewOpen = false;
        previewPinned = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openGroup(icon, pinned) {
        if (!icon)
            return;
        const pin = pinned !== false;
        lastPopupSwitchMs = Date.now();
        if (groupOpen && groupToken === icon.appId) {
            if (!pin) {
                hoverCloseTimer.stop();
                return;
            }
            if (!groupPinned) {
                groupPinned = true;
                hoverCloseTimer.stop();
                return;
            }
            groupOpen = false;
            groupPinned = false;
            return;
        }
        hoverCloseTimer.stop();
        hoverPreviewTimer.stop();
        groupAnchor = icon;
        groupSnap = captureAnchor(icon);
        groupToken = icon.appId;
        groupPinned = pin;
        folderPinned = false;
        previewPinned = false;
        tipIcon = null;
        groupOpen = true;
        menuOpen = false;
        previewOpen = false;
        launcherOpen = false;
        folderOpen = false;
        widgetOpen = false;
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openFolder(icon, pinned) {
        if (!icon)
            return;
        const pin = pinned !== false;
        lastPopupSwitchMs = Date.now();
        if (folderOpen && folderPath === icon.appId) {
            if (!pin) {
                hoverCloseTimer.stop();
                return;
            }
            if (!folderPinned) {
                folderPinned = true;
                hoverCloseTimer.stop();
                return;
            }
            folderOpen = false;
            folderPinned = false;
            return;
        }
        hoverCloseTimer.stop();
        hoverPreviewTimer.stop();
        folderAnchor = icon;
        folderSnap = captureAnchor(icon);
        folderPath = icon.appId;
        folderPinned = pin;
        groupPinned = false;
        previewPinned = false;
        tipIcon = null;
        folderOpen = true;
        menuOpen = false;
        previewOpen = false;
        launcherOpen = false;
        groupOpen = false;
        widgetOpen = false;
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function toggleWidgetPopup(hostItem, wid) {
        if (!hostItem || !wid)
            return;
        lastPopupSwitchMs = Date.now();
        if (widgetOpen && activeWidgetId === wid) {
            widgetOpen = false;
            return;
        }
        if (!Widgets.hasPopupFor(wid))
            return;
        hoverCloseTimer.stop();
        hoverPreviewTimer.stop();
        widgetAnchor = hostItem;
        widgetSnap = captureAnchor(hostItem);
        activeWidgetId = wid;
        folderPinned = false;
        groupPinned = false;
        previewPinned = false;
        tipIcon = null;
        widgetOpen = true;
        menuOpen = false;
        previewOpen = false;
        launcherOpen = false;
        folderOpen = false;
        groupOpen = false;
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openWidgetById(wid) {
        const want = String(wid || "").trim();
        const kids = allSlotItems();
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            if (k && k.kind === "widget" && !k.leaving && (want === "" || k.widgetId === want)) {
                toggleWidgetPopup(k, k.widgetId);
                return;
            }
        }
        Config.toast("程序坞中没有启用该小组件");
    }

    function openGroupByName(name) {
        const want = String(name || "").trim();
        const kids = allSlotItems();
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            if (k && k.isGroup && !k.leaving && (want === "" || Config.groupName(k.appId) === want)) {
                if (!(groupOpen && groupToken === k.appId))
                    openGroup(k);
                return;
            }
        }
        Config.toast("程序坞中没有这个分组");
    }

    function openFolderPath(path) {
        const want = Config.normalizeFolder(String(path || "").replace(/^~/, Quickshell.env("HOME")));
        const kids = allSlotItems();
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            if (k && k.kind === "folder" && k.appId === want && !k.leaving) {
                if (!(folderOpen && folderPath === want))
                    openFolder(k);
                return;
            }
        }
        Config.toast("程序坞中没有这个文件夹");
    }

    function activateSlot(oneBased) {
        if (!(oneBased >= 1))
            return;
        const favs = dock.pinnedIds || [];
        let seen = 0;
        let targetId = "";
        for (let i = 0; i < favs.length; i++) {
            if (Config.isSeparator(favs[i]))
                continue;
            seen++;
            if (seen === oneBased) {
                targetId = String(favs[i]);
                break;
            }
        }
        if (!targetId) {
            Config.toast("第 " + oneBased + " 个固定槽位为空");
            return;
        }
        const kids = allSlotItems();
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i];
            if (k && k.slotKind === "pin" && k.appId === targetId && !k.leaving) {
                k.activate();
                return;
            }
        }
    }

    function showOverview(appId, screen) {
        const handles = appId ? Tasks.windowHandles(appId, screen) : [];
        dock.overviewFallbackPending = false;
        overviewProc.running = false;
        if (handles.length > 0) {
            const quoted = handles.map(h => "'" + String(h).replace(/\\/g, "\\\\").replace(/'/g, "\\'") + "'");
            dock.overviewFallbackPending = true;
            overviewProc.command = [
                "gdbus", "call", "--session",
                "--dest", "org.kde.KWin",
                "--object-path", "/org/kde/KWin/Effect/WindowView1",
                "--method", "org.kde.KWin.Effect.WindowView1.activate",
                "[" + quoted.join(", ") + "]"
            ];
            overviewProc.running = true;
            return;
        }
        overviewProc.command = ["/usr/bin/qdbus6", "org.kde.kglobalaccel", "/component/kwin", "invokeShortcut", "Overview"];
        overviewProc.running = true;
    }

    function beginDrag(icon) {
        if (!icon)
            return;
        reordering = true;
        menuOpen = false;
        previewOpen = false;
        previewPinned = false;
        launcherOpen = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        clearMerge();
        dragSlotWidth = icon.slotRest;
        if (icon.slotKind === "run") {
            if (Config.isPinned(icon.appId))
                return;
            dragFromRun = true;
            dragFromFolder = false;
            dragPinArmed = false;
            dragFromIndex = -1;
            dragToIndex = pinModel.count;
            return;
        }
        if (icon.slotKind === "folder") {
            dragFromRun = false;
            dragFromFolder = true;
            dragPinArmed = false;
            dragFromIndex = indexOfSlot(folderModel, icon.appId);
            dragToIndex = dragFromIndex;
            return;
        }
        dragFromRun = false;
        dragFromFolder = false;
        dragPinArmed = false;
        dragFromIndex = indexOfSlot(pinModel, icon.appId);
        dragToIndex = dragFromIndex;
    }

    function clearMerge() {
        mergeCandidate = -1;
        mergeIndex = -1;
        mergeTimer.stop();
    }

    function mergeableAt(idx) {
        if (idx < 0 || idx >= pinModel.count)
            return false;
        const row = pinModel.get(idx);
        return !!row && !row.slotLeaving && !Config.isSeparator(String(row.slotId));
    }

    Timer {
        id: mergeTimer
        interval: 380
        onTriggered: {
            if (dock.reordering && dock.mergeCandidate >= 0)
                dock.mergeIndex = dock.mergeCandidate;
        }
    }

    function updateDrag(icon) {
        if (!icon)
            return;
        const pitch = Math.max(28, dragSlotWidth);
        if (dragFromRun) {
            if (icon.dragOutArmed) {
                dragPinArmed = false;
                return;
            }
            const delta = dock.vertical ? icon.dragDy : icon.dragDx;
            if (delta < -pitch * 0.45) {
                dragPinArmed = true;
                const fromEnd = Math.max(0, Math.round((-delta - pitch * 0.45) / pitch));
                dragToIndex = Math.max(0, Math.min(pinModel.count, pinModel.count - fromEnd));
            } else {
                dragPinArmed = false;
                dragToIndex = pinModel.count;
            }
            return;
        }
        if (dragFromFolder) {
            if (dragFromIndex < 0)
                return;
            if (icon.dragOutArmed) {
                dragToIndex = -1;
                return;
            }
            const oFolder = (dock.vertical ? icon.dragDy : icon.dragDx) / pitch;
            dragToIndex = Math.max(0, Math.min(folderModel.count - 1, dragFromIndex + Math.round(oFolder)));
            return;
        }
        if (dragFromIndex < 0)
            return;
        if (icon.dragOutArmed) {
            dragToIndex = -1;
            return;
        }
        const o = (dock.vertical ? icon.dragDy : icon.dragDx) / pitch;
        const maxIdx = pinModel.count - 1;
        if (!Config.experimentalGroups || !icon.isApp) {
            clearMerge();
            dragToIndex = Math.max(0, Math.min(maxIdx, dragFromIndex + Math.round(o)));
            return;
        }
        // Hysteresis: the icon under the pointer stays put while the pointer
        // is over its centre, so it can become a merge target; neighbours
        // only slide once the pointer moves past that centre zone.
        const zone = 0.28;
        const to = o > 0
            ? dragFromIndex + Math.max(0, Math.floor(o - zone))
            : dragFromIndex - Math.max(0, Math.floor(-o - zone));
        dragToIndex = Math.max(0, Math.min(maxIdx, to));
        const n = Math.round(o);
        const k = dragFromIndex + n;
        if (n !== 0 && Math.abs(o - n) < zone && mergeableAt(k)) {
            if (mergeCandidate !== k) {
                mergeCandidate = k;
                mergeIndex = -1;
                mergeTimer.restart();
            }
        } else if (mergeCandidate !== -1) {
            clearMerge();
        }
    }

    function dragShiftFor(idx, slotKind) {
        if (!reordering)
            return 0;
        const kind = slotKind || "pin";
        if (dragFromRun)
            return (kind === "pin" && dragPinArmed && idx >= dragToIndex) ? dragSlotWidth : 0;
        if (dragFromFolder) {
            if (kind !== "folder" || dragFromIndex < 0)
                return 0;
            if (dragToIndex < 0)
                return idx > dragFromIndex ? -dragSlotWidth : 0;
            if (dragFromIndex < dragToIndex)
                return (idx > dragFromIndex && idx <= dragToIndex) ? -dragSlotWidth : 0;
            if (dragFromIndex > dragToIndex)
                return (idx >= dragToIndex && idx < dragFromIndex) ? dragSlotWidth : 0;
            return 0;
        }
        if (kind !== "pin" || dragFromIndex < 0)
            return 0;
        if (dragToIndex < 0)
            return idx > dragFromIndex ? -dragSlotWidth : 0;
        if (dragFromIndex < dragToIndex)
            return (idx > dragFromIndex && idx <= dragToIndex) ? -dragSlotWidth : 0;
        if (dragFromIndex > dragToIndex)
            return (idx >= dragToIndex && idx < dragFromIndex) ? dragSlotWidth : 0;
        return 0;
    }

    function finishDrag(icon) {
        const fromRun = dragFromRun;
        const fromFolder = dragFromFolder;
        const pinArmed = dragPinArmed;
        const from = dragFromIndex;
        const to = dragToIndex;
        const merge = mergeIndex;
        const armed = icon && icon.dragOutArmed;
        clearMerge();
        dragFromRun = false;
        dragFromFolder = false;
        dragPinArmed = false;
        dragFromIndex = -1;
        dragToIndex = -1;
        dragSlotWidth = 0;
        reordering = false;
        if (!icon)
            return;
        if (fromRun) {
            if (pinArmed && icon.isApp) {
                Config.pinAt(icon.appId, to);
                Config.toast("已固定到程序坞");
            }
            return;
        }
        if (fromFolder) {
            if (armed) {
                Config.removeFolder(icon.appId);
                Config.toast("已从程序坞移除文件夹");
            } else if (from >= 0 && to >= 0 && from !== to) {
                Config.moveFolderTo(icon.appId, to);
            }
            return;
        }
        if (armed) {
            Config.unpin(icon.appId);
            return;
        }
        if (merge >= 0 && merge < pinModel.count && icon.isApp) {
            const target = String(pinModel.get(merge).slotId);
            const wasGroup = Config.isGroup(target);
            if (Config.mergeIntoGroup(icon.appId, target) !== "")
                Config.toast(wasGroup ? "已加入「" + Config.groupName(target) + "」" : "已合并为新分组");
            return;
        }
        if (from >= 0 && to >= 0 && from !== to) {
            const targetRow = pinModel.get(to);
            const list = Config.listPins();
            let dest = to;
            if (targetRow) {
                const mapped = list.indexOf(String(targetRow.slotId));
                if (mapped >= 0)
                    dest = mapped;
            }
            Config.movePin(icon.appId, dest);
        }
    }

    function stayingIds(model) {
        const out = [];
        for (let i = 0; i < model.count; i++) {
            const row = model.get(i);
            if (row && !row.slotLeaving)
                out.push(String(row.slotId));
        }
        return out;
    }

    function sameList(a, b) {
        if (!a || !b || a.length !== b.length)
            return false;
        for (let i = 0; i < a.length; i++) {
            if (String(a[i]) !== String(b[i]))
                return false;
        }
        return true;
    }

    function indexOfSlot(model, id) {
        const key = String(id);
        for (let i = 0; i < model.count; i++) {
            if (String(model.get(i).slotId) === key)
                return i;
        }
        return -1;
    }

    // Keep a row on screen until its width has eased to nothing, so neighbors
    // slide instead of jumping into the gap.
    function syncSlots(model, desired, bucket) {
        const want = [];
        const list = desired || [];
        for (let i = 0; i < list.length; i++) {
            const id = String(list[i] ?? "");
            if (id !== "")
                want.push(id);
        }
        if (bucket === "pin")
            pinLive = want.length;
        else if (bucket === "run")
            runLive = want.length;
        else if (bucket === "folder")
            folderLive = want.length;
        else
            widgetLive = want.length;
        if (sameList(stayingIds(model), want))
            return;
        const keep = {};
        for (let i = 0; i < want.length; i++)
            keep[want[i]] = true;
        for (let i = 0; i < model.count; i++) {
            const row = model.get(i);
            const leave = !keep[String(row.slotId)];
            if (Boolean(row.slotLeaving) !== leave)
                model.setProperty(i, "slotLeaving", leave);
        }
        for (let d = 0; d < want.length; d++) {
            if (indexOfSlot(model, want[d]) >= 0)
                continue;
            let at = 0;
            if (d > 0) {
                const prev = indexOfSlot(model, want[d - 1]);
                at = prev >= 0 ? prev + 1 : model.count;
            }
            model.insert(at, { slotId: want[d], slotLeaving: false });
        }
        if (!sameList(stayingIds(model), want)) {
            let last = -1;
            for (let d = 0; d < want.length; d++) {
                const from = indexOfSlot(model, want[d]);
                if (from < 0)
                    continue;
                const to = last + 1;
                if (from !== to)
                    model.move(from, to, 1);
                last = to;
            }
        }
    }

    function releaseSlot(kind, id) {
        const model = kind === "run" ? runModel : (kind === "widget" ? widgetModel : (kind === "folder" ? folderModel : pinModel));
        const at = indexOfSlot(model, id);
        if (at < 0)
            return;
        if (model.get(at).slotLeaving)
            model.remove(at, 1);
    }

    // cluster.x/y are read so popups follow the dock. Returns full-screen
    // coordinates for DockOverlay.
    function popupPoint(item) {
        dock.height;
        dock.width;
        cluster.x;
        cluster.y;
        if (!item)
            return Qt.point(0, 0);
        const pt = item.iconEdgePoint;
        const local = item.mapToItem(surface, pt.x, pt.y);
        const screenW = screen ? screen.width : dock.width;
        const screenH = screen ? screen.height : dock.height;
        if (dock.edge === "top" || dock.edge === "left")
            return Qt.point(local.x, local.y);
        if (dock.edge === "right")
            return Qt.point((screenW - dock.width) + local.x, local.y);
        return Qt.point(local.x, (screenH - dock.height) + local.y);
    }

    function liveAnchorPoint(item) {
        dock.height;
        dock.width;
        cluster.x;
        cluster.y;
        headRow.x;
        headRow.y;
        scrollClip.x;
        scrollClip.y;
        row.x;
        row.y;
        tailRow.x;
        tailRow.y;
        if (!item)
            return Qt.point(0, 0);
        item.x;
        item.y;
        item.width;
        item.height;
        const local = item.mapToItem(surface, item.width * 0.5, item.height * 0.5);
        const screenW = screen ? screen.width : dock.width;
        const screenH = screen ? screen.height : dock.height;
        if (dock.edge === "top" || dock.edge === "left")
            return Qt.point(local.x, local.y);
        if (dock.edge === "right")
            return Qt.point((screenW - dock.width) + local.x, local.y);
        return Qt.point(local.x, (screenH - dock.height) + local.y);
    }

    function captureAnchor(item) {
        const fallbackAlong = vertical
            ? (plateTop + plateH * 0.5)
            : (plateLeft + plateW * 0.5);
        let along = fallbackAlong;
        let iconSpan = dock.iconSize;
        if (item === dockMenuAnchor) {
            iconSpan = Math.max(24, Math.round(dock.iconSize * 0.76));
        } else if (item && item.baseIconSize > 0) {
            iconSpan = item.baseIconSize;
        } else if (item && item.visible && item.width >= 8 && item.height >= 8) {
            iconSpan = Math.min(dock.iconSize * 1.4, vertical ? item.height : item.width);
        }
        if (item && item.visible && item.width >= 1 && item.height >= 1) {
            const p = liveAnchorPoint(item);
            const v = vertical ? p.y : p.x;
            if (isFinite(v) && v > 0)
                along = v;
        }
        return {
            valid: true,
            custom: false,
            edge: dock.edge,
            along: along,
            rim: -1,
            iconSpan: iconSpan,
            barStart: vertical ? plateTop : plateLeft,
            barSpan: vertical ? plateH : plateW,
            barThickness: plateHeight,
            barRadius: plateRadius
        };
    }

    function hoverCloseTimerStop() {
        hoverCloseTimer.stop();
    }

    function dismissPopups() {
        menuOpen = false;
        previewOpen = false;
        previewPinned = false;
        launcherOpen = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        trashArmed = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openDockMenu(px, py) {
        lastPopupSwitchMs = Date.now();
        dockMenuAnchor.x = Math.max(0, Math.min(cluster.width - 2, px));
        dockMenuAnchor.y = Math.max(0, Math.min(cluster.height - 2, py));
        menuAppId = "";
        menuKind = "dock";
        menuAnchor = dockMenuAnchor;
        menuSnap = captureAnchor(dockMenuAnchor);
        menuSeq++;
        trashArmed = false;
        tipIcon = null;
        menuOpen = true;
        previewOpen = false;
        previewPinned = false;
        launcherOpen = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openMenu(icon) {
        lastPopupSwitchMs = Date.now();
        if (icon.kind === "trash")
            TrashBin.refresh();
        else if (icon.isApp)
            Recents.touch();
        menuAppId = icon.appId;
        menuKind = icon.isGroup ? "group" : icon.kind;
        menuAnchor = icon;
        menuSnap = captureAnchor(icon);
        menuSeq++;
        trashArmed = false;
        tipIcon = null;
        menuOpen = true;
        previewOpen = false;
        previewPinned = false;
        launcherOpen = false;
        folderOpen = false;
        folderPinned = false;
        groupOpen = false;
        groupPinned = false;
        widgetOpen = false;
        hoverPreviewTimer.stop();
        hoverCloseTimer.stop();
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function openPreview(icon, pinned) {
        if (!icon)
            return;
        lastPopupSwitchMs = Date.now();
        hoverCloseTimer.stop();
        previewAnchor = icon;
        previewSnap = captureAnchor(icon);
        previewAppId = icon.taskKey || Tasks.key(icon.appId);
        previewPinned = pinned !== false;
        folderPinned = false;
        groupPinned = false;
        tipIcon = null;
        previewOpen = true;
        menuOpen = false;
        launcherOpen = false;
        folderOpen = false;
        groupOpen = false;
        widgetOpen = false;
        if (settingsHere)
            Config.set("settingsOpen", false);
    }

    function hoverTargetKind(icon) {
        if (!icon)
            return "";
        if (icon.kind === "folder")
            return "folder";
        if (icon.isGroup)
            return "group";
        if (Config.hoverPreview && icon.isApp && icon.windows > 0)
            return "preview";
        return "";
    }

    function openHoverTarget(icon, kind) {
        if (kind === "folder")
            openFolder(icon, folderOpen && folderPinned);
        else if (kind === "group")
            openGroup(icon, groupOpen && groupPinned);
        else if (kind === "preview")
            openPreview(icon, previewOpen && previewPinned);
    }

    function scheduleHoverClose() {
        if (!overIcons)
            hoverCandidate = null;
        if (!hasHoverPopup || (overIcons && hoverCandidate))
            return;
        if (overPreview || overFolder || overGroup)
            return;
        hoverCloseTimer.interval = 260;
        hoverCloseTimer.restart();
    }

    function onIconHovered(icon, hovered) {
        if (hovered) {
            hoverCloseTimer.stop();
            const kind = (!hasBlockingModal && !reordering) ? hoverTargetKind(icon) : "";
            if (kind !== "") {
                hoverCandidate = icon;
                if (hasGlidablePopup)
                    openHoverTarget(icon, kind);
                else
                    hoverPreviewTimer.restart();
            } else {
                hoverCandidate = null;
                hoverPreviewTimer.stop();
                scheduleHoverClose();
            }
            return;
        }
        if (hoverCandidate === icon) {
            hoverCandidate = null;
            hoverPreviewTimer.stop();
        }
        scheduleHoverClose();
    }

    onOverPreviewChanged: {
        if (overPreview)
            hoverCloseTimer.stop();
        else
            scheduleHoverClose();
    }
    onOverFolderChanged: {
        if (overFolder)
            hoverCloseTimer.stop();
        else
            scheduleHoverClose();
    }
    onOverGroupChanged: {
        if (overGroup)
            hoverCloseTimer.stop();
        else
            scheduleHoverClose();
    }

    function runAction(item) {
        const id = (item && typeof item === "object") ? String(item.id || "") : String(item || "");
        if (!id)
            return;
        if (id === "trash-empty" && !trashArmed) {
            trashArmed = true;
            return;
        }
        const app = menuAppId;
        const recentUrl = (item && item.url) ? String(item.url) : "";
        const actionIdx = (item && item.actionIdx !== undefined) ? item.actionIdx : -1;
        trashArmed = false;
        if (id === "open") {
            const count = Tasks.windowCount(app);
            if (count > 1 && Config.multiWindow !== "overview") {
                openPreview(menuAnchor, true);
                return;
            }
            menuOpen = false;
            if (count > 1)
                showOverview(app, null);
            else if (count > 0)
                Tasks.activate(app);
            else {
                const entry = Favorites.lookup(app) || Tasks.resolveEntry(app);
                if (entry)
                    Launch.entry(entry);
            }
            return;
        }
        menuOpen = false;
        if (id === "new") {
            if (!Tasks.launchNew(app)) {
                const entry = Favorites.lookup(app) || Tasks.resolveEntry(app);
                if (entry)
                    Launch.entry(entry);
            }
        } else if (id === "launch-dgpu") {
            const entry = Favorites.lookup(app) || Tasks.resolveEntry(app);
            if (entry) {
                Config.recordLaunch(entry.id || app);
                Launch.entryOnDiscreteGpu(entry);
            }
        } else if (id === "overview") {
            showOverview(app, null);
        } else if (id === "pin") {
            Config.togglePin(app);
        } else if (id === "add-sep") {
            Config.insertSeparatorAfter(app);
        } else if (id === "remove-sep") {
            Config.unpin(app);
        } else if (id.indexOf("action:") === 0 && actionIdx >= 0) {
            const entry = Favorites.lookup(app) || Tasks.resolveEntry(app);
            if (entry && entry.actions && entry.actions[actionIdx])
                Launch.action(entry.actions[actionIdx], entry);
        } else if (id === "win-minimize") {
            const restoring = Tasks.isAllMinimized(app);
            Tasks.setAllMinimized(app, !restoring);
            if (restoring)
                Tasks.setAllShaded(app, false, dock.screen);
        } else if (id === "win-shade") {
            Tasks.toggleShade(app);
        } else if (id === "win-maximize") {
            Tasks.toggleMaximized(app);
        } else if (id === "win-keep-above") {
            Tasks.toggleKeepAbove(app);
        } else if (id === "win-keep-below") {
            Tasks.toggleKeepBelow(app);
        } else if (id === "win-fullscreen") {
            Tasks.toggleFullScreen(app);
        } else if (item && item.desktopId !== undefined) {
            Tasks.moveToDesktop(app, item.desktopId);
        } else if (item && item.activityId !== undefined) {
            Tasks.moveToActivity(app, item.activityId);
        } else if (id.indexOf("recent:") === 0 && recentUrl !== "") {
            Recents.open(app, recentUrl);
        } else if (id === "quit") {
            Tasks.closeAll(app);
        } else if (id === "trash-open") {
            TrashBin.open();
        } else if (id === "trash-empty") {
            TrashBin.emptyTrash();
        } else if (id === "launcher-open") {
            toggleLauncher();
        } else if (id === "launcher-hide") {
            Config.set("showLauncher", false);
        } else if (id === "dock-settings") {
            toggleSettings();
        } else if (id === "dock-launcher") {
            toggleLauncher();
        } else if (id === "dock-lock") {
            Config.set("lockLayout", !Config.lockLayout);
            Config.toast(Config.lockLayout ? "已锁定程序坞布局" : "已解锁程序坞布局");
        } else if (id === "dock-toggle-hide") {
            const next = dock.hideMode === "always" ? "auto" : "always";
            Config.setScreenHideMode(dock.screenName, next);
            Config.toast(next === "always" ? "当前屏幕已设为始终显示" : "当前屏幕已设为自动隐藏");
        } else if (id === "folder-open") {
            if (app)
                Launch.openUrl(app);
        } else if (id === "folder-remove") {
            Config.removeFolder(app);
        } else if (id === "group-open") {
            if (menuAnchor)
                openGroup(menuAnchor);
        } else if (id === "group-dissolve") {
            Config.dissolveGroup(app);
            Config.toast("已解散分组");
        } else if (id === "group-remove") {
            Config.unpin(app);
        } else if (id === "folder-terminal") {
            FileActions.terminal(app);
        } else if (id === "folder-copypath") {
            FileActions.copyPath(app);
            Config.toast("已复制路径");
        } else if (id === "folder-properties") {
            FileActions.properties(app);
        } else if (id === "widget-open") {
            if (menuAnchor)
                toggleWidgetPopup(menuAnchor, app);
        } else if (id.indexOf("widget-span:") === 0) {
            const sp = parseInt(id.slice("widget-span:".length), 10);
            if (sp >= 1 && sp <= 3) {
                Config.setWidgetSpan(app, sp);
                Config.toast("已设为 " + sp + "×1 规格");
            }
        } else if (id === "widget-prev") {
            Config.moveWidget(app, -1, Widgets.enabledIds);
        } else if (id === "widget-next") {
            Config.moveWidget(app, 1, Widgets.enabledIds);
        } else if (id === "widget-manage") {
            Config.settingsPage = "content";
            if (!settingsHere)
                toggleSettings();
        } else if (id === "widget-hide") {
            if (widgetOpen && activeWidgetId === app)
                widgetOpen = false;
            Config.setWidget(app, false);
            Config.toast("已隐藏" + Widgets.titleFor(app) + "小组件");
        }
    }

    onPinnedIdsChanged: if (slotsReady) syncSlots(pinModel, pinnedIds, "pin")
    onRunningIdsChanged: if (slotsReady) syncSlots(runModel, runningIds, "run")
    onWidgetIdsChanged: {
        if (widgetOpen && (widgetIds || []).indexOf(activeWidgetId) < 0)
            widgetOpen = false;
        if (slotsReady)
            syncSlots(widgetModel, widgetIds, "widget");
    }
    onFolderIdsChanged: if (slotsReady) syncSlots(folderModel, folderIds, "folder")

    onConfigSettledChanged: {
        if (configSettled) {
            hideTimer.stop();
            showTimer.stop();
            revealed = !autoHideMode || wantShow;
            Qt.callLater(() => { dock.settled = true; });
        }
    }

    Component.onCompleted: {
        ThemeState.setTrayLauncherHold(dock.screenName, dock.trayLauncherActive);
        syncSlots(pinModel, pinnedIds, "pin");
        syncSlots(runModel, runningIds, "run");
        syncSlots(widgetModel, widgetIds, "widget");
        syncSlots(folderModel, folderIds, "folder");
        revealed = !autoHideMode || wantShow;
        slotsReady = true;
        if (configSettled)
            Qt.callLater(() => { dock.settled = true; });
        else
            settledFallbackTimer.start();
        Qt.callLater(() => dock.layoutLive = true);
    }

    Timer {
        id: settledFallbackTimer
        interval: 4000
        repeat: false
        onTriggered: {
            if (!dock.settled) {
                hideTimer.stop();
                showTimer.stop();
                dock.revealed = !dock.autoHideMode || dock.wantShow;
                dock.settled = true;
            }
        }
    }

    onAutoHideModeChanged: {
        if (!autoHideMode) {
            hideTimer.stop();
            showTimer.stop();
            revealed = true;
        } else if (!wantShow && !popupOpen && !overlayBusy && !popupSwitchHoldTimer.running) {
            revealed = false;
        }
    }

    onWantShowChanged: {
        if (wantShow) {
            hideTimer.stop();
            if (!dock.autoHideMode || Config.showDelay <= 0 || revealed || popupOpen || popupSwitchHoldTimer.running) {
                showTimer.stop();
                revealed = true;
            } else {
                showTimer.interval = Config.showDelay;
                showTimer.restart();
            }
        } else {
            showTimer.stop();
            if (popupOpen || overlayBusy || popupSwitchHoldTimer.running)
                return;
            if (Config.hideDelay <= 0)
                revealed = false;
            else {
                hideTimer.interval = Config.hideDelay;
                hideTimer.restart();
            }
        }
    }
    onTipTextChanged: {
        if (tipText !== "")
            tipShown = tipText;
    }
    onTipPosChanged: {
        if (!tipPos)
            return;
        lastTipX = tipPos.x;
        lastTipY = tipPos.y;
    }
    onMenuOpenChanged: {
        if (!menuOpen)
            trashArmed = false;
    }

    Timer {
        id: hideTimer
        interval: Math.max(1, Config.hideDelay)
        onTriggered: {
            if (!dock.wantShow && !dock.popupOpen && !dock.overlayBusy && !popupSwitchHoldTimer.running)
                dock.revealed = false;
        }
    }
    Timer {
        id: showTimer
        interval: Math.max(1, Config.showDelay)
        onTriggered: {
            if (dock.wantShow)
                dock.revealed = true;
        }
    }
    Timer {
        id: hoverPreviewTimer
        interval: Math.max(120, Config.hoverPreviewDelay)
        onTriggered: {
            if (!dock.hoverCandidate || dock.hasBlockingModal || dock.reordering)
                return;
            const kind = dock.hoverTargetKind(dock.hoverCandidate);
            if (kind !== "")
                dock.openHoverTarget(dock.hoverCandidate, kind);
        }
    }
    Timer {
        id: hoverCloseTimer
        interval: 260
        onTriggered: {
            if (!dock.overIcons)
                dock.hoverCandidate = null;
            if (dock.overIcons && dock.hoverCandidate)
                return;
            const elapsed = Date.now() - dock.lastPopupSwitchMs;
            if (elapsed < 420) {
                // Never drop a pending hover-close during the open grace window; reschedule cleanly.
                hoverCloseTimer.interval = Math.max(60, 425 - elapsed);
                hoverCloseTimer.restart();
                return;
            }
            hoverCloseTimer.interval = 260;
            if (dock.previewOpen && !dock.previewPinned && !dock.overPreview)
                dock.previewOpen = false;
            if (dock.folderOpen && !dock.folderPinned && !dock.overFolder)
                dock.folderOpen = false;
            if (dock.groupOpen && !dock.groupPinned && !dock.overGroup)
                dock.groupOpen = false;
        }
    }
    property bool overviewFallbackPending: false
    Process {
        id: overviewProc
        onExited: code => {
            if (code !== 0 && dock.overviewFallbackPending) {
                dock.overviewFallbackPending = false;
                overviewProc.command = ["/usr/bin/qdbus6", "org.kde.kglobalaccel", "/component/kwin", "invokeShortcut", "Overview"];
                overviewProc.running = true;
                return;
            }
            dock.overviewFallbackPending = false;
        }
    }

    ListModel { id: pinModel }
    ListModel { id: runModel }
    ListModel { id: widgetModel }
    ListModel { id: folderModel }

    FrameAnimation {
        running: dock.settlingSlots > 0
        onTriggered: {
            dock.layoutTick++;
            if (dock.overIcons)
                dock.syncRestPointerFromScreen();
        }
    }

    NumberAnimation {
        id: scrollAnim
        target: dock
        property: "scroll"
        duration: 240
        easing.type: Easing.OutCubic
    }

    function scrollBy(delta, immediate) {
        if (!overflowing || scrollMax <= 0)
            return;
        if (immediate) {
            scrollAnim.stop();
            const next = Math.max(0, Math.min(scrollMax, scroll + delta));
            scroll = next;
            scrollGoal = next;
            return;
        }
        const base = scrollAnim.running ? scrollGoal : scroll;
        const next = Math.max(0, Math.min(scrollMax, base + delta));
        if (Math.abs(next - scroll) < 0.5 && !scrollAnim.running)
            return;
        scrollGoal = next;
        scrollAnim.stop();
        scrollAnim.from = scroll;
        scrollAnim.to = next;
        scrollAnim.start();
    }

    onScrollMaxChanged: {
        if (scroll > scrollMax)
            scroll = scrollMax;
        if (scrollGoal > scrollMax)
            scrollGoal = scrollMax;
        if (!overflowing) {
            scrollAnim.stop();
            scroll = 0;
            scrollGoal = 0;
        }
    }

    // Widths change as icons grow, so the same screen position lands on a
    // different rest position. Remap only while icons are actively animating.
    FrameAnimation {
        running: dock.overIcons && Config.hoverMagnify && !dock.menuOpen
            && (dock.magnifyingSlots > 0 || (Config.magnifyStyle === "sine" && dock.lensRampElapsed < dock.lensRampDuration))
        onTriggered: dock.syncRestPointerFromScreen()
    }
    onOverlayBusyChanged: {
        if (!overlayBusy && autoHideMode && !wantShow && !popupOpen && !popupSwitchHoldTimer.running) {
            if (Config.hideDelay <= 0)
                revealed = false;
            else {
                hideTimer.interval = Config.hideDelay;
                hideTimer.restart();
            }
        }
    }

    onOverIconsChanged: {
        if (!overIcons) {
            hoverCandidate = null;
            hoverPreviewTimer.stop();
            scheduleHoverClose();
            if (lockedMagnifyAnchor) {
                restPointer = lockedMagnifyAnchor.restCenter;
            } else if (Config.magnifyStyle !== "sine") {
                pointerScreen = -10000;
                restPointer = -10000;
            }
        }
    }

    property bool _remapping: false
    property string _lastResyncKey: ""

    Timer {
        id: geometryResyncTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (!dock.visible || dock._remapping)
                return;
            const iw = Math.round(dock.implicitWidth);
            const ih = Math.round(dock.implicitHeight);
            if (iw <= 0 || ih <= 0)
                return;
            const mismatch = Math.abs(dock.width - iw) > 1 || Math.abs(dock.height - ih) > 1;
            if (!mismatch)
                return;
            const key = iw + "x" + ih + "@" + dock.edge;
            if (dock._lastResyncKey === key)
                return;
            dock._lastResyncKey = key;
            dock._remapping = true;
            Qt.callLater(() => { dock._remapping = false; });
        }
    }

    onImplicitWidthChanged: geometryResyncTimer.restart()
    onImplicitHeightChanged: geometryResyncTimer.restart()
    onEdgeChanged: geometryResyncTimer.restart()

    visible: !_remapping

    anchors {
        bottom: dock.edge === "bottom" || dock.vertical
        top: dock.edge === "top" || dock.vertical
        left: dock.edge === "left" || !dock.vertical
        right: dock.edge === "right" || !dock.vertical
    }
    // Only allocate the narrow dock strip; popups live in lazy DockOverlay.
    implicitWidth: dock.vertical ? barWindowHeight : (screen ? screen.width : 1280)
    implicitHeight: dock.vertical ? (screen ? screen.height : 800) : barWindowHeight
    color: "transparent"
    exclusiveZone: (Config.reserveSpace && dock.hideMode === "always") ? (plateHeight + edgeGap) : 0

    WlrLayershell.namespace: "future-dock-" + screenName
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    readonly property int hitLift: (Config.hoverMagnify && overIcons && revealed && !popupOpen && !overlayBusy)
        ? Math.max(0, iconProtrusion + 6)
        : 0
    readonly property int plateLeft: Math.round(cluster.x + (dock.edge === "right" ? dock.headroom : (dock.vertical ? 0 : dock.flare)))
    readonly property int plateTop: Math.round(cluster.y + (dock.edge === "bottom" ? dock.headroom : (dock.vertical ? dock.flare : 0)))
    readonly property int plateW: dock.vertical ? dock.plateHeight : Math.round(dock.bodyWidth)
    readonly property int plateH: dock.vertical ? Math.round(dock.bodyWidth) : dock.plateHeight
    readonly property int maskLeft: dock.fullscreenBlocked ? 0
        : Math.max(0, plateLeft - (dock.edge === "right" ? hitLift : 0))
    readonly property int maskTop: dock.fullscreenBlocked ? 0
        : Math.max(0, plateTop - (dock.edge === "bottom" ? hitLift : 0))
    readonly property int maskRight: dock.fullscreenBlocked ? 1
        : Math.min(dock.width, plateLeft + plateW + (dock.edge === "left" ? hitLift : 0))
    readonly property int maskBottom: dock.fullscreenBlocked ? 1
        : Math.min(dock.height, plateTop + plateH + (dock.edge === "top" ? hitLift : 0))

    mask: Region {
        x: dock.maskLeft
        y: dock.maskTop
        width: Math.max(1, dock.maskRight - dock.maskLeft)
        height: Math.max(1, dock.maskBottom - dock.maskTop)
    }

    BackgroundEffect.blurRegion: Region {
        // The plate body, not the flare box. A rounded blur as wide as the
        // inverted flares sticks out past the straight sides as a second corner.
        x: Theme.useBlur ? dock.plateLeft : 0
        y: Theme.useBlur ? dock.plateTop : 0
        width: Theme.useBlur ? Math.max(1, dock.plateW) : 0
        height: Theme.useBlur ? Math.max(1, dock.plateH) : 0
        radius: Theme.useBlur ? Math.round(dock.plateRadius) : 0
    }

    Item {
        id: surface
        anchors.fill: parent
    }

    Item {
        id: cluster
        readonly property real mainSpan: {
            const raw = dock.bodyWidth + dock.flare * 2;
            return raw + (raw % 2);
        }
        width: dock.vertical ? (dock.plateHeight + dock.headroom) : mainSpan
        height: dock.vertical ? mainSpan : (dock.plateHeight + dock.headroom)
        // edgeOffset is the only animated part along the cross-axis.
        property real edgeOffset: dock.edgeTarget
        x: {
            if (dock.edge === "left")
                return Math.round(edgeOffset - dock.plateHeight);
            if (dock.edge === "right")
                return Math.round(parent.width - dock.headroom - edgeOffset);
            return Math.round((parent.width - width) / 2);
        }
        y: {
            if (dock.edge === "top")
                return Math.round(edgeOffset - dock.plateHeight);
            if (dock.edge === "bottom")
                return Math.round(parent.height - dock.headroom - edgeOffset);
            return Math.round((parent.height - height) / 2);
        }
        z: 1

        Behavior on edgeOffset {
            enabled: dock.settled
            NumberAnimation { duration: 230; easing.type: Easing.OutCubic }
        }

        HoverHandler {
            id: clusterHover
            onPointChanged: {
                const spt = cluster.mapToItem(surface, point.position.x, point.position.y);
                dock.pointerScreen = dock.vertical ? spt.y : spt.x;
                dock.syncRestPointerFromScreen();
            }
        }

        Item {
            id: dockMenuAnchor
            width: 2
            height: 2
            readonly property point iconEdgePoint: Qt.point(1, 1)
        }

        Glass {
            x: dock.edge === "right" ? dock.headroom : (dock.vertical ? 0 : dock.flare)
            y: dock.edge === "bottom" ? dock.headroom : (dock.vertical ? dock.flare : 0)
            width: dock.vertical ? dock.plateHeight : dock.bodyWidth
            height: dock.vertical ? dock.bodyWidth : dock.plateHeight
            capsule: Config.shape === "capsule"
            shape: Config.shape === "inverted" ? "inverted" : (Config.shape === "square" ? "square" : "round")
            edge: dock.edge
            radius: Config.cornerRadius
            fillet: dock.flare

            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: point => {
                    const p = parent.mapToItem(cluster, point.position.x, point.position.y);
                    if (dock.hitAnyIcon(p.x, p.y))
                        return;
                    dock.openDockMenu(p.x, p.y);
                }
            }
        }

        Item {
            id: viewport
            x: dock.vertical ? 0 : dock.flare
            y: dock.vertical ? dock.flare : 0
            width: dock.vertical ? parent.width : dock.bodyWidth
            height: dock.vertical ? dock.bodyWidth : parent.height
            clip: false

            DropArea {
                anchors.fill: parent
                onEntered: drag => {
                    const ok = FileActions.hasDropUrls(drag);
                    if (ok) {
                        drag.accept(Qt.CopyAction);
                        dock.dropHint = true;
                        dock.updateExternalDrop(drag.x, drag.y);
                    } else {
                        drag.accepted = false;
                    }
                }
                onPositionChanged: drag => {
                    drag.accept(Qt.CopyAction);
                    dock.updateExternalDrop(drag.x, drag.y);
                }
                onExited: {
                    dock.dropHint = false;
                    dock.dropTargetIcon = null;
                    springDropTimer.stop();
                }
                onDropped: drop => {
                    const urls = FileActions.extractDropUrls(drop);
                    const target = dock.findDropIcon(drop.x, drop.y) || dock.dropTargetIcon;
                    dock.dropHint = false;
                    dock.dropTargetIcon = null;
                    springDropTimer.stop();
                    if (urls.length === 0)
                        return;
                    drop.accept(Qt.CopyAction);
                    if (target && target.handleDrop)
                        target.handleDrop(urls);
                    else
                        dock.acceptDrop(urls);
                }
            }

            Rectangle {
                visible: dock.dropHint && !dock.dropTargetIcon
                radius: Math.max(6, dock.plateRadius - 3)
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
                border.width: 1.5
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.75)
                x: 3 + (dock.vertical ? (dock.edge === "right" ? dock.headroom : 0) : 0)
                y: 3 + (dock.vertical ? 0 : (dock.edge === "bottom" ? dock.headroom : 0))
                width: (dock.vertical ? dock.plateHeight : parent.width) - 6
                height: (dock.vertical ? parent.height : dock.plateHeight) - 6
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    if (!dock.overflowing) {
                        event.accepted = false;
                        return;
                    }
                    const px = event.pixelDelta.x;
                    const py = event.pixelDelta.y;
                    const ax = event.angleDelta.x;
                    const ay = event.angleDelta.y;
                    const pVal = Math.abs(px) > Math.abs(py) ? px : py;
                    const aVal = Math.abs(ax) > Math.abs(ay) ? ax : ay;
                    if (pVal !== 0 && Math.abs(aVal) % 120 !== 0) {
                        dock.scrollBy(-pVal, true);
                        event.accepted = true;
                        return;
                    }
                    const deltaAngle = aVal !== 0 ? aVal : pVal;
                    if (deltaAngle === 0)
                        return;
                    const step = aVal !== 0
                        ? -(aVal / 120) * Math.max(120, dock.iconSize * 2.6)
                        : -pVal;
                    dock.scrollBy(step, false);
                    event.accepted = true;
                }
            }

            // Fixed head section: Launcher + separator
            Flow {
                id: headRow
                flow: dock.vertical ? Flow.TopToBottom : Flow.LeftToRight
                spacing: 0
                width: dock.vertical ? dock.cellHeight : 100000
                height: dock.vertical ? 100000 : dock.cellHeight
                readonly property real contentSpan: dock.vertical ? implicitHeight : implicitWidth
                readonly property real restSpan: dock.sectionRestSpan(headRow)
                readonly property real restBaseOffset: 0
                x: dock.vertical
                    ? (dock.edge === "right" ? dock.headroom : 0)
                    : dock.headStart
                y: dock.vertical
                    ? dock.headStart
                    : (dock.edge === "bottom" ? dock.headroom : 0)

                DockIcon {
                    id: launcherIcon
                    dockView: dock
                    kind: "launcher"
                    appId: "launcher"
                    gated: Config.showLauncher
                    cellHeight: dock.cellHeight
                }
                Separator { dockView: dock; barHeight: dock.cellHeight; opened: dock.beforePins }
            }

            // Smooth-scrolling middle section: Apps + Running + Widgets + Folders
            Item {
                id: scrollClip
                x: dock.vertical ? 0 : (dock.headStart + dock.headSpan)
                y: dock.vertical ? (dock.headStart + dock.headSpan) : 0
                width: dock.vertical ? parent.width : Math.max(1, dock.midViewportSpan)
                height: dock.vertical ? Math.max(1, dock.midViewportSpan) : parent.height
                clip: dock.overflowing

                Rectangle {
                    id: runningZoneBg
                    z: 0
                    readonly property var bounds: {
                        dock.layoutTick;
                        dock.runLive;
                        dock.pointerScreen;
                        dock.scroll;
                        dock.iconSize;
                        Config.iconSpacing;
                        Config.runningZonePill;
                        if (!Config.runningZonePill || runRep.count <= 0)
                            return { valid: false, x: 0, y: 0, w: 0, h: 0 };
                        let minA = 1e9;
                        let maxA = -1e9;
                        let any = false;
                        for (let i = 0; i < runRep.count; i++) {
                            const it = runRep.itemAt(i);
                            if (!it || !it.visible || it.presence <= 0.02)
                                continue;
                            const pos = dock.vertical ? it.y : it.x;
                            const span = dock.vertical ? it.height : it.width;
                            if (span <= 1)
                                continue;
                            minA = Math.min(minA, pos);
                            maxA = Math.max(maxA, pos + span);
                            any = true;
                        }
                        if (!any || maxA <= minA)
                            return { valid: false, x: 0, y: 0, w: 0, h: 0 };
                        const padAlong = Math.max(3, Math.round(Config.iconSpacing * 0.35));
                        const crossInset = 5;
                        const crossSpan = Math.max(24, dock.plateHeight - crossInset * 2);
                        if (dock.vertical) {
                            return {
                                valid: true,
                                x: Math.round(row.x + crossInset),
                                y: Math.round(row.y + minA - padAlong),
                                w: crossSpan,
                                h: Math.round((maxA - minA) + padAlong * 2)
                            };
                        }
                        return {
                            valid: true,
                            x: Math.round(row.x + minA - padAlong),
                            y: Math.round(row.y + crossInset),
                            w: Math.round((maxA - minA) + padAlong * 2),
                            h: crossSpan
                        };
                    }
                    x: bounds.x
                    y: bounds.y
                    width: bounds.w
                    height: bounds.h
                    radius: Config.shape === "capsule"
                        ? (Math.min(width, height) / 2)
                        : Math.max(8, Math.min(dock.plateRadius - 5, Math.min(width, height) / 2))
                    color: Theme.runningZoneBg
                    border.width: 1
                    border.color: Theme.runningZoneBorder
                    opacity: bounds.valid ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                Flow {
                    id: row
                    z: 1
                    flow: dock.vertical ? Flow.TopToBottom : Flow.LeftToRight
                    spacing: 0
                    width: dock.vertical ? dock.cellHeight : 100000
                    height: dock.vertical ? 100000 : dock.cellHeight
                    readonly property real contentSpan: dock.vertical ? implicitHeight : implicitWidth
                    readonly property real restSpan: dock.sectionRestSpan(row)
                    readonly property real restBaseOffset: headRow.restSpan - (dock.overflowing ? dock.scroll : 0)
                    x: dock.vertical
                        ? (dock.edge === "right" ? dock.headroom : 0)
                        : (dock.overflowing ? -dock.scroll : 0)
                    y: dock.vertical
                        ? (dock.overflowing ? -dock.scroll : 0)
                        : (dock.edge === "bottom" ? dock.headroom : 0)

                    Repeater {
                        model: pinModel
                        DockIcon {
                            required property int index
                            required property string slotId
                            required property bool slotLeaving
                            dockView: dock
                            slotKind: "pin"
                            appId: slotId
                            leaving: slotLeaving
                            enter: dock.layoutLive
                            cellHeight: dock.cellHeight
                        }
                    }
                    Separator { dockView: dock; barHeight: dock.cellHeight; opened: dock.beforeRunning }
                    Repeater {
                        id: runRep
                        model: runModel
                        DockIcon {
                            required property int index
                            required property string slotId
                            required property bool slotLeaving
                            dockView: dock
                            slotKind: "run"
                            appId: slotId
                            leaving: slotLeaving
                            enter: dock.layoutLive
                            cellHeight: dock.cellHeight
                        }
                    }
                    Separator { dockView: dock; barHeight: dock.cellHeight; opened: dock.beforeWidgets }
                    Repeater {
                        model: widgetModel
                        WidgetHost {
                            required property int index
                            required property string slotId
                            required property bool slotLeaving
                            dockView: dock
                            widgetId: slotId
                            autoSpanUnits: (dock.effectiveWidgetSpans && dock.effectiveWidgetSpans[slotId] !== undefined)
                                ? dock.effectiveWidgetSpans[slotId]
                                : 0
                            leaving: slotLeaving
                            enter: dock.layoutLive
                            cellHeight: dock.cellHeight
                        }
                    }
                    Separator { dockView: dock; barHeight: dock.cellHeight; opened: dock.beforeFolders }
                    Repeater {
                        model: folderModel
                        DockIcon {
                            required property int index
                            required property string slotId
                            required property bool slotLeaving
                            dockView: dock
                            kind: "folder"
                            slotKind: "folder"
                            appId: slotId
                            leaving: slotLeaving
                            enter: dock.layoutLive
                            cellHeight: dock.cellHeight
                        }
                    }
                }
            }

            // Fixed tail section: Separator + Trash + Settings
            Flow {
                id: tailRow
                flow: dock.vertical ? Flow.TopToBottom : Flow.LeftToRight
                spacing: 0
                width: dock.vertical ? dock.cellHeight : 100000
                height: dock.vertical ? 100000 : dock.cellHeight
                readonly property real contentSpan: dock.vertical ? implicitHeight : implicitWidth
                readonly property real restBaseOffset: headRow.restSpan + (dock.overflowing ? dock.midViewportSpan : row.restSpan)
                x: dock.vertical
                    ? (dock.edge === "right" ? dock.headroom : 0)
                    : (dock.headStart + dock.headSpan + dock.midViewportSpan)
                y: dock.vertical
                    ? (dock.headStart + dock.headSpan + dock.midViewportSpan)
                    : (dock.edge === "bottom" ? dock.headroom : 0)

                Separator { dockView: dock; barHeight: dock.cellHeight; opened: dock.beforeTail }
                DockIcon {
                    dockView: dock
                    kind: "trash"
                    appId: "trash"
                    gated: Config.showTrash
                    cellHeight: dock.cellHeight
                }
                DockIcon {
                    id: settingsIcon
                    dockView: dock
                    kind: "settings"
                    appId: "settings"
                    cellHeight: dock.cellHeight
                }
            }

            // Edge fade strips & compact scroll chevrons strictly at scrollClip boundaries.
            Rectangle {
                z: 10
                visible: dock.overflowing && dock.scroll > 1
                x: dock.vertical ? ((dock.edge === "right" ? dock.headroom : 0) + 1) : (dock.headStart + dock.headSpan)
                y: dock.vertical ? (dock.headStart + dock.headSpan) : ((dock.edge === "bottom" ? dock.headroom : 0) + 1)
                width: dock.vertical ? (dock.plateHeight - 2) : 20
                height: dock.vertical ? 20 : (dock.plateHeight - 2)
                gradient: Gradient {
                    orientation: dock.vertical ? Gradient.Vertical : Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(Theme.glassTop.r, Theme.glassTop.g, Theme.glassTop.b, 0.88) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Item {
                z: 11
                visible: dock.overflowing && dock.scroll > 1
                x: dock.vertical ? (dock.edge === "right" ? dock.headroom : 0) : (dock.headStart + dock.headSpan - 2)
                y: dock.vertical ? (dock.headStart + dock.headSpan - 2) : (dock.edge === "bottom" ? dock.headroom : 0)
                width: dock.vertical ? dock.plateHeight : 18
                height: dock.vertical ? 18 : dock.plateHeight
                Glyph {
                    anchors.centerIn: parent
                    name: dock.vertical ? "chevronUp" : "chevronLeft"
                    size: 11
                    color: startChevronHover.hovered ? Theme.text : Theme.textMuted
                }
                HoverHandler {
                    id: startChevronHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: dock.scrollBy(-Math.max(140, dock.iconSize * 3), false)
                }
            }
            Rectangle {
                z: 10
                visible: dock.overflowing && dock.scroll < dock.scrollMax - 1
                x: dock.vertical ? ((dock.edge === "right" ? dock.headroom : 0) + 1) : (dock.headStart + dock.headSpan + dock.midViewportSpan - 20)
                y: dock.vertical ? (dock.headStart + dock.headSpan + dock.midViewportSpan - 20) : ((dock.edge === "bottom" ? dock.headroom : 0) + 1)
                width: dock.vertical ? (dock.plateHeight - 2) : 20
                height: dock.vertical ? 20 : (dock.plateHeight - 2)
                gradient: Gradient {
                    orientation: dock.vertical ? Gradient.Vertical : Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(Theme.glassBottom.r, Theme.glassBottom.g, Theme.glassBottom.b, 0.88) }
                }
            }
            Item {
                z: 11
                visible: dock.overflowing && dock.scroll < dock.scrollMax - 1
                x: dock.vertical ? (dock.edge === "right" ? dock.headroom : 0) : (dock.headStart + dock.headSpan + dock.midViewportSpan - 16)
                y: dock.vertical ? (dock.headStart + dock.headSpan + dock.midViewportSpan - 16) : (dock.edge === "bottom" ? dock.headroom : 0)
                width: dock.vertical ? dock.plateHeight : 18
                height: dock.vertical ? 18 : dock.plateHeight
                Glyph {
                    anchors.centerIn: parent
                    name: dock.vertical ? "chevronDown" : "chevronRight"
                    size: 11
                    color: endChevronHover.hovered ? Theme.text : Theme.textMuted
                }
                HoverHandler {
                    id: endChevronHover
                    cursorShape: Qt.PointingHandCursor
                }
                TapHandler {
                    onTapped: dock.scrollBy(Math.max(140, dock.iconSize * 3), false)
                }
            }
        }
    }

    Item {
        id: tip
        z: 20
        enabled: false
        readonly property bool vert: dock.edge === "left" || dock.edge === "right"
        height: vert ? 28 : 34
        width: vert
            ? Math.min(Math.max(42, dock.width - 12), Math.max(50, tipLabel.implicitWidth + 30))
            : Math.min(Math.max(36, dock.width - 12), Math.max(44, tipLabel.implicitWidth + 24))
        opacity: (dock.tipText !== "" && (Config.magnifyStyle !== "sine" || dock.labelReady)) ? 1 : 0
        visible: !dock.tipBlocked && opacity > 0.01
        x: {
            if (dock.edge === "left")
                return Math.round(Math.min(dock.width - width - 4, dock.lastTipX + 5));
            if (dock.edge === "right")
                return Math.round(Math.max(4, dock.lastTipX - width - 5));
            return Math.round(Math.max(8, Math.min(parent.width - width - 8, dock.lastTipX - width / 2)));
        }
        y: {
            if (dock.edge === "top")
                return Math.round(dock.lastTipY + 5);
            if (dock.edge === "bottom")
                return Math.round(dock.lastTipY - height - 5);
            return Math.round(Math.max(8, Math.min(parent.height - height - 8, dock.lastTipY - height / 2)));
        }
        Behavior on opacity {
            enabled: !dock.tipBlocked
            NumberAnimation { duration: 90 }
        }

        Canvas {
            id: tipBubble
            anchors.fill: parent
            antialiasing: true
            property color fillCol: Theme.popoverTop
            property color strokeCol: Theme.popoverBorder
            onWidthChanged: if (tip.visible) requestPaint()
            onHeightChanged: if (tip.visible) requestPaint()
            onFillColChanged: if (tip.visible) requestPaint()
            onStrokeColChanged: if (tip.visible) requestPaint()
            Connections {
                target: tip
                function onVisibleChanged() {
                    if (tip.visible)
                        tipBubble.requestPaint();
                }
            }
            Connections {
                target: dock
                function onEdgeChanged() {
                    if (tip.visible)
                        tipBubble.requestPaint();
                }
            }
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.clearRect(0, 0, width, height);
                if (!tip.visible || width < 16 || height < 16)
                    return;
                const vert = dock.edge === "left" || dock.edge === "right";
                const w = vert ? height : width;
                const h = vert ? width : height;
                ctx.save();
                ctx.translate(width / 2, height / 2);
                ctx.rotate(dock.edge === "top"
                    ? Math.PI
                    : (dock.edge === "left" ? Math.PI / 2 : (dock.edge === "right" ? -Math.PI / 2 : 0)));
                ctx.translate(-w / 2, -h / 2);
                const l = 0.5;
                const t = 0.5;
                const r = w - 0.5;
                const b = h - 6.5;
                const radius = Math.max(2, Math.min((r - l - 14) / 2, (b - t) / 2));
                const center = w / 2;
                ctx.beginPath();
                ctx.moveTo(l + radius, t);
                ctx.lineTo(r - radius, t);
                ctx.quadraticCurveTo(r, t, r, t + radius);
                ctx.lineTo(r, b - radius);
                ctx.quadraticCurveTo(r, b, r - radius, b);
                ctx.lineTo(center + 7, b);
                ctx.bezierCurveTo(center + 4, b, center + 3, b + 3.5, center + 1.3, b + 5);
                ctx.quadraticCurveTo(center, b + 6.5, center - 1.3, b + 5);
                ctx.bezierCurveTo(center - 3, b + 3.5, center - 4, b, center - 7, b);
                ctx.lineTo(l + radius, b);
                ctx.quadraticCurveTo(l, b, l, b - radius);
                ctx.lineTo(l, t + radius);
                ctx.quadraticCurveTo(l, t, l + radius, t);
                ctx.closePath();
                ctx.fillStyle = fillCol;
                ctx.fill();
                ctx.strokeStyle = strokeCol;
                ctx.lineWidth = 1;
                ctx.stroke();
                ctx.restore();
            }
        }

        Text {
            id: tipLabel
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: dock.edge === "right" ? -3 : (dock.edge === "left" ? 3 : 0)
            anchors.verticalCenterOffset: dock.edge === "bottom" ? -3 : (dock.edge === "top" ? 3 : 0)
            width: Math.min(implicitWidth, parent.width - (tip.vert ? 20 : 14))
            elide: Text.ElideRight
            text: dock.tipShown
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 12
            font.weight: Font.Medium
            renderType: Text.QtRendering
        }
    }

    // Lightweight feedback for actions taken outside the settings panel
    // (drag-to-pin, IPC, folder picker).
    Rectangle {
        id: dockToast
        z: 21
        enabled: false
        readonly property bool want: Config.ioStatus !== "" && !dock.settingsHere && !dock.launcherOpen && !dock.fullscreenBlocked
        opacity: want ? 1 : 0
        visible: opacity > 0.01
        height: 30
        width: Math.min(dock.width - 16, toastRow.implicitWidth + 26)
        radius: 15
        color: Theme.popoverTop
        border.width: 1
        border.color: Theme.popoverBorder
        x: {
            if (dock.edge === "left")
                return Math.round(dock.plateLeft + dock.plateW + 12);
            if (dock.edge === "right")
                return Math.round(dock.plateLeft - width - 12);
            return Math.round((dock.width - width) / 2);
        }
        y: {
            if (dock.edge === "top")
                return Math.round(dock.plateTop + dock.plateH + 12);
            if (dock.edge === "bottom")
                return Math.round(dock.plateTop - height - 12);
            return Math.round((dock.height - height) / 2);
        }
        Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

        Row {
            id: toastRow
            anchors.centerIn: parent
            spacing: 7
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                name: "info"
                size: 14
                weight: 2
                color: Theme.accent
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Config.ioStatus
                color: Theme.text
                elide: Text.ElideMiddle
                width: Math.min(implicitWidth, dock.width - 80)
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.weight: Font.Medium
                renderType: Text.QtRendering
            }
        }
    }

    DockOverlay {
        id: dockOverlay
        dockView: dock
    }
}
