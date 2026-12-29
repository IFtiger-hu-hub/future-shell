pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../tray/theme"
import "../dock" as DockMod

// Manages the Material 3 Expressive Desktop Widgets catalog, per-screen layout,
// persistence (~/.config/quickshell/future-shell/desktop-widgets.json), and habit states.
Singleton {
    id: root

    readonly property int cellSize: 88
    readonly property int cellGap: 14
    readonly property int gridStep: 16

    readonly property string configDir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/quickshell/future-shell"
    readonly property string statePath: configDir + "/desktop-widgets.json"

    property bool editMode: false
    property bool wantKeyboardFocus: false
    property bool ready: false
    property bool _suppressSave: true
    property real globalScale: 1.0

    function setKeyboardFocus(want) {
        wantKeyboardFocus = !!want;
    }

    // Placed widget instances: [{ instanceId, widgetId, screenName, x, y, cols, rows, scale }]
    property var instances: []

    // Daily water intake habit state (auto-resets each new day)
    property int waterMl: 750
    property int waterGoalMl: 2000
    property string waterDate: ""

    // Tactile Bento suite persisted states
    property string bentoNoteText: "六点回家，\n冰箱里留了热汤！"
    property string bentoNoteAuthor: "便签"
    property string bentoNoteTime: "08:40"

    property int bentoBudgetLimit: 100
    property string bentoBudgetDate: ""
    property var bentoExpenses: [
        { label: "地铁通勤", amount: 4.0 },
        { label: "拿铁咖啡", amount: 16.5 },
        { label: "生鲜果蔬", amount: 28.5 }
    ]

    property var bentoRestockItems: [
        { key: "paper",  label: "抽纸",   kind: "paper",  checked: false },
        { key: "coffee", label: "咖啡豆", kind: "coffee", checked: true },
        { key: "wash",   label: "洗衣液", kind: "wash",   checked: false },
        { key: "paste",  label: "牙膏",   kind: "paste",  checked: true }
    ]

    property string bentoHabitWeek: ""
    property int bentoHabitPreset: 0
    property var bentoHabitSlots: [1, 1, 1, 1, 0, 0, 0,  1, 1, 1, 0, 0, 0, 0]

    property var bentoEvents: [
        { id: 1, title: "设计评审", meta: "会议室 4", start: 10.5, dur: 1.0,  tone: "ink" },
        { id: 2, title: "午餐小聚", meta: "与伙伴",   start: 12.5, dur: 1.0,  tone: "yellow" },
        { id: 3, title: "代码走查", meta: "线上同步", start: 15.0, dur: 1.25, tone: "green" }
    ]

    property string bentoWifiPass: ""
    property string bentoQrMode: "wifi"

    readonly property var categories: [
        { key: "all",          label: "全部",         icon: "apps" },
        { key: "bento",        label: "微拟物 Bento", icon: "grid_view" },
        { key: "clock",        label: "时钟与专注",   icon: "schedule" },
        { key: "media",        label: "媒体播放",     icon: "music_note" },
        { key: "battery",      label: "电池与设备",   icon: "battery_full" },
        { key: "system",       label: "系统监控",     icon: "memory" },
        { key: "controls",     label: "快捷开关",     icon: "tune" },
        { key: "productivity", label: "效率与生活",   icon: "event_note" }
    ]

    readonly property var catalog: [
        // 0. 微拟物 Tactile Bento 系列（保留原有 M3 组件，独立新增可选套装）
        { id: "bento-water",         title: "8杯刻度饮水卡",   category: "bento", cols: 3, rows: 2, desc: "8 只梯形水杯液位上涨动画 · 时间刻度 · 打卡与撤销", file: "items/BentoWaterWidget.qml" },
        { id: "bento-flip-calendar", title: "机械翻页日历卡",   category: "bento", cols: 2, rows: 2, desc: "叠层纸本 + 金属孔转轴折页翻转 · 农历节气与调休", file: "items/BentoFlipCalendarWidget.qml" },
        { id: "bento-budget",        title: "预算与锯齿小票",   category: "bento", cols: 3, rows: 2, desc: "左侧今日预算进度条与快记 · 右侧锯齿热敏纸质账单", file: "items/BentoBudgetReceiptWidget.qml" },
        { id: "bento-sticky-note",   title: "暖黄卷角手写便签", category: "bento", cols: 2, rows: 2, desc: "右下立体卷角折页阴影 · 楷书手写感与桌面原地编辑", file: "items/BentoStickyNoteWidget.qml" },
        { id: "bento-habit-matrix",  title: "早晚打卡周矩阵",   category: "bento", cols: 3, rows: 2, desc: "双色维他命/微习惯图例切换 · 7×2 早晚网格单步打卡", file: "items/BentoHabitMatrixWidget.qml" },
        { id: "bento-restock",       title: "待补货微图标格",   category: "bento", cols: 2, rows: 2, desc: "2×2 彩色日用品拟物插画格 · 单击切换待补与已齐", file: "items/BentoRestockWidget.qml" },
        { id: "bento-rain",          title: "降雨时间轴预报",   category: "bento", cols: 2, rows: 2, desc: "小黄伞 + 动态斜雨滴画布 · 底部逐时拖拽时间游标", file: "items/BentoRainForecastWidget.qml" },
        { id: "bento-wifi-qr",       title: "取景框扫码卡片",   category: "bento", cols: 2, rows: 2, desc: "暖黄四角取景框 · 支持访客 Wi-Fi 码与剪贴板快扫", file: "items/BentoWifiQrWidget.qml" },
        { id: "bento-timeline",      title: "日程红线时间轴",   category: "bento", cols: 3, rows: 2, desc: "下一场倒计时 + 全宽日程色块与实时推进红线游标", file: "items/BentoTimelineWidget.qml" },

        // 1. 时钟与专注
        { id: "clock-flower",     title: "花瓣指针时钟",   category: "clock",        cols: 2, rows: 2, desc: "12 瓣有机花形表盘 · 撞色指针与今日胶囊",   file: "items/ClockFlowerWidget.qml" },
        { id: "clock-pill",       title: "双层胶囊时钟",   category: "clock",        cols: 2, rows: 2, desc: "主色与容器色堆叠大号数字 · 星期显示",       file: "items/ClockPillWidget.qml" },
        { id: "focus-timer",      title: "番茄波浪倒计时", category: "clock",        cols: 2, rows: 2, desc: "±5m 微调 · 一键重置 · 波浪进度与花瓣启停",   file: "items/FocusTimerWidget.qml" },

        // 2. 媒体播放
        { id: "media-vinyl",      title: "花瓣唱片播放器", category: "media",        cols: 2, rows: 3, desc: "可拖拽进度 · 滚轮调音量 · 多播放器一键切源", file: "items/MediaVinylWidget.qml" },
        { id: "media-wave",       title: "波浪胶囊媒体条", category: "media",        cols: 3, rows: 1, desc: "点选跳进度 · 滚轮调音量 · 切歌与播放控制",   file: "items/MediaWaveWidget.qml" },

        // 3. 电池与设备
        { id: "battery-segments", title: "分段胶囊电量",   category: "battery",      cols: 2, rows: 1, desc: "8 段电量条 + 一键切换省电/平衡/性能模式",   file: "items/BatterySegmentsWidget.qml" },
        { id: "battery-ring",     title: "环形设备电量",   category: "battery",      cols: 2, rows: 2, desc: "分段圆环进度 · 蓝牙耳机与电池状态",         file: "items/BatteryRingWidget.qml" },
        { id: "battery-vertical", title: "竖向液位电池",   category: "battery",      cols: 1, rows: 2, desc: "闪电徽章 · 竖向实心主色液位填充",           file: "items/BatteryVerticalWidget.qml" },

        // 4. 系统监控
        { id: "sys-cpu",          title: "CPU 与存储监控", category: "system",       cols: 2, rows: 2, desc: "点击切换 CPU+温度 / 内存+磁盘双页 · 即时刷新", file: "items/SysCpuWidget.qml" },
        { id: "sys-storage",      title: "磁盘存储空间",   category: "system",       cols: 2, rows: 1, desc: "根分区剩余 GB 大字 + 胶囊使用率",           file: "items/SysStorageWidget.qml" },
        { id: "sys-memory",       title: "内存实时监测",   category: "system",       cols: 2, rows: 1, desc: "内存占用百分比与已用/总计容量",             file: "items/SysMemoryWidget.qml" },

        // 5. 快捷开关
        { id: "control-sliders",  title: "音量与亮度滑块", category: "controls",     cols: 2, rows: 2, desc: "桌面直接拖拽调节系统音量(可静音)与屏幕亮度", file: "items/ControlSlidersWidget.qml" },
        { id: "toggle-wifi",      title: "Wi-Fi 花瓣大圆", category: "controls",     cols: 2, rows: 2, desc: "一键开关 Wi-Fi + 底部胶囊直达选网面板",     file: "items/ToggleWifiWidget.qml" },
        { id: "toggle-quick-bar", title: "三联快捷开关",   category: "controls",     cols: 3, rows: 1, desc: "深色模式 · 勿扰 · 护眼夜览 撞色三联胶囊",   file: "items/ToggleQuickBarWidget.qml" },
        { id: "toggle-bluetooth", title: "蓝牙胶囊开关",   category: "controls",     cols: 2, rows: 1, desc: "一键开关蓝牙 + 右侧直达蓝牙设备配对列表",   file: "items/ToggleBluetoothWidget.qml" },

        // 6. 效率与生活
        { id: "weather-card",     title: "多视图天气工作台", category: "productivity", cols: 2, rows: 3, desc: "原地切换 多日预报 / 逐时预报 / 体感湿度风速", file: "items/WeatherCardWidget.qml" },
        { id: "calendar-month",   title: "交互式农历月历", category: "productivity", cols: 3, rows: 2, desc: "支持前后翻月 · 点选任意日查农历节气与调休", file: "items/CalendarMonthWidget.qml" },
        { id: "todo-notes",       title: "桌面待办清单",   category: "productivity", cols: 2, rows: 2, desc: "桌面直接打字新增待办 · 勾选 · 筛选与清已完", file: "items/TodoNotesWidget.qml" },
        { id: "clipboard-quick",  title: "分类智能剪贴板", category: "productivity", cols: 3, rows: 2, desc: "6 类胶囊筛选 · 色块/缩略图预览 · 链接直开与收藏", file: "items/ClipboardQuickWidget.qml" },
        { id: "habit-water",      title: "喝水打卡计次",   category: "productivity", cols: 3, rows: 2, desc: "支持 ±250ml 增减与每日目标切换 · 自动跨日重置", file: "items/HabitWaterWidget.qml" }
    ]

    function metaFor(widgetId) {
        for (let i = 0; i < catalog.length; i++) {
            if (catalog[i].id === widgetId)
                return catalog[i];
        }
        return null;
    }

    function sourceFor(widgetId) {
        const m = metaFor(widgetId);
        return m ? Qt.resolvedUrl(m.file) : "";
    }

    function pixelWidth(cols) {
        const c = Math.max(1, Math.min(4, Number(cols) || 2));
        return c * cellSize + (c - 1) * cellGap;
    }

    function pixelHeight(rows) {
        const r = Math.max(1, Math.min(4, Number(rows) || 2));
        return r * cellSize + (r - 1) * cellGap;
    }

    function clampScale(v) {
        const n = Number(v);
        if (!isFinite(n) || n <= 0)
            return 1.0;
        return Math.round(Math.max(0.75, Math.min(2.20, n)) * 20) / 20;
    }

    function instanceScale(inst) {
        return clampScale(inst && inst.scale !== undefined ? inst.scale : 1.0);
    }

    function screenSizeFor(screenName) {
        const target = screenName || ThemeState.effectivePrimary || "";
        const scr = ThemeState.screenByName(target) || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
        return {
            w: scr && scr.width > 0 ? scr.width : 0,
            h: scr && scr.height > 0 ? scr.height : 0
        };
    }

    // Safe screen margins: keeps hover action pills inside the bezel and avoids overlapping always-visible TrayBar & Dockbar
    function safeMarginsFor(screenName) {
        const base = 14;
        let left = base, right = base, top = base, bottom = base;
        const target = screenName || ThemeState.effectivePrimary || "";
        if (ThemeState.barHideMode === "always") {
            const trayEdge = ThemeState.edgeFor(target);
            const trayClearance = ThemeState.sc(66);
            if (trayEdge === "left") left = Math.max(left, trayClearance);
            else if (trayEdge === "right") right = Math.max(right, trayClearance);
            else if (trayEdge === "top") top = Math.max(top, trayClearance);
            else if (trayEdge === "bottom") bottom = Math.max(bottom, trayClearance);
        }
        if (DockMod.Config.hideModeFor(target) === "always") {
            const dockEdge = DockMod.Config.positionFor(target);
            const dockClearance = DockMod.Config.iconSizeFor(target) + 34;
            if (dockEdge === "left") left = Math.max(left, dockClearance);
            else if (dockEdge === "right") right = Math.max(right, dockClearance);
            else if (dockEdge === "top") top = Math.max(top, dockClearance);
            else if (dockEdge === "bottom") bottom = Math.max(bottom, dockClearance);
        }
        return { left: left, right: right, top: top, bottom: bottom };
    }

    function maxEffectiveScaleFor(cols, rows, sw, sh, screenName) {
        if (!sw || !sh || sw <= 100 || sh <= 100)
            return 3.5;
        const bw = Math.max(1, pixelWidth(cols));
        const bh = Math.max(1, pixelHeight(rows));
        const m = safeMarginsFor(screenName);
        const availW = Math.max(120, sw - m.left - m.right);
        const availH = Math.max(120, sh - m.top - m.bottom);
        return Math.max(0.55, Math.min(3.5, (availW * 0.94) / bw, (availH * 0.94) / bh));
    }

    function effectiveScaleFor(inst, sw, sh, overrideLocalScale) {
        const cols = inst ? inst.cols : 2;
        const rows = inst ? inst.rows : 2;
        const scrName = inst ? (inst.screenName || "") : "";
        let cw = Number(sw) || 0;
        let ch = Number(sh) || 0;
        if (cw <= 0 || ch <= 0) {
            const sz = screenSizeFor(scrName);
            cw = sz.w;
            ch = sz.h;
        }
        const localS = (overrideLocalScale !== undefined && overrideLocalScale > 0)
            ? Math.max(0.75, Math.min(2.20, Number(overrideLocalScale)))
            : instanceScale(inst);
        const rawEff = globalScale * localS;
        const maxEff = maxEffectiveScaleFor(cols, rows, cw, ch, scrName);
        return Math.min(rawEff, maxEff);
    }

    function effectiveWidth(inst, sw, sh) {
        const s = effectiveScaleFor(inst, sw, sh, -1);
        return Math.round(pixelWidth(inst ? inst.cols : 2) * s);
    }

    function effectiveHeight(inst, sw, sh) {
        const s = effectiveScaleFor(inst, sw, sh, -1);
        return Math.round(pixelHeight(inst ? inst.rows : 2) * s);
    }

    function safeBoundsFor(screenName, sw, sh, wPx, hPx) {
        const m = safeMarginsFor(screenName);
        const minX = m.left;
        const minY = m.top;
        const maxX = Math.max(minX, Math.floor(sw - wPx - m.right));
        const maxY = Math.max(minY, Math.floor(sh - hPx - m.bottom));
        return { minX: minX, minY: minY, maxX: maxX, maxY: maxY };
    }

    // Proportionally remaps saved coordinates when output scale/resolution changes, and clamps strictly inside safe bounds
    function resolvePosition(inst, sw, sh, overrideW, overrideH) {
        const rawX = inst ? (Number(inst.x) || 48) : 48;
        const rawY = inst ? (Number(inst.y) || 48) : 48;
        const scrName = inst ? (inst.screenName || "") : "";
        let cw = Number(sw) || 0;
        let ch = Number(sh) || 0;
        if (cw <= 0 || ch <= 0) {
            const sz = screenSizeFor(scrName);
            cw = sz.w;
            ch = sz.h;
        }
        if (cw <= 100 || ch <= 100)
            return { x: rawX, y: rawY };

        const wPx = (overrideW !== undefined && overrideW > 0) ? overrideW : effectiveWidth(inst, cw, ch);
        const hPx = (overrideH !== undefined && overrideH > 0) ? overrideH : effectiveHeight(inst, cw, ch);
        const b = safeBoundsFor(scrName, cw, ch, wPx, hPx);

        let mappedX = rawX;
        let mappedY = rawY;
        const refW = inst ? (Number(inst.refW) || 0) : 0;
        const refH = inst ? (Number(inst.refH) || 0) : 0;

        if (refW > 200 && refH > 200 && (Math.abs(refW - cw) > 4 || Math.abs(refH - ch) > 4)) {
            const m = safeMarginsFor(scrName);
            const oldSpanX = Math.max(1, refW - wPx - m.left - m.right);
            const oldSpanY = Math.max(1, refH - hPx - m.top - m.bottom);
            const rx = Math.max(0, Math.min(1, (rawX - m.left) / oldSpanX));
            const ry = Math.max(0, Math.min(1, (rawY - m.top) / oldSpanY));
            mappedX = Math.round((b.minX + rx * Math.max(0, b.maxX - b.minX)) / gridStep) * gridStep;
            mappedY = Math.round((b.minY + ry * Math.max(0, b.maxY - b.minY)) / gridStep) * gridStep;
        }

        return {
            x: Math.max(b.minX, Math.min(b.maxX, mappedX)),
            y: Math.max(b.minY, Math.min(b.maxY, mappedY))
        };
    }

    function reconcileScreenPositions() {
        if (!ready)
            return;
        const cur = instances || [];
        if (cur.length === 0)
            return;
        const pri = ThemeState.effectivePrimary || "";
        let changed = false;
        const next = cur.map(it => {
            if (!it)
                return it;
            const target = it.screenName || pri;
            const sz = screenSizeFor(target);
            if (sz.w <= 100 || sz.h <= 100)
                return it;
            const pos = resolvePosition(it, sz.w, sz.h);
            if (it.x === pos.x && it.y === pos.y && it.refW === sz.w && it.refH === sz.h)
                return it;
            changed = true;
            return Object.assign({}, it, {
                x: pos.x,
                y: pos.y,
                refW: sz.w,
                refH: sz.h
            });
        });
        if (changed) {
            instances = next;
            saveState();
        }
    }

    function setGlobalScale(v) {
        const next = Math.round(Math.max(0.75, Math.min(1.60, Number(v) || 1.0)) * 20) / 20;
        if (Math.abs(globalScale - next) < 0.001)
            return;
        globalScale = next;
        reconcileScreenPositions();
        saveState();
    }

    function setInstanceScale(instanceId, scaleVal, optX, optY) {
        const cur = instances || [];
        const s = clampScale(scaleVal);
        const pri = ThemeState.effectivePrimary || "";
        let changed = false;
        const next = cur.map(it => {
            if (!it || it.instanceId !== instanceId)
                return it;
            const target = it.screenName || pri;
            const sz = screenSizeFor(target);
            const updated = Object.assign({}, it, { scale: s });
            if (optX !== undefined && isFinite(optX))
                updated.x = Math.round(optX / gridStep) * gridStep;
            if (optY !== undefined && isFinite(optY))
                updated.y = Math.round(optY / gridStep) * gridStep;
            if (sz.w > 100 && sz.h > 100) {
                const pos = resolvePosition(updated, sz.w, sz.h);
                updated.x = pos.x;
                updated.y = pos.y;
                updated.refW = sz.w;
                updated.refH = sz.h;
            }
            if (Math.abs(instanceScale(it) - s) < 0.001 && it.x === updated.x && it.y === updated.y)
                return it;
            changed = true;
            return updated;
        });
        if (changed) {
            instances = next;
            saveState();
        }
    }

    function countOf(widgetId) {
        const list = instances || [];
        let n = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].widgetId === widgetId)
                n++;
        }
        return n;
    }

    function countOfOnScreen(widgetId, screenName) {
        const list = instances || [];
        const pri = ThemeState.effectivePrimary || screenName;
        let n = 0;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it || it.widgetId !== widgetId)
                continue;
            const target = it.screenName || pri;
            if (!screenName || target === screenName)
                n++;
        }
        return n;
    }

    function instancesForScreen(screenName) {
        const list = instances || [];
        const pri = ThemeState.effectivePrimary || screenName;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it)
                continue;
            const target = it.screenName || pri;
            if (target === screenName)
                out.push(it);
        }
        return out;
    }

    function _todayStr() {
        const d = new Date();
        const m = d.getMonth() + 1;
        const day = d.getDate();
        return d.getFullYear() + "-" + (m < 10 ? "0" + m : m) + "-" + (day < 10 ? "0" + day : day);
    }

    function _ensureWaterToday() {
        const today = _todayStr();
        if (waterDate !== today) {
            waterDate = today;
            waterMl = 0;
        }
    }

    function addWater(deltaMl) {
        _ensureWaterToday();
        waterMl = Math.max(0, Math.min(waterGoalMl * 2, waterMl + (Number(deltaMl) || 250)));
        saveState();
    }

    function resetWater() {
        waterDate = _todayStr();
        waterMl = 0;
        saveState();
    }

    function setWaterGlasses(glassCount) {
        _ensureWaterToday();
        const g = Math.max(0, Math.min(16, Math.round(Number(glassCount) || 0)));
        waterMl = g * 250;
        saveState();
    }

    function updateBentoNote(textVal, authorVal) {
        const cleaned = String(textVal !== undefined ? textVal : "").trim();
        bentoNoteText = cleaned !== "" ? cleaned : "写点备忘贴在桌面...";
        if (authorVal !== undefined && String(authorVal).trim() !== "")
            bentoNoteAuthor = String(authorVal).trim();
        bentoNoteTime = Qt.formatTime(new Date(), "HH:mm");
        saveState();
    }

    function addBentoExpense(labelVal, amountVal) {
        const amt = Math.round(Math.max(0.1, Number(amountVal) || 0) * 100) / 100;
        const lbl = String(labelVal || "日常开销").trim() || "日常开销";
        const today = _todayStr();
        const base = (bentoBudgetDate === today || bentoBudgetDate === "") ? (bentoExpenses || []).slice() : [];
        bentoBudgetDate = today;
        base.push({ label: lbl, amount: amt });
        bentoExpenses = base.slice(-12);
        saveState();
    }

    function undoBentoExpense() {
        const cur = (bentoExpenses || []).slice();
        if (cur.length === 0)
            return;
        cur.pop();
        bentoExpenses = cur;
        saveState();
    }

    function cycleBentoBudgetLimit() {
        const presets = [50, 100, 150, 200, 300];
        const idx = presets.indexOf(bentoBudgetLimit);
        bentoBudgetLimit = presets[(idx + 1) % presets.length];
        saveState();
    }

    function toggleBentoRestock(idx) {
        const cur = (bentoRestockItems || []).slice();
        if (idx < 0 || idx >= cur.length || !cur[idx])
            return;
        cur[idx] = Object.assign({}, cur[idx], { checked: !cur[idx].checked });
        bentoRestockItems = cur;
        saveState();
    }

    function resetBentoRestock() {
        bentoRestockItems = (bentoRestockItems || []).map(it => Object.assign({}, it, { checked: false }));
        saveState();
    }

    function _isoWeekKey() {
        const d = new Date();
        const jan1 = new Date(d.getFullYear(), 0, 1);
        const days = Math.floor((d - jan1) / 86400000);
        const wk = Math.ceil((days + jan1.getDay() + 1) / 7);
        return d.getFullYear() + "-W" + wk;
    }

    function _ensureHabitWeek() {
        const wk = _isoWeekKey();
        if (bentoHabitWeek !== "" && bentoHabitWeek !== wk) {
            bentoHabitSlots = [0, 0, 0, 0, 0, 0, 0,  0, 0, 0, 0, 0, 0, 0];
        }
        bentoHabitWeek = wk;
    }

    function toggleBentoHabitSlot(slotIdx) {
        _ensureHabitWeek();
        const cur = (bentoHabitSlots || []).slice();
        while (cur.length < 14)
            cur.push(0);
        if (slotIdx < 0 || slotIdx >= 14)
            return;
        cur[slotIdx] = cur[slotIdx] ? 0 : 1;
        bentoHabitSlots = cur;
        saveState();
    }

    function cycleBentoHabitPreset() {
        bentoHabitPreset = (bentoHabitPreset + 1) % 3;
        saveState();
    }

    function addBentoEvent(titleVal, metaVal, startHour, durHours, toneVal) {
        const cur = (bentoEvents || []).slice();
        const st = Math.max(8.0, Math.min(20.5, Number(startHour) || 10.0));
        const dr = Math.max(0.5, Math.min(4.0, Number(durHours) || 1.0));
        cur.push({
            id: Date.now() % 1000000,
            title: String(titleVal || "新日程").trim() || "新日程",
            meta: String(metaVal || "").trim(),
            start: st,
            dur: dr,
            tone: String(toneVal || "ink")
        });
        cur.sort((a, b) => (Number(a.start) || 0) - (Number(b.start) || 0));
        bentoEvents = cur.slice(0, 8);
        saveState();
    }

    function removeBentoEvent(evId) {
        const cur = (bentoEvents || []).filter(it => it && it.id !== evId);
        bentoEvents = cur;
        saveState();
    }

    function resetBentoEvents() {
        bentoEvents = [
            { id: 1, title: "设计评审", meta: "会议室 4", start: 10.5, dur: 1.0,  tone: "ink" },
            { id: 2, title: "午餐小聚", meta: "与伙伴",   start: 12.5, dur: 1.0,  tone: "yellow" },
            { id: 3, title: "代码走查", meta: "线上同步", start: 15.0, dur: 1.25, tone: "green" }
        ];
        saveState();
    }

    function setBentoWifiPass(passVal) {
        bentoWifiPass = String(passVal !== undefined ? passVal : "");
        saveState();
    }

    function setBentoQrMode(modeVal) {
        bentoQrMode = (modeVal === "clipboard") ? "clipboard" : "wifi";
        saveState();
    }

    function _findFreeSpot(screenName, wPx, hPx) {
        const scr = ThemeState.screenByName(screenName) || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
        const sw = scr ? scr.width : 1920;
        const sh = scr ? scr.height : 1080;
        const existing = instancesForScreen(screenName);
        const b = safeBoundsFor(screenName, sw, sh, wPx, hPx);
        const startX = Math.max(48, b.minX);
        const startY = Math.max(48, b.minY);
        const maxX = Math.max(startX, b.maxX);
        const maxY = Math.max(startY, Math.min(b.maxY, sh - hPx - 96));
        const stepX = cellSize + cellGap;
        const stepY = cellSize + cellGap;

        for (let y = startY; y <= maxY; y += stepY) {
            for (let x = startX; x <= maxX; x += stepX) {
                let hit = false;
                for (let i = 0; i < existing.length; i++) {
                    const e = existing[i];
                    const ep = resolvePosition(e, sw, sh);
                    const ew = effectiveWidth(e, sw, sh);
                    const eh = effectiveHeight(e, sw, sh);
                    if (x < ep.x + ew + 10 && x + wPx + 10 > ep.x && y < ep.y + eh + 10 && y + hPx + 10 > ep.y) {
                        hit = true;
                        break;
                    }
                }
                if (!hit)
                    return { x: Math.min(b.maxX, Math.round(x)), y: Math.min(b.maxY, Math.round(y)) };
            }
        }
        return {
            x: Math.max(b.minX, Math.min(b.maxX, Math.round(startX + (existing.length % 5) * 28))),
            y: Math.max(b.minY, Math.min(b.maxY, Math.round(startY + (existing.length % 4) * 28)))
        };
    }

    function addWidget(widgetId, screenName) {
        const meta = metaFor(widgetId);
        if (!meta)
            return "";
        const targetScreen = screenName || ThemeState.activeScreenName || ThemeState.effectivePrimary || "";
        const sz = screenSizeFor(targetScreen);
        const tempInst = { cols: meta.cols, rows: meta.rows, screenName: targetScreen, scale: 1.0 };
        const wPx = effectiveWidth(tempInst, sz.w, sz.h);
        const hPx = effectiveHeight(tempInst, sz.w, sz.h);
        const pos = _findFreeSpot(targetScreen, wPx, hPx);
        const instId = widgetId + "-" + Date.now().toString(36) + "-" + Math.floor(Math.random() * 999);
        const next = (instances || []).slice();
        next.push({
            instanceId: instId,
            widgetId: widgetId,
            screenName: targetScreen,
            x: pos.x,
            y: pos.y,
            refW: sz.w > 0 ? sz.w : undefined,
            refH: sz.h > 0 ? sz.h : undefined,
            cols: meta.cols,
            rows: meta.rows,
            scale: 1.0
        });
        instances = next;
        saveState();
        return instId;
    }

    function removeInstance(instanceId) {
        const cur = instances || [];
        const next = cur.filter(it => it && it.instanceId !== instanceId);
        if (next.length !== cur.length) {
            instances = next;
            saveState();
        }
    }

    function removeLatestOf(widgetId) {
        removeLatestOnScreen(widgetId, "");
    }

    function removeLatestOnScreen(widgetId, screenName) {
        const cur = (instances || []).slice();
        const pri = ThemeState.effectivePrimary || screenName;
        for (let i = cur.length - 1; i >= 0; i--) {
            const it = cur[i];
            if (!it || it.widgetId !== widgetId)
                continue;
            const target = it.screenName || pri;
            if (screenName && target !== screenName)
                continue;
            cur.splice(i, 1);
            instances = cur;
            saveState();
            return;
        }
    }

    function moveInstance(instanceId, x, y) {
        const cur = instances || [];
        const pri = ThemeState.effectivePrimary || "";
        let changed = false;
        const next = cur.map(it => {
            if (!it || it.instanceId !== instanceId)
                return it;
            const target = it.screenName || pri;
            const sz = screenSizeFor(target);
            let sx = Math.max(8, Math.round(x / gridStep) * gridStep);
            let sy = Math.max(8, Math.round(y / gridStep) * gridStep);
            if (sz.w > 100 && sz.h > 100) {
                const b = safeBoundsFor(target, sz.w, sz.h, effectiveWidth(it, sz.w, sz.h), effectiveHeight(it, sz.w, sz.h));
                sx = Math.max(b.minX, Math.min(b.maxX, sx));
                sy = Math.max(b.minY, Math.min(b.maxY, sy));
            }
            if (it.x === sx && it.y === sy && (sz.w <= 0 || (it.refW === sz.w && it.refH === sz.h)))
                return it;
            changed = true;
            return Object.assign({}, it, {
                x: sx,
                y: sy,
                refW: sz.w > 0 ? sz.w : it.refW,
                refH: sz.h > 0 ? sz.h : it.refH
            });
        });
        if (changed) {
            instances = next;
            saveState();
        }
    }

    function resetDefaultLayout(screenName) {
        const target = screenName || ThemeState.effectivePrimary || (Quickshell.screens.length > 0 && Quickshell.screens[0] ? Quickshell.screens[0].name : "");
        const scr = ThemeState.screenByName(target) || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
        const sw = scr ? scr.width : 1920;
        const sh = scr ? scr.height : 1080;
        const m = safeMarginsFor(target);
        const s = globalScale;
        const gap = Math.round(cellGap * s);
        const col1W = Math.round(pixelWidth(2) * s);
        const col2W = Math.round(pixelWidth(2) * s);
        const row3W = Math.round(pixelWidth(3) * s);
        const blockW = Math.max(row3W, col1W + gap + col2W);
        const rightColX = Math.max(m.left, Math.round((sw - blockW - m.right - 24) / gridStep) * gridStep);
        const col2X = rightColX + col1W + gap;
        const row1H = Math.round(pixelHeight(2) * s);
        const row2H = Math.round(pixelHeight(1) * s);
        const y1 = Math.max(48, m.top + 16);
        const y2 = y1 + row1H + gap;
        const y3 = y2 + row2H + gap;
        const suffix = target ? ("-" + target) : "";
        const pri = ThemeState.effectivePrimary || target;

        // Keep widgets placed on other screens intact when resetting a specific screen
        const kept = screenName
            ? (instances || []).filter(it => it && (it.screenName || pri) !== target)
            : [];

        const defaults = [
            { instanceId: "def-clock" + suffix,   widgetId: "clock-flower",     screenName: target, x: rightColX, y: y1, refW: sw, refH: sh, cols: 2, rows: 2, scale: 1.0 },
            { instanceId: "def-weather" + suffix, widgetId: "weather-card",     screenName: target, x: col2X,     y: y1, refW: sw, refH: sh, cols: 2, rows: 3, scale: 1.0 },
            { instanceId: "def-battery" + suffix, widgetId: "battery-segments", screenName: target, x: rightColX, y: y2, refW: sw, refH: sh, cols: 2, rows: 1, scale: 1.0 },
            { instanceId: "def-media" + suffix,   widgetId: "media-wave",       screenName: target, x: rightColX, y: y3, refW: sw, refH: sh, cols: 3, rows: 1, scale: 1.0 }
        ].map(it => {
            const p = resolvePosition(it, sw, sh);
            return Object.assign({}, it, { x: p.x, y: p.y });
        });
        instances = kept.concat(defaults);
        saveState();
    }

    function applyBentoShowcaseLayout(screenName) {
        const target = screenName || ThemeState.effectivePrimary || (Quickshell.screens.length > 0 && Quickshell.screens[0] ? Quickshell.screens[0].name : "");
        const scr = ThemeState.screenByName(target) || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null);
        const sw = scr ? scr.width : 1920;
        const sh = scr ? scr.height : 1080;
        const m = safeMarginsFor(target);
        const s = globalScale;
        const gap = Math.round(14 * s);
        const w2 = Math.round(pixelWidth(2) * s);
        const w3 = Math.round(pixelWidth(3) * s);
        const h2 = Math.round(pixelHeight(2) * s);
        const boardW = w3 + gap + w2 + gap + w3;
        const startX = Math.max(m.left, Math.round(((sw - boardW - m.right - 16) / gridStep)) * gridStep);
        const startY = Math.max(48, m.top + 16);
        const suffix = target ? ("-" + target) : "";
        const pri = ThemeState.effectivePrimary || target;

        const kept = (instances || []).filter(it => it && (it.screenName || pri) !== target);
        const row1Y = startY;
        const row2Y = startY + h2 + gap;
        const row3Y = row2Y + h2 + gap;

        const bentoSet = [
            // Row 1: 3x2 Water + 2x2 Flip Calendar + 3x2 Budget Receipt
            { instanceId: "bento-water" + suffix,    widgetId: "bento-water",         screenName: target, x: startX,                   y: row1Y, refW: sw, refH: sh, cols: 3, rows: 2, scale: 1.0 },
            { instanceId: "bento-cal" + suffix,      widgetId: "bento-flip-calendar", screenName: target, x: startX + w3 + gap,        y: row1Y, refW: sw, refH: sh, cols: 2, rows: 2, scale: 1.0 },
            { instanceId: "bento-budget" + suffix,   widgetId: "bento-budget",        screenName: target, x: startX + w3 + w2 + gap*2, y: row1Y, refW: sw, refH: sh, cols: 3, rows: 2, scale: 1.0 },
            // Row 2: 2x2 Restock + 2x2 Sticky Note + 3x2 Habit Matrix
            { instanceId: "bento-restock" + suffix,  widgetId: "bento-restock",       screenName: target, x: startX,                   y: row2Y, refW: sw, refH: sh, cols: 2, rows: 2, scale: 1.0 },
            { instanceId: "bento-note" + suffix,     widgetId: "bento-sticky-note",   screenName: target, x: startX + w2 + gap,        y: row2Y, refW: sw, refH: sh, cols: 2, rows: 2, scale: 1.0 },
            { instanceId: "bento-habit" + suffix,    widgetId: "bento-habit-matrix",  screenName: target, x: startX + w2*2 + gap*2,    y: row2Y, refW: sw, refH: sh, cols: 3, rows: 2, scale: 1.0 },
            // Row 3: 2x2 Rain Forecast + 2x2 Wi-Fi QR + 3x2 Day Timeline
            { instanceId: "bento-rain" + suffix,     widgetId: "bento-rain",          screenName: target, x: startX,                   y: row3Y, refW: sw, refH: sh, cols: 2, rows: 2, scale: 1.0 },
            { instanceId: "bento-qr" + suffix,       widgetId: "bento-wifi-qr",       screenName: target, x: startX + w2 + gap,        y: row3Y, refW: sw, refH: sh, cols: 2, rows: 2, scale: 1.0 },
            { instanceId: "bento-timeline" + suffix, widgetId: "bento-timeline",      screenName: target, x: startX + w2*2 + gap*2,    y: row3Y, refW: sw, refH: sh, cols: 3, rows: 2, scale: 1.0 }
        ].map(it => {
            const p = resolvePosition(it, sw, sh);
            return Object.assign({}, it, { x: p.x, y: p.y });
        });
        instances = kept.concat(bentoSet);
        saveState();
    }

    Timer {
        id: saveTimer
        interval: 180
        repeat: false
        onTriggered: root._persistNow()
    }

    function saveState() {
        if (_suppressSave)
            return;
        saveTimer.restart();
    }

    function _persistNow() {
        if (_suppressSave)
            return;
        const payload = JSON.stringify({
            version: 1,
            globalScale: root.globalScale,
            instances: root.instances || [],
            waterMl: root.waterMl,
            waterGoalMl: root.waterGoalMl,
            waterDate: root.waterDate || root._todayStr(),
            bentoNoteText: root.bentoNoteText,
            bentoNoteAuthor: root.bentoNoteAuthor,
            bentoNoteTime: root.bentoNoteTime,
            bentoBudgetLimit: root.bentoBudgetLimit,
            bentoBudgetDate: root.bentoBudgetDate || root._todayStr(),
            bentoExpenses: root.bentoExpenses || [],
            bentoRestockItems: root.bentoRestockItems || [],
            bentoHabitWeek: root.bentoHabitWeek || root._isoWeekKey(),
            bentoHabitPreset: root.bentoHabitPreset,
            bentoHabitSlots: root.bentoHabitSlots || [],
            bentoEvents: root.bentoEvents || [],
            bentoWifiPass: root.bentoWifiPass,
            bentoQrMode: root.bentoQrMode
        }, null, 2);
        saveProc.environment = ({ FS_WIDGET_STATE: payload });
        saveProc.command = [
            "sh", "-c",
            'umask 077 && mkdir -p "$(dirname "$1")" && printf "%s" "$FS_WIDGET_STATE" > "$1.tmp" && chmod 600 "$1.tmp" && mv -f "$1.tmp" "$1"',
            "sh",
            root.statePath
        ];
        saveProc.running = false;
        saveProc.running = true;
    }

    function _loadFromText(raw) {
        if (!raw || !raw.trim()) {
            _suppressSave = false;
            ready = true;
            if ((instances || []).length === 0)
                resetDefaultLayout("");
            return;
        }
        try {
            const d = JSON.parse(raw);
            _suppressSave = true;
            if (typeof d.globalScale === "number" && isFinite(d.globalScale))
                globalScale = Math.round(Math.max(0.75, Math.min(1.60, d.globalScale)) * 20) / 20;
            if (Array.isArray(d.instances))
                instances = d.instances;
            if (typeof d.waterDate === "string" && d.waterDate === _todayStr()) {
                waterDate = d.waterDate;
                waterMl = Math.max(0, Number(d.waterMl) || 0);
            } else {
                waterDate = _todayStr();
                waterMl = 0;
            }
            if (typeof d.waterGoalMl === "number" && d.waterGoalMl >= 500)
                waterGoalMl = Math.round(d.waterGoalMl);
            if (typeof d.bentoNoteText === "string" && d.bentoNoteText.trim() !== "")
                bentoNoteText = d.bentoNoteText;
            if (typeof d.bentoNoteAuthor === "string" && d.bentoNoteAuthor.trim() !== "")
                bentoNoteAuthor = d.bentoNoteAuthor;
            if (typeof d.bentoNoteTime === "string" && d.bentoNoteTime.trim() !== "")
                bentoNoteTime = d.bentoNoteTime;
            if (typeof d.bentoBudgetLimit === "number" && d.bentoBudgetLimit >= 10)
                bentoBudgetLimit = Math.round(d.bentoBudgetLimit);
            if (typeof d.bentoBudgetDate === "string" && d.bentoBudgetDate === _todayStr()) {
                bentoBudgetDate = d.bentoBudgetDate;
                if (Array.isArray(d.bentoExpenses))
                    bentoExpenses = d.bentoExpenses;
            } else {
                bentoBudgetDate = _todayStr();
                bentoExpenses = [];
            }
            if (Array.isArray(d.bentoRestockItems) && d.bentoRestockItems.length === 4)
                bentoRestockItems = d.bentoRestockItems;
            if (typeof d.bentoHabitPreset === "number")
                bentoHabitPreset = Math.max(0, Math.min(2, Math.round(d.bentoHabitPreset)));
            if (typeof d.bentoHabitWeek === "string") {
                bentoHabitWeek = d.bentoHabitWeek;
                if (Array.isArray(d.bentoHabitSlots) && d.bentoHabitSlots.length === 14 && d.bentoHabitWeek === _isoWeekKey())
                    bentoHabitSlots = d.bentoHabitSlots;
            }
            if (Array.isArray(d.bentoEvents) && d.bentoEvents.length > 0)
                bentoEvents = d.bentoEvents;
            if (typeof d.bentoWifiPass === "string")
                bentoWifiPass = d.bentoWifiPass;
            if (d.bentoQrMode === "wifi" || d.bentoQrMode === "clipboard")
                bentoQrMode = d.bentoQrMode;
        } catch (e) {}
        _suppressSave = false;
        ready = true;
        reconcileTimer.restart();
    }

    Timer {
        id: reconcileTimer
        interval: 120
        repeat: false
        onTriggered: root.reconcileScreenPositions()
    }

    Connections {
        target: ThemeState
        function onGeometrySignatureChanged() { reconcileTimer.restart(); }
        function onUiScaleChanged() { reconcileTimer.restart(); }
        function onBarEdgeChanged() { reconcileTimer.restart(); }
        function onScreenEdgesChanged() { reconcileTimer.restart(); }
        function onBarHideModeChanged() { reconcileTimer.restart(); }
        function onDisplayProfilesChanged() { reconcileTimer.restart(); }
    }

    Connections {
        target: DockMod.Config
        function onPositionChanged() { reconcileTimer.restart(); }
        function onScreenPositionsChanged() { reconcileTimer.restart(); }
        function onHideModeChanged() { reconcileTimer.restart(); }
        function onScreenHideModesChanged() { reconcileTimer.restart(); }
        function onIconSizeChanged() { reconcileTimer.restart(); }
        function onScreenIconSizesChanged() { reconcileTimer.restart(); }
    }

    Process { id: saveProc }

    FileView {
        id: stateFile
        path: root.statePath
        watchChanges: false
        printErrors: false
        onLoaded: root._loadFromText(text())
    }

    Timer {
        id: initFallback
        interval: 350
        repeat: false
        onTriggered: {
            if (!root.ready) {
                root._suppressSave = false;
                root.ready = true;
                if ((root.instances || []).length === 0)
                    root.resetDefaultLayout("");
            }
        }
    }

    Component.onCompleted: {
        waterDate = _todayStr();
        initFallback.start();
    }
}
