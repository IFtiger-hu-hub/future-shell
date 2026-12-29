pragma Singleton

import Quickshell
import QtQuick
import org.kde.taskmanager as TaskManager
import "../shared"

// KWin does not expose wlr-foreign-toplevel, so running apps come from
// Plasma's libtaskmanager. That needs the desktop file's
// X-KDE-Wayland-Interfaces line; without it the dock is still a launcher.
Singleton {
    id: root

    readonly property int roleLauncherUrl: TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon
    readonly property int roleAppId: TaskManager.AbstractTasksModel.AppId
    readonly property int roleAppName: TaskManager.AbstractTasksModel.AppName
    readonly property int roleIsWindow: TaskManager.AbstractTasksModel.IsWindow
    readonly property int roleIsGroupParent: TaskManager.AbstractTasksModel.IsGroupParent
    readonly property int roleChildCount: TaskManager.AbstractTasksModel.ChildCount
    readonly property int roleIsActive: TaskManager.AbstractTasksModel.IsActive
    readonly property int roleIsMinimized: TaskManager.AbstractTasksModel.IsMinimized
    readonly property int roleIsMaximized: TaskManager.AbstractTasksModel.IsMaximized
    readonly property int roleIsFullScreen: TaskManager.AbstractTasksModel.IsFullScreen
    readonly property int roleGeometry: TaskManager.AbstractTasksModel.Geometry
    readonly property int roleScreenGeometry: TaskManager.AbstractTasksModel.ScreenGeometry
    readonly property int roleIsDemandingAttention: TaskManager.AbstractTasksModel.IsDemandingAttention
    readonly property int roleIsKeepAbove: TaskManager.AbstractTasksModel.IsKeepAbove
    readonly property int roleIsKeepBelow: TaskManager.AbstractTasksModel.IsKeepBelow
    readonly property int roleVirtualDesktops: TaskManager.AbstractTasksModel.VirtualDesktops
    readonly property int roleIsOnAllVirtualDesktops: TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops
    readonly property int roleActivities: TaskManager.AbstractTasksModel.Activities
    readonly property int roleSkipTaskbar: TaskManager.AbstractTasksModel.SkipTaskbar
    readonly property int roleIsHidden: TaskManager.AbstractTasksModel.IsHidden
    readonly property int roleWinIdList: TaskManager.AbstractTasksModel.WinIdList

    signal activeWindowSwitched()
    signal shadeRequested(var handles)

    property var apps: ({})
    property var windowList: []
    property int revision: 0
    property int structureRevision: 0
    property bool ready: false
    property int activityRev: 0
    property int actionSyncTicks: 0
    property string signature: ""
    property string _structureSig: ""
    property string _lastActiveIdentity: ""
    readonly property string shadeScript: {
        const url = Qt.resolvedUrl("../shared/helper/kwin-shade.py").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    readonly property var desktops: {
        const ids = desktopInfo.desktopIds || [];
        const names = desktopInfo.desktopNames || [];
        const out = [];
        for (let i = 0; i < ids.length; i++) {
            const label = (i < names.length && names[i]) ? String(names[i]) : ("桌面 " + (i + 1));
            out.push({ id: ids[i], name: label });
        }
        return out;
    }

    readonly property var activities: {
        root.activityRev;
        activityInfo.numberOfRunningActivities;
        activityInfo.currentActivity;
        const ids = activityInfo.runningActivities() || [];
        const out = [];
        for (let i = 0; i < ids.length; i++)
            out.push({ id: ids[i], name: activityInfo.activityName(ids[i]) || ids[i] });
        return out;
    }

    function key(id) {
        let s = String(id ?? "").trim();
        if (s === "")
            return "";
        const query = s.indexOf("?");
        if (query >= 0)
            s = s.slice(0, query);
        if (s.startsWith("applications:"))
            s = s.slice("applications:".length);
        const slash = s.lastIndexOf("/");
        if (slash >= 0)
            s = s.slice(slash + 1);
        if (s.endsWith(".desktop"))
            s = s.slice(0, -".desktop".length);
        return s.toLowerCase();
    }

    readonly property var _desktopEntryLowerMap: {
        const all = (DesktopEntries.applications && DesktopEntries.applications.values) || [];
        const map = ({});
        for (let i = 0; i < all.length; i++) {
            const e = all[i];
            if (e && e.id) {
                const lower = String(e.id).toLowerCase();
                if (!map[lower])
                    map[lower] = e;
            }
        }
        return map;
    }

    function findDesktopEntry(k) {
        const raw = String(k ?? "").trim();
        if (!raw)
            return null;
        const direct = DesktopEntries.byId(raw);
        if (direct)
            return direct;
        return root._desktopEntryLowerMap[raw.toLowerCase()] || null;
    }

    function isVisibleDesktopKey(k) {
        const e = root.findDesktopEntry(k);
        return !!(e && !e.noDisplay);
    }

    function resolveTaskKey(launcherUrl, appId, appName) {
        const launcherKey = root.key(launcherUrl);
        const appKey = root.key(appId);
        const nameKey = root.key(appName);
        if (launcherKey && root.isVisibleDesktopKey(launcherKey))
            return launcherKey;
        if (appKey && root.isVisibleDesktopKey(appKey))
            return appKey;
        if (launcherKey) {
            const stripped = launcherKey.replace(/[-_]url[-_]handler$/, "");
            if (stripped && stripped !== launcherKey && root.isVisibleDesktopKey(stripped))
                return stripped;
        }
        return launcherKey || appKey || nameKey;
    }

    function info(id) {
        return root.apps[root.key(id)] || null;
    }

    function windowCount(id) {
        const rec = root.info(id);
        return rec ? rec.windows : 0;
    }

    function isActive(id) {
        const rec = root.info(id);
        return rec ? rec.active : false;
    }

    function hasAnyActiveWindow() {
        const list = root.windowList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].active && !list[i].minimized && !list[i].hidden)
                return true;
        }
        return false;
    }

    function toBox(r) {
        if (!r || r.width === undefined || r.height === undefined)
            return { x: 0, y: 0, w: 0, h: 0 };
        return {
            x: Number(r.x || 0),
            y: Number(r.y || 0),
            w: Number(r.width || 0),
            h: Number(r.height || 0)
        };
    }

    function rectsOverlap(a, b) {
        if (!a || !b || a.w <= 0 || a.h <= 0 || b.w <= 0 || b.h <= 0)
            return false;
        return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
    }

    function windowOnScreen(w, screen) {
        if (!screen)
            return true;
        const sg = w.screenGeom;
        const g = w.geom;
        const ref = (sg && sg.w > 0 && sg.h > 0) ? sg : g;
        if (!ref || ref.w <= 0 || ref.h <= 0)
            return true;
        const cx = ref.x + ref.w / 2;
        const cy = ref.y + ref.h / 2;
        return cx >= screen.x && cx < screen.x + screen.width && cy >= screen.y && cy < screen.y + screen.height;
    }

    function isWindowOnCurrentDesktop(w) {
        if (!w || w.onAllDesktops)
            return true;
        const cur = String(desktopInfo.currentDesktop || "");
        if (!cur)
            return true;
        const ds = w.desktops || [];
        if (ds.length === 0)
            return true;
        for (let i = 0; i < ds.length; i++) {
            if (String(ds[i]) === cur)
                return true;
        }
        return false;
    }

    function hasFullscreenOn(screen) {
        const list = root.windowList || [];
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (!w.minimized && !w.hidden && w.fullscreen && root.isWindowOnCurrentDesktop(w) && root.windowOnScreen(w, screen))
                return true;
        }
        return false;
    }

    function shouldDodge(screen, hideMode, dockRect) {
        if (hideMode === "always")
            return false;
        if (hideMode === "auto")
            return true;
        const list = root.windowList || [];
        const anyActive = root.hasAnyActiveWindow();
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w.minimized || w.hidden || !root.isWindowOnCurrentDesktop(w) || !root.windowOnScreen(w, screen))
                continue;
            if (hideMode === "dodge-maximized") {
                if (w.maximized || w.fullscreen)
                    return true;
            } else if (hideMode === "dodge-active") {
                const effActive = w.active || (!anyActive && root._lastActiveIdentity !== "" && w.winId === root._lastActiveIdentity);
                if (effActive && (w.maximized || w.fullscreen || root.rectsOverlap(w.geom, dockRect)))
                    return true;
            } else if (hideMode === "dodge-windows") {
                if (w.maximized || w.fullscreen || root.rectsOverlap(w.geom, dockRect))
                    return true;
            }
        }
        return false;
    }

    function windowCountFor(id, screen) {
        const rec = root.info(id);
        if (!rec)
            return 0;
        if (!Config.filterByScreen || !screen)
            return rec.windows;
        let count = 0;
        for (let i = 0; i < rec.winEntries.length; i++) {
            if (root.windowOnScreen(rec.winEntries[i], screen))
                count++;
        }
        return count;
    }

    function isActiveFor(id, screen) {
        const rec = root.info(id);
        if (!rec)
            return false;
        if (!Config.filterByScreen || !screen)
            return rec.active;
        for (let i = 0; i < rec.winEntries.length; i++) {
            const w = rec.winEntries[i];
            if (w.active && root.windowOnScreen(w, screen))
                return true;
        }
        return false;
    }

    function isDemanding(id, screen) {
        const rec = root.info(id);
        if (!rec)
            return false;
        for (let i = 0; i < rec.winEntries.length; i++) {
            const w = rec.winEntries[i];
            if (!w.demanding)
                continue;
            if (!Config.filterByScreen || !screen || root.windowOnScreen(w, screen))
                return true;
        }
        return false;
    }

    function isAllMinimized(id) {
        const rec = root.info(id);
        return rec ? (rec.windows > 0 && rec.minimized >= rec.windows) : false;
    }

    function isKeepAbove(id) {
        const rec = root.info(id);
        return rec ? rec.keepAbove : false;
    }

    function isMaximized(id) {
        const rec = root.info(id);
        return rec ? rec.maximized : false;
    }

    function runningKeysFor(screen) {
        const out = [];
        const keys = Object.keys(root.apps);
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            if (root.windowCountFor(k, screen) > 0)
                out.push(k);
        }
        return out;
    }

    function resolveEntry(id) {
        const clean = root.key(id);
        const rec = root.apps[clean];
        let entry = root.findDesktopEntry(clean) || DesktopEntries.heuristicLookup(clean);
        if ((!entry || entry.noDisplay) && rec && rec.appId) {
            const appKey = root.key(rec.appId);
            const fallback = root.findDesktopEntry(appKey) || DesktopEntries.heuristicLookup(appKey);
            if (fallback && (!entry || !fallback.noDisplay))
                entry = fallback;
        }
        if ((!entry || entry.noDisplay) && rec && rec.name) {
            const fallback = DesktopEntries.heuristicLookup(rec.name);
            if (fallback && (!entry || !fallback.noDisplay))
                entry = fallback;
        }
        if (entry)
            return entry;
        if (!rec)
            return null;
        return {
            id: clean,
            name: rec.name || clean,
            icon: rec.icon || clean,
            noDisplay: false,
            execute: function() { root.activate(clean); }
        };
    }

    function allWindowIndexes(id) {
        const rec = root.info(id);
        if (!rec)
            return [];
        const out = [];
        for (let r = 0; r < rec.rows.length; r++) {
            const row = tasks.index(rec.rows[r], 0);
            if (!row || !row.valid)
                continue;
            const grouped = tasks.data(row, root.roleIsGroupParent) === true && tasks.rowCount(row) > 0;
            if (grouped) {
                const count = tasks.rowCount(row);
                for (let c = 0; c < count; c++) {
                    const child = tasks.index(c, 0, row);
                    if (child && child.valid)
                        out.push(child);
                }
            } else {
                out.push(row);
            }
        }
        return out;
    }

    function windowIndex(id) {
        const list = root.allWindowIndexes(id);
        return list.length > 0 ? list[0] : null;
    }

    function filteredWindowIndexes(id, screen) {
        const list = root.allWindowIndexes(id);
        if (!Config.filterByScreen || !screen)
            return list;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const index = list[i];
            if (!index || !index.valid)
                continue;
            const onScreen = root.windowOnScreen({
                geom: root.toBox(tasks.data(index, root.roleGeometry)),
                screenGeom: root.toBox(tasks.data(index, root.roleScreenGeometry))
            }, screen);
            if (onScreen)
                out.push(index);
        }
        return out;
    }

    function runShade(action, handles) {
        if (!handles || handles.length === 0)
            return false;
        const clean = [];
        for (let i = 0; i < handles.length; i++) {
            const h = String(handles[i] === undefined || handles[i] === null ? "" : handles[i]).trim();
            if (h !== "" && h !== "undefined" && clean.indexOf(h) < 0)
                clean.push(h);
        }
        if (clean.length === 0)
            return false;
        if (ShellBridge.helperReady) {
            ShellBridge.requestShade(String(action), clean);
        } else if (root.shadeScript !== "") {
            Quickshell.execDetached(["python3", root.shadeScript, String(action)].concat(clean));
        } else {
            return false;
        }
        root.shadeRequested(clean);
        root.scheduleSync();
        return true;
    }

    function raise(index) {
        if (!index || !index.valid)
            return false;
        if (tasks.data(index, root.roleIsMinimized))
            tasks.requestToggleMinimized(index);
        tasks.requestActivate(index);
        const handle = root.windowHandle(index);
        if (handle !== "")
            root.runShade("unshade-only", [handle]);
        root.scheduleSync();
        return true;
    }

    function raiseByHint(appIdHint, titleHint) {
        const aHint = root.key(appIdHint);
        const tHint = String(titleHint || "").trim().toLowerCase();
        if (!aHint && !tHint)
            return false;
        const appKeys = Object.keys(root.apps || {});
        // 1. Exact key match first
        if (aHint && root.apps[aHint]) {
            const list = root.allWindowIndexes(aHint);
            if (list.length > 0)
                return root.raise(list[0]);
        }
        // 2. Fuzzy match against app key, appName, or window titles (handles SNI ids like "wechat_123" / "微信")
        for (let i = 0; i < appKeys.length; i++) {
            const k = appKeys[i];
            const rec = root.apps[k];
            const kLow = k.toLowerCase();
            const matchedId = aHint && (kLow.indexOf(aHint) >= 0 || aHint.indexOf(kLow) >= 0);
            let matchedTitle = false;
            if (!matchedId && tHint && rec && Array.isArray(rec.titles)) {
                for (let j = 0; j < rec.titles.length; j++) {
                    const wt = String(rec.titles[j] || "").toLowerCase();
                    if (wt && (wt.indexOf(tHint) >= 0 || tHint.indexOf(wt) >= 0)) {
                        matchedTitle = true;
                        break;
                    }
                }
            }
            if (matchedId || matchedTitle) {
                const list = root.allWindowIndexes(k);
                if (list.length > 0)
                    return root.raise(list[0]);
            }
        }
        return false;
    }

    function activate(id) {
        const list = root.allWindowIndexes(id);
        if (list.length === 0)
            return false;
        if (list.length === 1) {
            const target = list[0];
            if (tasks.data(target, root.roleIsActive) === true) {
                if (Config.activeClick !== "none")
                    tasks.requestToggleMinimized(target);
                return true;
            }
            return root.raise(target);
        }
        let next = 0;
        for (let i = 0; i < list.length; i++) {
            if (tasks.data(list[i], root.roleIsActive) === true) {
                next = (i + 1) % list.length;
                break;
            }
        }
        return root.raise(list[next]);
    }

    function launchNew(id) {
        const index = root.windowIndex(id);
        if (!index)
            return false;
        tasks.requestNewInstance(index);
        return true;
    }

    function childIndex(id, child) {
        const list = root.allWindowIndexes(id);
        return (child >= 0 && child < list.length) ? list[child] : null;
    }

    function windowHandle(index) {
        if (!index || !index.valid)
            return "";
        const ids = tasks.data(index, root.roleWinIdList);
        if (ids === undefined || ids === null)
            return "";
        if (Array.isArray(ids))
            return ids.length ? String(ids[0]) : "";
        if (typeof ids === "object" && typeof ids.length === "number")
            return ids.length ? String(ids[0]) : "";
        const text = String(ids);
        return text === "undefined" ? "" : text;
    }

    function windowHandleList(index) {
        if (!index || !index.valid)
            return [];
        const ids = tasks.data(index, root.roleWinIdList);
        if (ids === undefined || ids === null)
            return [];
        const out = [];
        const pushId = raw => {
            const text = String(raw === undefined || raw === null ? "" : raw).trim();
            if (text !== "" && text !== "undefined" && out.indexOf(text) < 0)
                out.push(text);
        };
        if (Array.isArray(ids) || (typeof ids === "object" && typeof ids.length === "number")) {
            for (let i = 0; i < ids.length; i++)
                pushId(ids[i]);
        } else {
            pushId(ids);
        }
        return out;
    }

    function windowHandles(id, screen) {
        const list = root.allWindowIndexes(id);
        const all = [];
        const filtered = [];
        const filterScreen = Config.filterByScreen && !!screen;
        for (let i = 0; i < list.length; i++) {
            const index = list[i];
            if (!index || !index.valid)
                continue;
            if (tasks.data(index, root.roleSkipTaskbar) === true)
                continue;
            const handles = root.windowHandleList(index);
            if (handles.length === 0)
                continue;
            const onScreen = !filterScreen || root.windowOnScreen({
                geom: root.toBox(tasks.data(index, root.roleGeometry)),
                screenGeom: root.toBox(tasks.data(index, root.roleScreenGeometry))
            }, screen);
            for (let j = 0; j < handles.length; j++) {
                const h = handles[j];
                if (all.indexOf(h) < 0)
                    all.push(h);
                if (onScreen && filtered.indexOf(h) < 0)
                    filtered.push(h);
            }
        }
        return filtered.length > 0 ? filtered : all;
    }

    function publishGeometry(id, delegate, screen) {
        if (!id || !delegate || delegate.width < 4 || delegate.height < 4)
            return;
        const list = root.allWindowIndexes(id);
        if (list.length === 0)
            return;
        const multiDock = !!(Screens.activeScreens && Screens.activeScreens.length > 1);
        const filterScreen = !!(screen && (Config.filterByScreen || multiDock));
        const pt = delegate.mapToItem(null, 0, 0);
        const rect = Qt.rect(
            Math.round(pt.x),
            Math.round(pt.y),
            Math.max(1, Math.round(delegate.width)),
            Math.max(1, Math.round(delegate.height))
        );
        for (let i = 0; i < list.length; i++) {
            const index = list[i];
            if (!index || !index.valid)
                continue;
            if (filterScreen) {
                const onScreen = root.windowOnScreen({
                    geom: root.toBox(tasks.data(index, root.roleGeometry)),
                    screenGeom: root.toBox(tasks.data(index, root.roleScreenGeometry))
                }, screen);
                if (!onScreen)
                    continue;
            }
            tasks.requestPublishDelegateGeometry(index, rect, delegate);
        }
    }

    function windowsFor(id, screen) {
        const rec = root.info(id);
        if (!rec)
            return [];
        const list = root.allWindowIndexes(id);
        const filterScreen = Config.filterByScreen && !!screen;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const index = list[i];
            if (filterScreen) {
                const onScreen = root.windowOnScreen({
                    geom: root.toBox(tasks.data(index, root.roleGeometry)),
                    screenGeom: root.toBox(tasks.data(index, root.roleScreenGeometry))
                }, screen);
                if (!onScreen)
                    continue;
            }
            out.push({
                child: i,
                title: String(tasks.data(index, Qt.DisplayRole) || rec.name || ""),
                minimized: tasks.data(index, root.roleIsMinimized) === true,
                maximized: tasks.data(index, root.roleIsMaximized) === true,
                fullScreen: tasks.data(index, root.roleIsFullScreen) === true,
                keepAbove: tasks.data(index, root.roleIsKeepAbove) === true,
                keepBelow: tasks.data(index, root.roleIsKeepBelow) === true,
                onAllDesktops: tasks.data(index, root.roleIsOnAllVirtualDesktops) === true,
                virtualDesktops: tasks.data(index, root.roleVirtualDesktops) || [],
                activities: tasks.data(index, root.roleActivities) || [],
                active: tasks.data(index, root.roleIsActive) === true,
                handle: root.windowHandle(index)
            });
        }
        return out;
    }

    function applyToIndex(index, op, arg) {
        if (!index || !index.valid)
            return;
        if (op === "min")
            tasks.requestToggleMinimized(index);
        else if (op === "max")
            tasks.requestToggleMaximized(index);
        else if (op === "above")
            tasks.requestToggleKeepAbove(index);
        else if (op === "below")
            tasks.requestToggleKeepBelow(index);
        else if (op === "full")
            tasks.requestToggleFullScreen(index);
        else if (op === "desktop")
            tasks.requestVirtualDesktops(index, arg === "__all__" ? [] : [arg]);
        else if (op === "activity")
            tasks.requestActivities(index, arg === "__all__" ? [] : [arg]);
    }

    function raiseApp(id) {
        return root.raise(root.targetWindowIndex(id));
    }

    function windowFlags(id) {
        const index = root.targetWindowIndex(id);
        if (!index || !index.valid)
            return null;
        return {
            minimized: tasks.data(index, root.roleIsMinimized) === true,
            maximized: tasks.data(index, root.roleIsMaximized) === true,
            fullScreen: tasks.data(index, root.roleIsFullScreen) === true,
            keepAbove: tasks.data(index, root.roleIsKeepAbove) === true,
            keepBelow: tasks.data(index, root.roleIsKeepBelow) === true,
            onAllDesktops: tasks.data(index, root.roleIsOnAllVirtualDesktops) === true,
            virtualDesktops: tasks.data(index, root.roleVirtualDesktops) || [],
            activities: tasks.data(index, root.roleActivities) || []
        };
    }

    function toggleMinimizedChild(id, child) { root.applyToIndex(root.childIndex(id, child), "min"); }
    function toggleMaximizedChild(id, child) { root.applyToIndex(root.childIndex(id, child), "max"); }
    function toggleKeepAboveChild(id, child) { root.applyToIndex(root.childIndex(id, child), "above"); }
    function toggleKeepBelowChild(id, child) { root.applyToIndex(root.childIndex(id, child), "below"); }
    function toggleFullScreenChild(id, child) { root.applyToIndex(root.childIndex(id, child), "full"); }
    function moveToDesktopChild(id, child, desktopId) { root.applyToIndex(root.childIndex(id, child), "desktop", desktopId); }
    function moveToActivityChild(id, child, activityId) { root.applyToIndex(root.childIndex(id, child), "activity", activityId); }

    function activateChild(id, child) {
        const index = root.childIndex(id, child);
        return root.raise(index);
    }

    function setAppShade(id, shade, screen) {
        const list = root.filteredWindowIndexes(id, screen);
        if (list.length === 0)
            return false;
        let target = list[0];
        for (let i = 0; i < list.length; i++) {
            if (tasks.data(list[i], root.roleIsActive) === true) {
                target = list[i];
                break;
            }
        }
        const handle = root.windowHandle(target);
        return handle !== "" ? root.runShade(shade ? "shade" : "unshade", [handle]) : false;
    }

    function setAllShaded(id, shade, screen) {
        const handles = root.windowHandles(id, screen);
        return root.runShade(shade ? "shade" : "unshade", handles);
    }

    function shadeChild(id, child, shade) {
        const index = root.childIndex(id, child);
        if (!index || !index.valid)
            return false;
        const handle = root.windowHandle(index);
        return handle !== "" ? root.runShade(shade ? "shade" : "unshade", [handle]) : false;
    }

    function toggleShadeChild(id, child) {
        const index = root.childIndex(id, child);
        if (!index || !index.valid)
            return false;
        const handle = root.windowHandle(index);
        return handle !== "" ? root.runShade("toggle", [handle]) : false;
    }

    function toggleShade(id) {
        const index = root.targetWindowIndex(id);
        if (!index || !index.valid)
            return false;
        const handle = root.windowHandle(index);
        return handle !== "" ? root.runShade("toggle", [handle]) : false;
    }

    function cycleWindow(id, delta, screen) {
        const list = root.filteredWindowIndexes(id, screen);
        if (list.length === 0)
            return false;
        if (list.length === 1)
            return root.raise(list[0]);
        let cur = -1;
        for (let i = 0; i < list.length; i++) {
            if (tasks.data(list[i], root.roleIsActive) === true) {
                cur = i;
                break;
            }
        }
        const step = delta < 0 ? -1 : 1;
        const base = cur < 0 ? (step > 0 ? -1 : 0) : cur;
        const next = (base + step + list.length) % list.length;
        return root.raise(list[next]);
    }

    function targetWindowIndex(id) {
        const list = root.allWindowIndexes(id);
        if (list.length === 0)
            return null;
        for (let i = 0; i < list.length; i++) {
            if (tasks.data(list[i], root.roleIsActive) === true)
                return list[i];
        }
        return list[0];
    }

    function toggleKeepAbove(id) { root.applyToIndex(root.targetWindowIndex(id), "above"); }
    function toggleKeepBelow(id) { root.applyToIndex(root.targetWindowIndex(id), "below"); }
    function toggleMaximized(id) { root.applyToIndex(root.targetWindowIndex(id), "max"); }
    function toggleFullScreen(id) { root.applyToIndex(root.targetWindowIndex(id), "full"); }
    function moveToDesktop(id, desktopId) { root.applyToIndex(root.targetWindowIndex(id), "desktop", desktopId); }
    function moveToActivity(id, activityId) { root.applyToIndex(root.targetWindowIndex(id), "activity", activityId); }

    function desktopChildren(winState) {
        const ds = root.desktops;
        if (!winState || ds.length <= 1)
            return [];
        const onAll = !!winState.onAllDesktops;
        const vds = winState.virtualDesktops || [];
        const list = [
            { id: "desktop:__all__", label: "所有桌面", icon: onAll ? "check" : "windows", desktopId: "__all__" },
            { divider: true }
        ];
        for (let i = 0; i < ds.length; i++) {
            const cur = !onAll && vds.indexOf(ds[i].id) >= 0;
            list.push({ id: "desktop:" + i, label: ds[i].name, icon: cur ? "check" : "arrowUp", desktopId: ds[i].id });
        }
        return list;
    }

    function activityChildren(winState) {
        const acts = root.activities;
        if (!winState || acts.length <= 1)
            return [];
        const curActs = winState.activities || [];
        const onAll = curActs.length === 0;
        const list = [
            { id: "activity:__all__", label: "所有活动", icon: onAll ? "check" : "sparkles", activityId: "__all__" },
            { divider: true }
        ];
        for (let i = 0; i < acts.length; i++) {
            const cur = curActs.indexOf(acts[i].id) >= 0;
            list.push({ id: "activity:" + i, label: acts[i].name, icon: cur ? "check" : "chevronRight", activityId: acts[i].id });
        }
        return list;
    }

    function openUrlsWithApp(appId, urls) {
        if (!urls || urls.length === 0)
            return;
        const rawUrls = [];
        const localTargets = [];
        for (let i = 0; i < urls.length; i++) {
            const u = String(urls[i] || "").trim();
            if (!u)
                continue;
            rawUrls.push(u);
            if (u.startsWith("file://")) {
                try {
                    localTargets.push(decodeURIComponent(u.slice("file://".length)));
                } catch (e) {
                    localTargets.push(u.slice("file://".length));
                }
            } else {
                localTargets.push(u);
            }
        }
        if (rawUrls.length === 0)
            return;
        const entry = Favorites.lookup(appId) || root.resolveEntry(appId);
        if (entry && Launch.openWithEntry(entry, localTargets, rawUrls))
            return;
        for (let i = 0; i < rawUrls.length; i++)
            Launch.openUrl(rawUrls[i]);
    }

    function closeChild(id, child) {
        const index = root.childIndex(id, child);
        if (index && index.valid)
            tasks.requestClose(index);
    }

    function setAllMinimized(id, minimize) {
        const windows = root.windowsFor(id);
        for (let i = 0; i < windows.length; i++) {
            if (windows[i].minimized === minimize)
                continue;
            const index = root.childIndex(id, windows[i].child);
            if (index && index.valid)
                tasks.requestToggleMinimized(index);
        }
        root.scheduleSync();
    }

    function closeAll(id) {
        const list = root.allWindowIndexes(id);
        for (let i = list.length - 1; i >= 0; i--)
            tasks.requestClose(list[i]);
    }

    TaskManager.ActivityInfo {
        id: activityInfo
    }

    TaskManager.VirtualDesktopInfo {
        id: desktopInfo
    }

    Connections {
        target: activityInfo
        function onNamesOfRunningActivitiesChanged() { root.activityRev++; }
    }

    Connections {
        target: desktopInfo
        function onCurrentDesktopChanged() { rebuildTimer.restart(); }
    }

    TaskManager.TasksModel {
        id: tasks
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        activity: activityInfo.currentActivity
        filterByActivity: Config.filterByActivity
        filterByCurrentVirtualDesktop: Config.filterByDesktop
        onCountChanged: rebuildTimer.restart()
        onActiveTaskChanged: {
            rebuildTimer.restart();
            root.activeWindowSwitched();
        }
        onDataChanged: rebuildTimer.restart()
        onModelReset: rebuildTimer.restart()
        onLayoutChanged: rebuildTimer.restart()
        onRowsInserted: rebuildTimer.restart()
        onRowsRemoved: rebuildTimer.restart()
        onRowsMoved: rebuildTimer.restart()
    }

    Timer {
        id: rebuildTimer
        interval: 40
        onTriggered: root.rebuild()
    }

    Timer {
        id: actionSyncTimer
        interval: 70
        repeat: true
        onTriggered: {
            root.rebuild();
            if (root.actionSyncTicks > 1) {
                root.actionSyncTicks--;
            } else {
                root.actionSyncTicks = 0;
                stop();
            }
        }
    }

    function syncNow() {
        root.rebuild();
    }

    function scheduleSync() {
        root.actionSyncTicks = 4;
        actionSyncTimer.restart();
    }

    Timer {
        id: tasksReadyTimer
        interval: 120
        repeat: false
        onTriggered: {
            root.rebuild();
            root.ready = true;
        }
    }

    function isSelfEntry(id, appId) {
        const a = root.key(id);
        const b = root.key(appId);
        return a === "org.quickshell.future-dock" || b === "org.quickshell.future-dock"
            || a === "org.quickshell.future-shell" || b === "org.quickshell.future-shell"
            || a === "org.quickshell" || b === "org.quickshell"
            || a === "quickshell" || b === "quickshell"
            || a === "future-dock" || b === "future-dock"
            || a === "future-dockbar" || b === "future-dockbar"
            || a === "future-shell" || b === "future-shell";
    }

    function rebuild() {
        const next = ({});
        const winList = [];
        for (let i = 0; i < tasks.count; i++) {
            const row = tasks.index(i, 0);
            if (!tasks.data(row, root.roleIsWindow))
                continue;
            if (tasks.data(row, root.roleSkipTaskbar) === true)
                continue;
            const launcherUrl = tasks.data(row, root.roleLauncherUrl);
            const appId = tasks.data(row, root.roleAppId);
            const appName = tasks.data(row, root.roleAppName);
            const icon = tasks.data(row, Qt.DecorationRole);
            const id = root.resolveTaskKey(launcherUrl, appId, appName);
            if (id === "" || root.isSelfEntry(id, appId))
                continue;

            const grouped = tasks.data(row, root.roleIsGroupParent) === true && tasks.rowCount(row) > 0;
            const windows = grouped ? Math.max(1, tasks.rowCount(row)) : 1;
            let rec = next[id];
            if (!rec) {
                rec = {
                    rows: [],
                    windows: 0,
                    active: false,
                    minimized: 0,
                    keepAbove: false,
                    maximized: false,
                    demanding: false,
                    titles: [],
                    winEntries: [],
                    appId: appId || id,
                    name: appName || id,
                    icon: icon || id
                };
                next[id] = rec;
            }
            rec.rows.push(i);
            rec.windows += windows;
            rec.active = rec.active || tasks.data(row, root.roleIsActive) === true;

            const pushWindow = (idx, childIdx) => {
                if (tasks.data(idx, root.roleSkipTaskbar) === true)
                    return;
                const wActive = tasks.data(idx, root.roleIsActive) === true;
                const wMin = tasks.data(idx, root.roleIsMinimized) === true;
                const wHid = tasks.data(idx, root.roleIsHidden) === true;
                const wMax = tasks.data(idx, root.roleIsMaximized) === true;
                const wFull = tasks.data(idx, root.roleIsFullScreen) === true;
                const wAbove = tasks.data(idx, root.roleIsKeepAbove) === true;
                const wBelow = tasks.data(idx, root.roleIsKeepBelow) === true;
                const wDemand = tasks.data(idx, root.roleIsDemandingAttention) === true;
                const geom = root.toBox(tasks.data(idx, root.roleGeometry));
                const screenGeom = root.toBox(tasks.data(idx, root.roleScreenGeometry));
                if (wActive)
                    rec.active = true;
                if (wMin)
                    rec.minimized++;
                if (wAbove)
                    rec.keepAbove = true;
                if (wMax)
                    rec.maximized = true;
                if (wDemand)
                    rec.demanding = true;
                const rawDesks = tasks.data(idx, root.roleVirtualDesktops);
                const desks = [];
                if (rawDesks && rawDesks.length !== undefined) {
                    for (let d = 0; d < rawDesks.length; d++)
                        desks.push(String(rawDesks[d]));
                } else if (rawDesks !== undefined && rawDesks !== null && String(rawDesks) !== "") {
                    desks.push(String(rawDesks));
                }
                const onAll = tasks.data(idx, root.roleIsOnAllVirtualDesktops) === true;
                const winTitle = String(tasks.data(idx, Qt.DisplayRole) || "");
                const handleStr = root.windowHandle(idx);
                const winId = handleStr !== "" ? handleStr : (id + "#" + i + ":" + childIdx);
                rec.titles.push(winTitle);
                const entry = {
                    appKey: id,
                    winId: winId,
                    title: winTitle,
                    desktops: desks,
                    onAllDesktops: onAll,
                    row: i,
                    child: childIdx,
                    active: wActive,
                    minimized: wMin,
                    hidden: wHid,
                    maximized: wMax,
                    fullscreen: wFull,
                    keepAbove: wAbove,
                    keepBelow: wBelow,
                    demanding: wDemand,
                    geom: geom,
                    screenGeom: screenGeom
                };
                if (wActive && !wMin && !wHid)
                    root._lastActiveIdentity = winId;
                rec.winEntries.push(entry);
                winList.push(entry);
            };

            if (grouped) {
                const count = tasks.rowCount(row);
                for (let c = 0; c < count; c++) {
                    const child = tasks.index(c, 0, row);
                    if (child && child.valid)
                        pushWindow(child, c);
                }
            } else {
                pushWindow(row, 0);
            }
        }

        const parts = [];
        const structParts = [];
        for (const id of Object.keys(next).sort()) {
            const rec = next[id];
            const geomSig = rec.winEntries.map(w =>
                (w.active ? "A" : "")
                + (w.minimized ? "m" : "v")
                + (w.hidden ? "h" : "")
                + (w.maximized ? "M" : "")
                + (w.fullscreen ? "F" : "")
                + (w.demanding ? "!" : "")
                + (w.keepAbove ? "^" : "")
                + (w.keepBelow ? "_" : "")
                + Math.round(w.geom.x / 8) + "," + Math.round(w.geom.y / 8) + ","
                + Math.round(w.geom.w / 8) + "," + Math.round(w.geom.h / 8)
                + ":" + (w.onAllDesktops ? "*" : (w.desktops || []).join(","))
            ).join(";") + "@" + String(desktopInfo.currentDesktop || "");
            structParts.push(id + ":" + rec.windows);
            parts.push(id + ":" + rec.windows + ":" + rec.active + ":" + rec.minimized + ":" + geomSig + ":" + rec.titles.join("\t"));
        }
        const signature = parts.join("|");
        const structSig = structParts.join("|");
        if (winList.length > 0 && !root.ready)
            root.ready = true;
        if (signature === root.signature)
            return;
        root.signature = signature;
        root.windowList = winList;
        root.apps = next;
        if (structSig !== root._structureSig) {
            root._structureSig = structSig;
            root.structureRevision++;
        }
        root.revision++;
    }

    Connections {
        target: ShellBridge
        function onRaiseAppRequested(appId, title) {
            root.raiseByHint(appId, title);
        }
    }

    Component.onCompleted: {
        rebuild();
        tasksReadyTimer.start();
    }
}
