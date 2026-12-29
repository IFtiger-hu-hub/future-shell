import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../theme"
import "../services"
import "../components"
import "../../shared"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: barWin
        required property var modelData
        screen: modelData

        readonly property string screenName: screen ? screen.name : "0"
        readonly property bool configSettled: ThemeState.configReady && ThemeState.displayProbeReady && SystemServices.tasksReady
        readonly property string edge: ThemeState.edgeFor(barWin.screenName)
        onEdgeChanged: {
            edgeAnchorTimer.restart();
            geometryResyncTimer.restart();
        }
        Timer {
            id: edgeAnchorTimer
            interval: 60
            repeat: false
            onTriggered: barWin.syncLivePopupAnchor()
        }
        readonly property bool isVertical: edge === "right" || edge === "left"
        readonly property bool isInverted: ThemeState.barShape === "inverted"
        readonly property int pad: ThemeState.sc(12)
        readonly property int revealedMargin: isInverted ? 0 : ThemeState.sc(autoHideMode ? 6 : 10)
        readonly property int barThickness: ThemeState.sc(52)
        // Keep cross-axis strip span constant across all uiScale values (0.75..1.35 -> max 141px)
        // so RenderControl PanelWindow never desyncs QQuickWindow.width from Wayland surface width.
        readonly property int barStripSpan: Math.max(144, barThickness + pad * 2 + 36)
        readonly property int peek: ThemeState.sc(6)
        readonly property string hideMode: ThemeState.barHideMode
        readonly property bool autoHideMode: hideMode !== "always"

        property bool settled: false
        property bool draggingPos: false
        property real dragOffset: 0.5
        property bool snappedCenter: false
        readonly property real activeOffset: draggingPos ? dragOffset : ThemeState.offsetFor(barWin.screenName)
        readonly property real edgeMarginAlong: Math.round(isInverted ? (plate.flare + ThemeState.sc(12)) : ThemeState.sc(22))
        readonly property real minAlong: edgeMarginAlong
        readonly property real maxAlong: Math.max(minAlong, (isVertical ? (barWin.height - plate.height) : (barWin.width - plate.width)) - edgeMarginAlong)
        readonly property bool barHovered: winHover.hovered || plateHover.hovered || dragHandleHover.hovered || draggingPos
        onBarHoveredChanged: ThemeState.setBarHovered(barWin.screenName, barHovered)
        Component.onDestruction: ThemeState.setBarHovered(barWin.screenName, false)
        property bool revealed: true

        // Single animation driver for tray collapse/expand (non-overshooting M3 standard curve)
        property real trayAnim: ThemeState.trayExpanded ? 1.0 : 0.0
        Behavior on trayAnim {
            NumberAnimation {
                duration: ThemeState.durStandard
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ThemeState.curveStandard
            }
        }

        readonly property real trayFullSpan: isVertical ? (iconsGrid.implicitHeight + ThemeState.sc(4)) : (iconsGrid.implicitWidth + ThemeState.sc(4))
        readonly property real hiddenTraySpan: Math.max(0, trayFullSpan * (1.0 - trayAnim))

        readonly property real plateW: isVertical ? barThickness : Math.min((screen ? screen.width : 1280) - ThemeState.sc(48), barLayout.implicitWidth + ThemeState.sc(16))
        readonly property real plateH: isVertical ? Math.min((screen ? screen.height : 800) - ThemeState.sc(48), barLayout.implicitHeight + ThemeState.sc(16)) : barThickness
        readonly property real plateRadius: isInverted
            ? Math.min(ThemeState.sc(20), Math.min(plateW, plateH) / 2)
            : (Math.min(plateW, plateH) / 2)
        readonly property real plateCrossSpan: isVertical ? plateW : plateH
        readonly property real edgeTarget: revealed ? (plateCrossSpan + revealedMargin) : peek

        property real slideOffset: edgeTarget
        Behavior on slideOffset {
            enabled: barWin.settled
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        readonly property var trayScreenRect: {
            const sx = screen ? screen.x : 0;
            const sy = screen ? screen.y : 0;
            const sw = screen ? screen.width : 1280;
            const sh = screen ? screen.height : 800;
            const span = barThickness + revealedMargin;
            const alongItem = isVertical ? plateH : plateW;
            const alongTotal = isVertical ? sh : sw;
            const lo = edgeMarginAlong;
            const hi = Math.max(lo, alongTotal - alongItem - edgeMarginAlong);
            const alongPos = Math.round(lo + (hi - lo) * activeOffset);
            if (edge === "top")
                return { x: sx + alongPos, y: sy, w: Math.round(plateW), h: span };
            if (edge === "left")
                return { x: sx, y: sy + alongPos, w: span, h: Math.round(plateH) };
            if (edge === "right")
                return { x: sx + sw - span, y: sy + alongPos, w: span, h: Math.round(plateH) };
            return { x: sx + alongPos, y: sy + sh - span, w: Math.round(plateW), h: span };
        }
        readonly property bool overlayAliveHere: !!(ThemeState._alivePopups && ThemeState._alivePopups["overlay:" + screenName])
        readonly property bool popupHold: (ThemeState.activePopup !== ""
                && (ThemeState.activeScreenName === "" || ThemeState.activeScreenName === screenName))
            || overlayAliveHere
            || popupSwitchHoldTimer.running
            || (ThemeState.trayLauncherHold
                && (ThemeState.trayLauncherScreen === "" || ThemeState.trayLauncherScreen === screenName))
        onPopupHoldChanged: {
            if (popupHold) {
                hideTimer.stop();
                showTimer.stop();
                revealed = true;
            } else if (!wantShow && autoHideMode) {
                if (ThemeState.barHideDelay <= 0)
                    revealed = false;
                else {
                    hideTimer.interval = ThemeState.barHideDelay;
                    hideTimer.restart();
                }
            }
        }
        Timer {
            id: popupSwitchHoldTimer
            interval: 380
            repeat: false
            onTriggered: {
                if (!barWin.wantShow && barWin.autoHideMode) {
                    if (ThemeState.barHideDelay <= 0)
                        barWin.revealed = false;
                    else {
                        hideTimer.interval = ThemeState.barHideDelay;
                        hideTimer.restart();
                    }
                }
            }
        }
        readonly property bool fullscreenBlocked: ThemeState.barFullscreenInhibit && !popupHold
            && SystemServices.hasFullscreenOn(screen)
            && !ThemeState.isWindowWhitelisted("fullscreen", SystemServices.fullscreenAppOn(screen))
        readonly property bool dodged: {
            SystemServices.tasksRevision;
            hideMode;
            return SystemServices.shouldDodge(screen, hideMode, trayScreenRect);
        }
        readonly property bool wantShow: !fullscreenBlocked && (!dodged || barHovered || popupHold || draggingPos)

        onAutoHideModeChanged: {
            if (!autoHideMode) {
                hideTimer.stop();
                showTimer.stop();
                revealed = true;
            } else if (!wantShow && !popupHold) {
                revealed = false;
            }
        }

        onWantShowChanged: {
            if (wantShow) {
                hideTimer.stop();
                if (!autoHideMode || ThemeState.barShowDelay <= 0 || revealed || popupHold) {
                    showTimer.stop();
                    revealed = true;
                } else {
                    showTimer.interval = ThemeState.barShowDelay;
                    showTimer.restart();
                }
            } else {
                showTimer.stop();
                if (popupHold)
                    return;
                if (ThemeState.barHideDelay <= 0) {
                    revealed = false;
                } else {
                    hideTimer.interval = ThemeState.barHideDelay;
                    hideTimer.restart();
                }
            }
        }

        Timer {
            id: showTimer
            interval: Math.max(1, ThemeState.barShowDelay)
            onTriggered: if (barWin.wantShow) barWin.revealed = true
        }
        Timer {
            id: hideTimer
            interval: Math.max(1, ThemeState.barHideDelay)
            onTriggered: if (!barWin.wantShow && !barWin.popupHold) barWin.revealed = false
        }

        onConfigSettledChanged: {
            if (configSettled) {
                hideTimer.stop();
                showTimer.stop();
                revealed = !autoHideMode || wantShow;
                Qt.callLater(() => { barWin.settled = true; });
            }
        }

        Component.onCompleted: {
            revealed = !autoHideMode || wantShow;
            if (configSettled)
                Qt.callLater(() => { barWin.settled = true; });
            else
                settledFallbackTimer.start();
        }

        Timer {
            id: settledFallbackTimer
            interval: 4000
            repeat: false
            onTriggered: {
                if (!barWin.settled) {
                    hideTimer.stop();
                    showTimer.stop();
                    barWin.revealed = !barWin.autoHideMode || barWin.wantShow;
                    barWin.settled = true;
                }
            }
        }

        property bool _startupMapReady: false
        property bool _remapping: false
        property string _lastResyncKey: ""

        Timer {
            id: startupMapFallbackTimer
            interval: 600
            running: !barWin._startupMapReady && !(ThemeState.configReady && ThemeState.displayProbeReady)
            repeat: false
            onTriggered: barWin._startupMapReady = true
        }

        Timer {
            id: geometryResyncTimer
            interval: 40
            repeat: false
            onTriggered: {
                if (!barWin.visible || barWin._remapping)
                    return;
                const iw = Math.round(barWin.implicitWidth);
                const ih = Math.round(barWin.implicitHeight);
                if (iw <= 0 || ih <= 0)
                    return;
                const mismatch = Math.abs(barWin.width - iw) > 1 || Math.abs(barWin.height - ih) > 1;
                if (!mismatch)
                    return;
                const key = iw + "x" + ih + "@" + barWin.edge;
                if (barWin._lastResyncKey === key)
                    return;
                barWin._lastResyncKey = key;
                barWin._remapping = true;
                Qt.callLater(() => { barWin._remapping = false; });
            }
        }

        onImplicitWidthChanged: geometryResyncTimer.restart()
        onImplicitHeightChanged: geometryResyncTimer.restart()

        // Delay initial Wayland map until tray.json & kscreen-doctor settle so the surface
        // maps once with exact edge & strip dimensions under RenderControl.
        visible: !_remapping && ((ThemeState.configReady && ThemeState.displayProbeReady) || _startupMapReady)

        // Span full cross-axis (identical to Dock.qml) with mask restricted strictly to tray pill / hotzone.
        anchors {
            right: edge === "right" || !isVertical
            left: edge === "left" || !isVertical
            top: edge === "top" || isVertical
            bottom: edge === "bottom" || isVertical
        }
        implicitWidth: isVertical ? barStripSpan : (screen ? screen.width : 1280)
        implicitHeight: isVertical ? (screen ? screen.height : 800) : barStripSpan

        WlrLayershell.namespace: "dock"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        // Interactive & edge-wake mask coordinates inside barWin (never shrinks below 14px on edge reveal!)
        readonly property int hotEdge: 14
        readonly property int alongMaskPad: Math.max(ThemeState.sc(28), isInverted ? Math.round(plate.flare + ThemeState.sc(12)) : ThemeState.sc(24))
        readonly property int maskX: {
            if (fullscreenBlocked)
                return 0;
            if (draggingPos)
                return 0;
            if (!revealed) {
                if (edge === "right")
                    return Math.max(0, Math.round(barWin.width - hotEdge));
                if (edge === "left")
                    return 0;
                return Math.max(0, Math.round(plate.x - 32));
            }
            if (edge === "left")
                return 0;
            if (edge === "right")
                return Math.max(0, Math.min(Math.round(barWin.width - hotEdge), Math.round(plate.x - 8)));
            return Math.max(0, Math.round(plate.x - alongMaskPad));
        }
        readonly property int maskY: {
            if (fullscreenBlocked)
                return 0;
            if (draggingPos)
                return 0;
            if (!revealed) {
                if (edge === "bottom")
                    return Math.max(0, Math.round(barWin.height - hotEdge));
                if (edge === "top")
                    return 0;
                return Math.max(0, Math.round(plate.y - 32));
            }
            if (edge === "top")
                return 0;
            if (edge === "bottom")
                return Math.max(0, Math.min(Math.round(barWin.height - hotEdge), Math.round(plate.y - 8)));
            return Math.max(0, Math.round(plate.y - alongMaskPad));
        }
        readonly property int maskW: {
            if (fullscreenBlocked)
                return 0;
            if (draggingPos)
                return Math.round(barWin.width);
            if (!revealed) {
                if (isVertical)
                    return hotEdge;
                return Math.min(Math.round(barWin.width) - maskX, Math.round(plate.width + 64));
            }
            if (edge === "left")
                return Math.min(Math.round(barWin.width), Math.max(hotEdge, Math.round(plate.x + plate.width + 8)));
            if (edge === "right")
                return Math.max(hotEdge, Math.round(barWin.width - maskX));
            return Math.min(Math.round(barWin.width) - maskX, Math.round(plate.width + alongMaskPad * 2));
        }
        readonly property int maskH: {
            if (fullscreenBlocked)
                return 0;
            if (draggingPos)
                return Math.round(barWin.height);
            if (!revealed) {
                if (!isVertical)
                    return hotEdge;
                return Math.min(Math.round(barWin.height) - maskY, Math.round(plate.height + 64));
            }
            if (edge === "top")
                return Math.min(Math.round(barWin.height), Math.max(hotEdge, Math.round(plate.y + plate.height + 8)));
            if (edge === "bottom")
                return Math.max(hotEdge, Math.round(barWin.height - maskY));
            return Math.min(Math.round(barWin.height) - maskY, Math.round(plate.height + alongMaskPad * 2));
        }

        mask: Region {
            x: barWin.maskX
            y: barWin.maskY
            width: Math.max(1, barWin.maskW)
            height: Math.max(1, barWin.maskH)
        }

        readonly property int blurX: Math.max(0, Math.round(plate.x))
        readonly property int blurY: Math.max(0, Math.round(plate.y))
        readonly property int blurR: Math.min(Math.round(barWin.width), Math.round(plate.x + plate.width))
        readonly property int blurB: Math.min(Math.round(barWin.height), Math.round(plate.y + plate.height))
        readonly property int blurW: Math.max(0, blurR - blurX)
        readonly property int blurH: Math.max(0, blurB - blurY)

        BackgroundEffect.blurRegion: Region {
            x: (ThemeState.useBlur && !barWin.fullscreenBlocked && barWin.blurW > 4 && barWin.blurH > 4) ? barWin.blurX : 0
            y: (ThemeState.useBlur && !barWin.fullscreenBlocked && barWin.blurW > 4 && barWin.blurH > 4) ? barWin.blurY : 0
            width: (ThemeState.useBlur && !barWin.fullscreenBlocked && barWin.blurW > 4 && barWin.blurH > 4) ? barWin.blurW : 0
            height: (ThemeState.useBlur && !barWin.fullscreenBlocked && barWin.blurW > 4 && barWin.blurH > 4) ? barWin.blurH : 0
            radius: ThemeState.useBlur ? Math.round(plate.radius) : 0
        }

        // Exact screen-space anchor computation for cell-split popups & tray context menus.
        function anchorAtPoint(item, localX, localY) {
            const scrW = barWin.screen ? barWin.screen.width : 1280;
            const scrH = barWin.screen ? barWin.screen.height : 800;
            const winX = (barWin.edge === "right") ? (scrW - barWin.width) : 0;
            const winY = (barWin.edge === "bottom") ? (scrH - barWin.height) : 0;
            const pt = item.mapToItem(null, localX, localY);
            const rim = (barWin.edge === "left")
                ? (winX + plate.x + plate.width)
                : (barWin.edge === "right"
                    ? (winX + plate.x)
                    : (barWin.edge === "top" ? (winY + plate.y + plate.height) : (winY + plate.y)));
            const ax = winX + pt.x;
            const ay = winY + pt.y;
            const rawSpan = item ? (barWin.isVertical ? item.height : item.width) : ThemeState.sc(38);
            const iconSpan = (item === plate)
                ? ThemeState.sc(30)
                : Math.max(ThemeState.sc(24), Math.min(ThemeState.sc(56), rawSpan));
            return {
                edge: barWin.edge,
                x: ax,
                y: ay,
                rim: rim,
                along: barWin.isVertical ? ay : ax,
                iconSpan: iconSpan,
                barStart: barWin.isVertical ? (winY + plate.y) : (winX + plate.x),
                barSpan: barWin.isVertical ? plate.height : plate.width,
                barRadius: plate.radius
            };
        }

        function anchorFor(item) {
            return anchorAtPoint(item, item.width * 0.5, item.height * 0.5);
        }

        Connections {
            target: ThemeState
            function onRequestBarPopup(name, screenName) {
                if (screenName !== "" && screenName !== barWin.screenName)
                    return;
                if (screenName === "" && barWin.screenName !== ThemeState.effectivePrimary)
                    return;
                let targetItem = plate;
                if (name === "desktops") targetItem = desktopsBtn;
                else if (name === "notifications") targetItem = notifBtn;
                else if (name === "clipboard") targetItem = clipBtn;
                else if (name === "quicksettings") targetItem = statusPill;
                else if (name === "battery") targetItem = batIconBtn;
                else if (name === "bluetooth") targetItem = btIconBtn;
                else if (name === "brightness" || name === "brightness-osd") targetItem = brightIconBtn;
                else if (name === "wifi") targetItem = wifiIconBtn;
                else if (name === "sound" || name === "sound-osd") targetItem = volIconBtn;
                else if (name === "settings") targetItem = settingsBtn;
                else if (name === "widgetstore") targetItem = widgetStoreBtn;
                else if (name === "launcher") targetItem = appsBtn;
                ThemeState.togglePopup(name, barWin.screenName, barWin.anchorFor(targetItem));
            }
            function onActivePopupChanged() {
                if (ThemeState.activeScreenName === "" || ThemeState.activeScreenName === barWin.screenName)
                    popupSwitchHoldTimer.restart();
                if (ThemeState.activePopup === "" || ThemeState.popupAnchorRim >= 0)
                    return;
                if (ThemeState.activeScreenName !== "" && ThemeState.activeScreenName !== barWin.screenName)
                    return;
                if (ThemeState.activeScreenName === "")
                    ThemeState.activeScreenName = barWin.screenName;
                if (ThemeState.activePopup === "desktops")
                    ThemeState.applyAnchor(barWin.anchorFor(desktopsBtn));
                else if (ThemeState.activePopup === "notifications")
                    ThemeState.applyAnchor(barWin.anchorFor(notifBtn));
                else if (ThemeState.activePopup === "clipboard")
                    ThemeState.applyAnchor(barWin.anchorFor(clipBtn));
                else if (ThemeState.activePopup === "quicksettings")
                    ThemeState.applyAnchor(barWin.anchorFor(statusPill));
                else if (ThemeState.activePopup === "battery")
                    ThemeState.applyAnchor(barWin.anchorFor(batIconBtn));
                else if (ThemeState.activePopup === "bluetooth")
                    ThemeState.applyAnchor(barWin.anchorFor(btIconBtn));
                else if (ThemeState.activePopup === "brightness" || ThemeState.activePopup === "brightness-osd")
                    ThemeState.applyAnchor(barWin.anchorFor(brightIconBtn));
                else if (ThemeState.activePopup === "wifi")
                    ThemeState.applyAnchor(barWin.anchorFor(wifiIconBtn));
                else if (ThemeState.activePopup === "sound" || ThemeState.activePopup === "sound-osd")
                    ThemeState.applyAnchor(barWin.anchorFor(volIconBtn));
                else if (ThemeState.activePopup === "settings")
                    ThemeState.applyAnchor(barWin.anchorFor(settingsBtn));
                else if (ThemeState.activePopup === "widgetstore")
                    ThemeState.applyAnchor(barWin.anchorFor(widgetStoreBtn));
                else if (ThemeState.activePopup === "launcher")
                    ThemeState.applyAnchor(barWin.anchorFor(appsBtn));
            }
        }

        property bool _anchorSyncQueued: false

        function queueSyncLivePopupAnchor() {
            if (ThemeState.activePopup === "" || _anchorSyncQueued)
                return;
            if (ThemeState.activeScreenName !== "" && ThemeState.activeScreenName !== barWin.screenName)
                return;
            _anchorSyncQueued = true;
            Qt.callLater(() => {
                barWin._anchorSyncQueued = false;
                barWin.syncLivePopupAnchor();
            });
        }

        function syncLivePopupAnchor() {
            if (ThemeState.activePopup === "" || (ThemeState.activeScreenName !== "" && ThemeState.activeScreenName !== barWin.screenName))
                return;
            if (ThemeState.activePopup === "desktops")
                ThemeState.applyAnchor(barWin.anchorFor(desktopsBtn));
            else if (ThemeState.activePopup === "notifications")
                ThemeState.applyAnchor(barWin.anchorFor(notifBtn));
            else if (ThemeState.activePopup === "clipboard")
                ThemeState.applyAnchor(barWin.anchorFor(clipBtn));
            else if (ThemeState.activePopup === "quicksettings")
                ThemeState.applyAnchor(barWin.anchorFor(statusPill));
            else if (ThemeState.activePopup === "battery")
                ThemeState.applyAnchor(barWin.anchorFor(batIconBtn));
            else if (ThemeState.activePopup === "bluetooth")
                ThemeState.applyAnchor(barWin.anchorFor(btIconBtn));
            else if (ThemeState.activePopup === "brightness" || ThemeState.activePopup === "brightness-osd")
                ThemeState.applyAnchor(barWin.anchorFor(brightIconBtn));
            else if (ThemeState.activePopup === "wifi")
                ThemeState.applyAnchor(barWin.anchorFor(wifiIconBtn));
            else if (ThemeState.activePopup === "sound" || ThemeState.activePopup === "sound-osd")
                ThemeState.applyAnchor(barWin.anchorFor(volIconBtn));
            else if (ThemeState.activePopup === "settings")
                ThemeState.applyAnchor(barWin.anchorFor(settingsBtn));
            else if (ThemeState.activePopup === "widgetstore")
                ThemeState.applyAnchor(barWin.anchorFor(widgetStoreBtn));
            else if (ThemeState.activePopup === "launcher")
                ThemeState.applyAnchor(barWin.anchorFor(appsBtn));
        }

        function openPlateMenu(localX, localY) {
            const span = barWin.isVertical ? plate.height : plate.width;
            const pad = Math.min(span * 0.4, plate.radius + ThemeState.sc(10));
            const cx = barWin.isVertical ? localX : Math.max(pad, Math.min(span - pad, localX));
            const cy = barWin.isVertical ? Math.max(pad, Math.min(span - pad, localY)) : localY;
            const a = anchorAtPoint(plate, cx, cy);
            const edges = [
                { key: "left", label: barWin.screenName + " · 左侧", icon: "dock_to_left" },
                { key: "right", label: barWin.screenName + " · 右侧", icon: "dock_to_right" },
                { key: "top", label: barWin.screenName + " · 顶部", icon: "align_vertical_top" },
                { key: "bottom", label: barWin.screenName + " · 底部", icon: "dock_to_bottom" }
            ];
            const shapes = [
                { key: "capsule", label: "造型 · 胶囊悬浮", icon: "hdr_strong" },
                { key: "inverted", label: "造型 · 反向圆角", icon: "rounded_corner" }
            ];
            const modes = [
                { key: "always", label: "始终显示", icon: "visibility" },
                { key: "auto", label: "自动隐藏", icon: "visibility_off" },
                { key: "dodge-active", label: "避让活动窗口", icon: "filter_none" },
                { key: "dodge-maximized", label: "避让最大化窗口", icon: "fullscreen" },
                { key: "dodge-windows", label: "避让所有窗口", icon: "layers" }
            ];
            const list = [
                { id: "open-settings", label: "托盘设置...", icon: "settings" },
                { id: "reset-offset", screenName: barWin.screenName, label: "重置托盘居中", icon: "center_focus_strong" },
                { divider: true }
            ];
            for (let i = 0; i < edges.length; i++) {
                const e = edges[i];
                list.push({
                    id: "edge:" + barWin.screenName + ":" + e.key,
                    screenName: barWin.screenName,
                    edgeKey: e.key,
                    label: e.label,
                    icon: e.icon,
                    checked: barWin.edge === e.key
                });
            }
            list.push({ divider: true });
            for (let i = 0; i < shapes.length; i++) {
                const s = shapes[i];
                list.push({
                    id: "shape:" + s.key,
                    shapeKey: s.key,
                    label: s.label,
                    icon: s.icon,
                    checked: ThemeState.barShape === s.key
                });
            }
            list.push({ divider: true });
            for (let i = 0; i < modes.length; i++) {
                const m = modes[i];
                list.push({
                    id: "hide:" + m.key,
                    modeKey: m.key,
                    label: m.label,
                    icon: m.icon,
                    checked: ThemeState.barHideMode === m.key
                });
            }
            list.push({ divider: true });
            list.push({
                id: "fullscreen-inhibit",
                label: "全屏时隐藏托盘",
                icon: "block",
                checked: ThemeState.barFullscreenInhibit
            });
            ThemeState.openTrayActionMenu("托盘显示策略", list, a.x, a.y, barWin.screenName, a);
        }

        // Ancestor hover wrapper encloses both Wayland edge corridor and Md3Plate so child buttons never drop barHovered
        Item {
            id: hoverContainer
            anchors.fill: parent

            HoverHandler {
                id: winHover
            }

            Md3Plate {
                id: plate
                HoverHandler {
                    id: plateHover
                }
            x: {
                if (barWin.edge === "left")
                    return Math.round(barWin.slideOffset - width);
                if (barWin.edge === "right")
                    return Math.round(barWin.width - barWin.slideOffset);
                return Math.round(barWin.minAlong + (barWin.maxAlong - barWin.minAlong) * barWin.activeOffset);
            }
            y: {
                if (barWin.edge === "top")
                    return Math.round(barWin.slideOffset - height);
                if (barWin.edge === "bottom")
                    return Math.round(barWin.height - barWin.slideOffset);
                return Math.round(barWin.minAlong + (barWin.maxAlong - barWin.minAlong) * barWin.activeOffset);
            }
            width: barWin.plateW
            height: barWin.plateH
            radius: barWin.plateRadius
            shape: ThemeState.barShape
            edge: barWin.edge
            fillet: ThemeState.sc(20)
            onXChanged: barWin.queueSyncLivePopupAnchor()
            onYChanged: barWin.queueSyncLivePopupAnchor()
            onWidthChanged: barWin.queueSyncLivePopupAnchor()
            onHeightChanged: barWin.queueSyncLivePopupAnchor()
            onRadiusChanged: barWin.queueSyncLivePopupAnchor()

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: mouse => barWin.openPlateMenu(mouse.x, mouse.y)
            }

            GridLayout {
                id: barLayout
                anchors.centerIn: parent
                columns: barWin.isVertical ? 1 : 99
                rows: barWin.isVertical ? 99 : 1
                rowSpacing: ThemeState.sc(6)
                columnSpacing: ThemeState.sc(6)

                // 1. M3 Expressive Scalloped App Launcher Button
                Item {
                    id: appsBtn
                    Layout.alignment: Qt.AlignCenter
                    implicitWidth: ThemeState.sc(38)
                    implicitHeight: ThemeState.sc(38)
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()

                    readonly property bool isOpen: ThemeState.activePopup === "launcher"

                    M3ExpressiveShape {
                        anchors.fill: parent
                        shapeKind: "scallop8"
                        lobeDepth: 0.08
                        fillColor: appsBtn.isOpen ? ThemeState.m3primary : ThemeState.m3primaryContainer
                    }

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "apps"
                        size: ThemeState.sc(19)
                        fill: 1.0
                        color: appsBtn.isOpen ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                    }

                    Md3StateLayer {
                        radius: width / 2
                        stateColor: appsBtn.isOpen ? ThemeState.m3onPrimary : ThemeState.m3onPrimaryContainer
                        onClicked: ThemeState.togglePopup("launcher", barWin.screenName, barWin.anchorFor(appsBtn))
                    }
                }

                // 1b. M3 Expressive Widget Store Button
                BarCircleButton {
                    id: widgetStoreBtn
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()
                    iconName: "widgets"
                    iconFill: ThemeState.activePopup === "widgetstore" ? 1.0 : 0.0
                    tonal: true
                    active: ThemeState.activePopup === "widgetstore"
                    onClicked: ThemeState.togglePopup("widgetstore", barWin.screenName, barWin.anchorFor(widgetStoreBtn))
                }

                // 2. Virtual Desktop Switcher & Overview Button (Left: MD3 Cell-Split Switcher, Wheel: Cycle Desktop, Right/Middle: KWin Overview)
                Item {
                    id: desktopsBtn
                    Layout.alignment: Qt.AlignCenter
                    implicitWidth: ThemeState.sc(38)
                    implicitHeight: ThemeState.sc(38)
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()

                    readonly property bool isDesktopsOpen: ThemeState.activePopup === "desktops"
                        && (ThemeState.activeScreenName === "" || ThemeState.activeScreenName === barWin.screenName)
                    property double _lastWheelMs: 0

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: desktopsBtn.isDesktopsOpen
                            ? ThemeState.m3primaryContainer
                            : "transparent"
                        Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }
                    }

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "space_dashboard"
                        size: ThemeState.sc(19)
                        fill: desktopsBtn.isDesktopsOpen ? 1.0 : 0.0
                        color: desktopsBtn.isDesktopsOpen
                            ? ThemeState.m3onPrimaryContainer
                            : ThemeState.m3onSurface
                    }

                    Md3StateLayer {
                        radius: width / 2
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        stateColor: desktopsBtn.isDesktopsOpen
                            ? ThemeState.m3onPrimaryContainer
                            : ThemeState.m3onSurface
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                                ThemeState.closePopups();
                                SystemServices.openKWinOverview();
                            } else {
                                ThemeState.togglePopup("desktops", barWin.screenName, barWin.anchorFor(desktopsBtn));
                            }
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const now = Date.now();
                            if (now - desktopsBtn._lastWheelMs < 95) {
                                event.accepted = true;
                                return;
                            }
                            const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            if (delta !== 0) {
                                desktopsBtn._lastWheelMs = now;
                                SystemServices.cycleVirtualDesktop(delta < 0 ? 1 : -1);
                            }
                            event.accepted = true;
                        }
                    }

                    Rectangle {
                        width: Math.max(ThemeState.sc(15), vdNumTxt.implicitWidth + ThemeState.sc(5))
                        height: ThemeState.sc(15)
                        radius: height / 2
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.bottomMargin: ThemeState.sc(1)
                        anchors.rightMargin: ThemeState.sc(1)
                        color: desktopsBtn.isDesktopsOpen
                            ? ThemeState.m3primary
                            : ThemeState.m3secondaryContainer
                        border.width: 1.5
                        border.color: ThemeState.m3surface

                        Text {
                            id: vdNumTxt
                            anchors.centerIn: parent
                            text: String(SystemServices.currentDesktopNumber)
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(8.5)
                            font.weight: Font.Bold
                            color: desktopsBtn.isDesktopsOpen
                                ? ThemeState.m3onPrimary
                                : ThemeState.m3onSecondaryContainer
                        }
                    }
                }

                // 2. Notification Bell + Unread Pill Badge
                Item {
                    id: notifBtn
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()
                    Layout.alignment: Qt.AlignCenter
                    implicitWidth: ThemeState.sc(38)
                    implicitHeight: ThemeState.sc(38)

                    BarCircleButton {
                        anchors.fill: parent
                        iconName: ThemeState.dnd ? "notifications_off" : "notifications"
                        iconFill: (ThemeState.activePopup === "notifications" || SystemServices.unreadCount > 0) ? 1.0 : 0.0
                        active: ThemeState.activePopup === "notifications"
                        onClicked: {
                            SystemServices.markNotificationsRead();
                            ThemeState.togglePopup("notifications", barWin.screenName, barWin.anchorFor(notifBtn));
                        }
                    }

                    Rectangle {
                        visible: SystemServices.unreadCount > 0 || SystemServices.notificationsCount > 0
                        width: SystemServices.unreadCount > 0 ? Math.max(ThemeState.sc(16), badgeTxt.implicitWidth + ThemeState.sc(6)) : ThemeState.sc(8)
                        height: SystemServices.unreadCount > 0 ? ThemeState.sc(16) : ThemeState.sc(8)
                        radius: height / 2
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: ThemeState.sc(2)
                        anchors.rightMargin: ThemeState.sc(2)
                        color: SystemServices.unreadCount > 0 ? ThemeState.m3primary : ThemeState.m3outline
                        border.width: 1.5
                        border.color: ThemeState.m3surface

                        Text {
                            id: badgeTxt
                            visible: SystemServices.unreadCount > 0
                            anchors.centerIn: parent
                            text: SystemServices.unreadCount > 9 ? "9+" : String(SystemServices.unreadCount)
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(9)
                            font.weight: Font.Bold
                            color: ThemeState.m3onPrimary
                        }
                    }
                }

                // 3. SystemTray SNI Well + Smooth Curtain Expand/Collapse
                Rectangle {
                    id: trayWell
                    visible: SystemTray.items.values.length > 0
                    Layout.alignment: Qt.AlignCenter
                    implicitWidth: barWin.isVertical ? ThemeState.sc(38) : (iconsClip.implicitWidth + chevronBtn.width + ThemeState.sc(6))
                    implicitHeight: barWin.isVertical ? (iconsClip.implicitHeight + chevronBtn.height + ThemeState.sc(6)) : ThemeState.sc(38)
                    radius: Math.min(width, height) / 2
                    color: ThemeState.wellBg
                    border.width: ThemeState.useBlur ? 1 : 0
                    border.color: ThemeState.m3outlineVariant
                    clip: true

                    // Clipped container for SNI icons so Repeater stays alive and animates smoothly
                    Item {
                        id: iconsClip
                        clip: true
                        opacity: barWin.trayAnim
                        visible: barWin.trayAnim > 0.01

                        x: barWin.isVertical ? (parent.width - width) / 2 : ThemeState.sc(3)
                        y: barWin.isVertical ? ThemeState.sc(3) : (parent.height - height) / 2
                        implicitWidth: barWin.isVertical ? ThemeState.sc(36) : ((iconsGrid.implicitWidth + ThemeState.sc(4)) * barWin.trayAnim)
                        implicitHeight: barWin.isVertical ? ((iconsGrid.implicitHeight + ThemeState.sc(4)) * barWin.trayAnim) : ThemeState.sc(36)
                        width: implicitWidth
                        height: implicitHeight

                        GridLayout {
                            id: iconsGrid
                            anchors.top: barWin.isVertical ? parent.top : undefined
                            anchors.horizontalCenter: barWin.isVertical ? parent.horizontalCenter : undefined
                            anchors.left: barWin.isVertical ? undefined : parent.left
                            anchors.verticalCenter: barWin.isVertical ? undefined : parent.verticalCenter
                            columns: barWin.isVertical ? 1 : 99
                            rows: barWin.isVertical ? 99 : 1
                            rowSpacing: ThemeState.sc(4)
                            columnSpacing: ThemeState.sc(4)

                            Repeater {
                                model: SystemTray.items

                                delegate: Item {
                                    id: trayDelegate
                                    required property SystemTrayItem modelData

                                    Layout.alignment: Qt.AlignCenter
                                    implicitWidth: ThemeState.sc(32)
                                    implicitHeight: ThemeState.sc(32)

                                    scale: trayArea.containsMouse ? 1.08 : 1.0
                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: ThemeState.durFastSpatial
                                            easing.type: Easing.BezierSpline
                                            easing.bezierCurve: ThemeState.curveFastSpatial
                                        }
                                    }

                                    Image {
                                        anchors.centerIn: parent
                                        width: ThemeState.sc(20)
                                        height: ThemeState.sc(20)
                                        source: trayDelegate.modelData.icon
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        sourceSize: Qt.size(48, 48)
                                        smooth: true
                                    }

                                    Md3StateLayer {
                                        id: trayArea
                                        radius: width / 2
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                                        stateColor: ThemeState.m3onSurface

                                        function openMenuPopup() {
                                            if (!trayDelegate.modelData.hasMenu)
                                                return;
                                            const a = barWin.anchorFor(trayDelegate);
                                            ThemeState.openTrayMenu(
                                                trayDelegate.modelData.menu,
                                                trayDelegate.modelData.title || trayDelegate.modelData.id,
                                                a.x,
                                                a.y,
                                                barWin.screenName,
                                                a
                                            );
                                        }

                                        onClicked: mouse => {
                                            if (mouse.button === Qt.RightButton) {
                                                openMenuPopup();
                                            } else if (mouse.button === Qt.MiddleButton) {
                                                trayDelegate.modelData.secondaryActivate();
                                            } else {
                                                if (trayDelegate.modelData.onlyMenu && trayDelegate.modelData.hasMenu) {
                                                    openMenuPopup();
                                                } else {
                                                    const sniId = String(trayDelegate.modelData.id || "");
                                                    const sniTitle = String(trayDelegate.modelData.title || "");
                                                    trayDelegate.modelData.activate();
                                                    // Fallback raise via KWin taskmanager so Wayland focus-stealing prevention
                                                    // doesn't leave an already-open window (e.g. WeChat) unfocused in the background.
                                                    Qt.callLater(() => ShellBridge.requestRaiseApp(sniId, sniTitle));
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Fixed bottom/right chevron toggle pill inside trayWell
                    Item {
                        id: chevronBtn
                        implicitWidth: barWin.isVertical ? ThemeState.sc(32) : ThemeState.sc(26 + 6 * (1 - barWin.trayAnim))
                        implicitHeight: barWin.isVertical ? ThemeState.sc(26 + 6 * (1 - barWin.trayAnim)) : ThemeState.sc(32)
                        width: implicitWidth
                        height: implicitHeight

                        x: barWin.isVertical ? (parent.width - width) / 2 : (parent.width - width - ThemeState.sc(3))
                        y: barWin.isVertical ? (parent.height - height - ThemeState.sc(3)) : (parent.height - height) / 2

                        Md3Icon {
                            anchors.centerIn: parent
                            name: barWin.isVertical ? "keyboard_arrow_up" : "keyboard_arrow_left"
                            size: ThemeState.sc(18)
                            color: ThemeState.m3onSurfaceVariant
                            rotation: ThemeState.trayExpanded ? 0 : 180

                            Behavior on rotation {
                                NumberAnimation {
                                    duration: ThemeState.durStandard
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: ThemeState.curveStandard
                                }
                            }
                        }

                        Md3StateLayer {
                            radius: Math.min(width, height) / 2
                            stateColor: ThemeState.m3onSurface
                            onClicked: ThemeState.setSetting("trayExpanded", !ThemeState.trayExpanded)
                        }
                    }
                }

                // 4. Clipboard Pill
                BarCircleButton {
                    id: clipBtn
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()
                    iconName: "content_paste"
                    iconFill: ThemeState.activePopup === "clipboard" ? 1.0 : 0.0
                    active: ThemeState.activePopup === "clipboard"
                    onClicked: ThemeState.togglePopup("clipboard", barWin.screenName, barWin.anchorFor(clipBtn))
                }

                // 5. Pixel Unified Status Pill -> Quick Settings (Wheel over brightness/volume icons adjusts directly)
                Rectangle {
                    id: statusPill
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()
                    Layout.alignment: Qt.AlignCenter
                    implicitWidth: barWin.isVertical ? ThemeState.sc(38) : (statusLayout.implicitWidth + ThemeState.sc(18))
                    implicitHeight: barWin.isVertical ? (statusLayout.implicitHeight + ThemeState.sc(18)) : ThemeState.sc(38)
                    radius: Math.min(width, height) / 2
                    color: ThemeState.activePopup === "quicksettings"
                        ? ThemeState.m3primaryContainer
                        : ThemeState.wellBg
                    border.width: ThemeState.useBlur ? 1 : 0
                    border.color: ThemeState.activePopup === "quicksettings" ? ThemeState.m3primary : ThemeState.m3outlineVariant

                    property string wheelOsdKind: ""
                    property int wheelOsdPct: 0
                    property real _wheelAcc: 0
                    property double _wheelAccTs: 0
                    property string _wheelAccKind: ""

                    Timer {
                        id: wheelOsdTimer
                        interval: 1100
                        repeat: false
                        onTriggered: statusPill.wheelOsdKind = ""
                    }

                    Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                    // Pill background click -> full Quick Settings (individual icons below open their own micro-panels)
                    Md3StateLayer {
                        radius: Math.min(width, height) / 2
                        stateColor: ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                        onEntered: SystemServices.ensureFreshBrightness()
                        onClicked: ThemeState.togglePopup("quicksettings", barWin.screenName, barWin.anchorFor(statusPill))
                    }

                    GridLayout {
                        id: statusLayout
                        anchors.centerIn: parent
                        columns: barWin.isVertical ? 1 : 99
                        rows: barWin.isVertical ? 99 : 1
                        rowSpacing: ThemeState.sc(3)
                        columnSpacing: ThemeState.sc(4)

                        readonly property color fg: ThemeState.activePopup === "quicksettings"
                            ? ThemeState.m3onPrimaryContainer
                            : ThemeState.m3onSurface

                        Rectangle {
                            id: batIconBtn
                            visible: SystemServices.hasBattery
                            Layout.alignment: Qt.AlignCenter
                            implicitWidth: ThemeState.sc(24)
                            implicitHeight: ThemeState.sc(24)
                            radius: ThemeState.sc(12)
                            color: ThemeState.activePopup === "battery" ? ThemeState.m3primaryContainer : "transparent"
                            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                            Md3Icon {
                                anchors.centerIn: parent
                                name: SystemServices.batteryIcon
                                size: ThemeState.sc(17)
                                fill: (SystemServices.batteryCharging || ThemeState.activePopup === "battery") ? 1.0 : 0.0
                                color: ThemeState.activePopup === "battery"
                                    ? ThemeState.m3onPrimaryContainer
                                    : ((!SystemServices.batteryCharging && SystemServices.batteryPercent <= 20)
                                        ? ThemeState.m3error
                                        : statusLayout.fg)
                            }
                            Md3StateLayer {
                                radius: ThemeState.sc(12)
                                stateColor: ThemeState.activePopup === "battery" ? ThemeState.m3onPrimaryContainer : statusLayout.fg
                                onClicked: ThemeState.togglePopup("battery", barWin.screenName, barWin.anchorFor(batIconBtn))
                            }
                        }

                        Rectangle {
                            id: btIconBtn
                            Layout.alignment: Qt.AlignCenter
                            implicitWidth: ThemeState.sc(24)
                            implicitHeight: ThemeState.sc(24)
                            radius: ThemeState.sc(12)
                            color: ThemeState.activePopup === "bluetooth" ? ThemeState.m3primaryContainer : "transparent"
                            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                            Md3Icon {
                                anchors.centerIn: parent
                                name: SystemServices.btIcon
                                size: ThemeState.sc(17)
                                fill: (SystemServices.btConnectedDevice || ThemeState.activePopup === "bluetooth") ? 1.0 : 0.0
                                color: ThemeState.activePopup === "bluetooth"
                                    ? ThemeState.m3onPrimaryContainer
                                    : (SystemServices.btEnabled
                                        ? (SystemServices.btConnectedDevice ? ThemeState.m3primary : statusLayout.fg)
                                        : ThemeState.m3onSurfaceVariant)
                            }
                            Md3StateLayer {
                                radius: ThemeState.sc(12)
                                stateColor: ThemeState.activePopup === "bluetooth" ? ThemeState.m3onPrimaryContainer : statusLayout.fg
                                onClicked: ThemeState.togglePopup("bluetooth", barWin.screenName, barWin.anchorFor(btIconBtn))
                            }
                        }

                        Rectangle {
                            id: brightIconBtn
                            Layout.alignment: Qt.AlignCenter
                            implicitWidth: ThemeState.sc(24)
                            implicitHeight: ThemeState.sc(24)
                            radius: ThemeState.sc(12)
                            color: ThemeState.activePopup === "brightness" ? ThemeState.m3primaryContainer : "transparent"
                            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                            Md3Icon {
                                id: brightIcon
                                anchors.centerIn: parent
                                name: ThemeState.nightLight ? "bedtime" : "light_mode"
                                size: ThemeState.sc(17)
                                fill: (ThemeState.nightLight || statusPill.wheelOsdKind === "brightness" || ThemeState.activePopup === "brightness") ? 1.0 : 0.0
                                color: ThemeState.activePopup === "brightness"
                                    ? ThemeState.m3onPrimaryContainer
                                    : (statusPill.wheelOsdKind === "brightness"
                                        ? (ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary)
                                        : (ThemeState.nightLight ? ThemeState.m3primary : statusLayout.fg))
                                scale: statusPill.wheelOsdKind === "brightness" ? 1.18 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            }
                            Md3StateLayer {
                                radius: ThemeState.sc(12)
                                stateColor: ThemeState.activePopup === "brightness" ? ThemeState.m3onPrimaryContainer : statusLayout.fg
                                onEntered: SystemServices.ensureFreshBrightness()
                                onClicked: ThemeState.togglePopup("brightness", barWin.screenName, barWin.anchorFor(brightIconBtn))
                            }
                        }

                        Rectangle {
                            id: wifiIconBtn
                            Layout.alignment: Qt.AlignCenter
                            implicitWidth: ThemeState.sc(24)
                            implicitHeight: ThemeState.sc(24)
                            radius: ThemeState.sc(12)
                            color: ThemeState.activePopup === "wifi" ? ThemeState.m3primaryContainer : "transparent"
                            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                            Md3Icon {
                                anchors.centerIn: parent
                                name: SystemServices.wifiIcon
                                size: ThemeState.sc(17)
                                color: ThemeState.activePopup === "wifi"
                                    ? ThemeState.m3onPrimaryContainer
                                    : (SystemServices.wifiEnabled ? statusLayout.fg : ThemeState.m3onSurfaceVariant)
                            }
                            Md3StateLayer {
                                radius: ThemeState.sc(12)
                                stateColor: ThemeState.activePopup === "wifi" ? ThemeState.m3onPrimaryContainer : statusLayout.fg
                                onClicked: ThemeState.togglePopup("wifi", barWin.screenName, barWin.anchorFor(wifiIconBtn))
                            }
                        }

                        Rectangle {
                            id: volIconBtn
                            Layout.alignment: Qt.AlignCenter
                            implicitWidth: ThemeState.sc(24)
                            implicitHeight: ThemeState.sc(24)
                            radius: ThemeState.sc(12)
                            color: ThemeState.activePopup === "sound" ? ThemeState.m3primaryContainer : "transparent"
                            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                            Md3Icon {
                                id: volIcon
                                anchors.centerIn: parent
                                name: SystemServices.volumeIcon
                                size: ThemeState.sc(17)
                                fill: (SystemServices.muted || statusPill.wheelOsdKind === "volume" || ThemeState.activePopup === "sound") ? 1.0 : 0.0
                                color: ThemeState.activePopup === "sound"
                                    ? ThemeState.m3onPrimaryContainer
                                    : (statusPill.wheelOsdKind === "volume"
                                        ? (statusPill.wheelOsdPct <= 0 ? ThemeState.m3error : (ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary))
                                        : (SystemServices.muted ? ThemeState.m3error : statusLayout.fg))
                                scale: statusPill.wheelOsdKind === "volume" ? 1.18 : 1.0
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            }
                            Md3StateLayer {
                                radius: ThemeState.sc(12)
                                stateColor: ThemeState.activePopup === "sound" ? ThemeState.m3onPrimaryContainer : statusLayout.fg
                                onClicked: ThemeState.togglePopup("sound", barWin.screenName, barWin.anchorFor(volIconBtn))
                            }
                        }

                        Item {
                            visible: barWin.isVertical
                            Layout.alignment: Qt.AlignCenter
                            Layout.topMargin: ThemeState.sc(2)
                            implicitWidth: Math.max(vClockCol.implicitWidth, vOsdCol.implicitWidth)
                            implicitHeight: Math.max(vClockCol.implicitHeight, vOsdCol.implicitHeight)

                            ColumnLayout {
                                id: vClockCol
                                anchors.centerIn: parent
                                spacing: -ThemeState.sc(3)
                                opacity: statusPill.wheelOsdKind === "" ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: SystemServices.hoursText
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(13)
                                    font.weight: Font.Bold
                                    color: statusLayout.fg
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: SystemServices.minutesText
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(13)
                                    font.weight: Font.Bold
                                    color: ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary
                                }
                            }

                            ColumnLayout {
                                id: vOsdCol
                                anchors.centerIn: parent
                                spacing: -ThemeState.sc(1)
                                visible: opacity > 0.01
                                opacity: statusPill.wheelOsdKind !== "" ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: String(statusPill.wheelOsdPct)
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(12.5)
                                    font.weight: Font.Bold
                                    color: ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: statusPill.wheelOsdKind === "brightness" ? "亮度" : "音量"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(9)
                                    font.weight: Font.Medium
                                    color: ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                }
                            }
                        }

                        Item {
                            visible: !barWin.isVertical
                            Layout.alignment: Qt.AlignCenter
                            implicitWidth: Math.max(hClockTxt.implicitWidth, hOsdTxt.implicitWidth)
                            implicitHeight: Math.max(hClockTxt.implicitHeight, hOsdTxt.implicitHeight)

                            Text {
                                id: hClockTxt
                                anchors.centerIn: parent
                                text: SystemServices.timeText
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(13)
                                font.weight: Font.Bold
                                color: statusLayout.fg
                                opacity: statusPill.wheelOsdKind === "" ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            }

                            Text {
                                id: hOsdTxt
                                anchors.centerIn: parent
                                text: String(statusPill.wheelOsdPct) + "%"
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(12.5)
                                font.weight: Font.Bold
                                color: ThemeState.activePopup === "quicksettings" ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary
                                visible: opacity > 0.01
                                opacity: statusPill.wheelOsdKind !== "" ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            }
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const p = point.position;
                            const bCenter = brightIcon.mapToItem(statusPill, brightIcon.width * 0.5, brightIcon.height * 0.5);
                            const vCenter = volIcon.mapToItem(statusPill, volIcon.width * 0.5, volIcon.height * 0.5);
                            const dBright = barWin.isVertical ? Math.abs(p.y - bCenter.y) : Math.abs(p.x - bCenter.x);
                            const dVol = barWin.isVertical ? Math.abs(p.y - vCenter.y) : Math.abs(p.x - vCenter.x);
                            const band = ThemeState.sc(15);
                            let target = "";
                            if (dBright <= band && dBright <= dVol)
                                target = "brightness";
                            else if (dVol <= band)
                                target = "volume";
                            if (target === "") {
                                event.accepted = false;
                                return;
                            }
                            const rawDelta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            if (rawDelta === 0) {
                                event.accepted = true;
                                return;
                            }
                            const now = Date.now();
                            if (statusPill._wheelAccKind !== target || (now - statusPill._wheelAccTs) > 260)
                                statusPill._wheelAcc = 0;
                            statusPill._wheelAccKind = target;
                            statusPill._wheelAccTs = now;
                            statusPill._wheelAcc += rawDelta;
                            const steps = Math.max(-3, Math.min(3, Math.trunc(statusPill._wheelAcc / 120)));
                            if (steps !== 0) {
                                statusPill._wheelAcc -= steps * 120;
                                if (target === "brightness") {
                                    const nextB = SystemServices.stepScreenBrightness(barWin.screen, steps * 0.05);
                                    statusPill.wheelOsdKind = "brightness";
                                    statusPill.wheelOsdPct = Math.round(nextB * 100);
                                    ThemeState.showOsdPopup("brightness-osd", barWin.screenName, barWin.anchorFor(brightIconBtn));
                                } else {
                                    const nextV = SystemServices.stepVolume(steps * 0.05);
                                    statusPill.wheelOsdKind = "volume";
                                    statusPill.wheelOsdPct = Math.round(nextV * 100);
                                    ThemeState.showOsdPopup("sound-osd", barWin.screenName, barWin.anchorFor(volIconBtn));
                                }
                                wheelOsdTimer.restart();
                            }
                            event.accepted = true;
                        }
                    }
                }

                // 6. Search Button
                BarCircleButton {
                    iconName: "search"
                    onClicked: SystemServices.openKRunner()
                }

                // 7. Tray Settings Button
                BarCircleButton {
                    id: settingsBtn
                    onYChanged: barWin.queueSyncLivePopupAnchor()
                    onXChanged: barWin.queueSyncLivePopupAnchor()
                    iconName: "settings"
                    iconFill: ThemeState.activePopup === "settings" ? 1.0 : 0.0
                    active: ThemeState.activePopup === "settings"
                    onClicked: ThemeState.togglePopup("settings", barWin.screenName, barWin.anchorFor(settingsBtn))
                }
            }
        }

        // Outer curved drag handle (subtle semi-transparent at rest, bright on hover)
        Item {
            id: dragHandleBox
            z: plate.z + 2
            visible: barWin.revealed && !barWin.fullscreenBlocked
            opacity: barWin.draggingPos ? 1.0 : (dragHandleHover.hovered ? 0.96 : 0.46)
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            readonly property real f: Math.max(ThemeState.sc(12), plate.flare)
            readonly property real padH: ThemeState.sc(6)
            readonly property real gap: ThemeState.sc(5.5)
            readonly property real invR: Math.max(ThemeState.sc(7), f - gap)
            readonly property real capR: Math.max(ThemeState.sc(12), plate.outerRadius) + gap

            x: {
                if (barWin.isInverted) {
                    if (barWin.edge === "right")
                        return Math.round(plate.x + plate.width - f - padH);
                    if (barWin.edge === "left")
                        return Math.round(plate.x - padH);
                    return Math.round(plate.x + plate.width - padH);
                }
                if (barWin.isVertical)
                    return Math.round(plate.x + plate.width * 0.5 - width * 0.5);
                return Math.round(plate.x + plate.width - ThemeState.sc(2));
            }
            y: {
                if (barWin.isInverted) {
                    if (barWin.edge === "bottom")
                        return Math.round(plate.y + plate.height - f - padH);
                    if (barWin.edge === "top")
                        return Math.round(plate.y - padH);
                    return Math.round(plate.y + plate.height - padH);
                }
                if (barWin.isVertical)
                    return Math.round(plate.y + plate.height - ThemeState.sc(2));
                return Math.round(plate.y + plate.height * 0.5 - height * 0.5);
            }
            width: barWin.isInverted ? Math.round(f + padH * 2) : (barWin.isVertical ? ThemeState.sc(44) : ThemeState.sc(20))
            height: barWin.isInverted ? Math.round(f + padH * 2) : (barWin.isVertical ? ThemeState.sc(20) : ThemeState.sc(44))

            readonly property string arcPath: {
                let cx = 0;
                let cy = 0;
                let r = invR;
                let a1 = 0;
                let a2 = 0;
                if (barWin.isInverted) {
                    r = invR;
                    if (barWin.edge === "right") {
                        cx = padH;
                        cy = f + padH;
                        a1 = -76;
                        a2 = -14;
                    } else if (barWin.edge === "left") {
                        cx = f + padH;
                        cy = f + padH;
                        a1 = -166;
                        a2 = -104;
                    } else if (barWin.edge === "bottom") {
                        cx = f + padH;
                        cy = padH;
                        a1 = 104;
                        a2 = 166;
                    } else {
                        cx = f + padH;
                        cy = f + padH;
                        a1 = 194;
                        a2 = 256;
                    }
                } else {
                    r = capR;
                    if (barWin.isVertical) {
                        cx = width * 0.5;
                        cy = ThemeState.sc(2) - plate.outerRadius;
                        a1 = 62;
                        a2 = 118;
                    } else {
                        cx = ThemeState.sc(2) - plate.outerRadius;
                        cy = height * 0.5;
                        a1 = -28;
                        a2 = 28;
                    }
                }
                const rad1 = a1 * Math.PI / 180;
                const rad2 = a2 * Math.PI / 180;
                const x1 = (cx + r * Math.cos(rad1)).toFixed(2);
                const y1 = (cy + r * Math.sin(rad1)).toFixed(2);
                const x2 = (cx + r * Math.cos(rad2)).toFixed(2);
                const y2 = (cy + r * Math.sin(rad2)).toFixed(2);
                const rs = r.toFixed(2);
                return "M " + x1 + " " + y1 + " A " + rs + " " + rs + " 0 0 1 " + x2 + " " + y2;
            }

            readonly property real coreWidth: barWin.draggingPos ? 3.8 : (dragHandleHover.hovered ? 3.4 : 2.8)

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                antialiasing: true

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: Qt.rgba(0, 0, 0, 0.28)
                    strokeWidth: dragHandleBox.coreWidth + 2.4
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: dragHandleBox.arcPath }
                }

                ShapePath {
                    fillColor: "transparent"
                    strokeColor: barWin.draggingPos ? (barWin.snappedCenter ? ThemeState.m3primary : ThemeState.m3primaryContainer) : "#FFFFFF"
                    strokeWidth: dragHandleBox.coreWidth
                    capStyle: ShapePath.RoundCap
                    PathSvg { path: dragHandleBox.arcPath }
                }
            }

            HoverHandler {
                id: dragHandleHover
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton
                cursorShape: barWin.draggingPos ? Qt.ClosedHandCursor : (barWin.isVertical ? Qt.SizeVerCursor : Qt.SizeHorCursor)

                property real startPtr: 0
                property real startPlate: 0

                onPressed: mouse => {
                    ThemeState.closePopups();
                    const pt = dragArea.mapToItem(hoverContainer, mouse.x, mouse.y);
                    startPtr = barWin.isVertical ? pt.y : pt.x;
                    startPlate = barWin.isVertical ? plate.y : plate.x;
                    barWin.dragOffset = ThemeState.offsetFor(barWin.screenName);
                    barWin.snappedCenter = Math.abs(barWin.dragOffset - 0.5) < 0.005;
                    barWin.draggingPos = true;
                }

                onPositionChanged: mouse => {
                    if (!barWin.draggingPos)
                        return;
                    const pt = dragArea.mapToItem(hoverContainer, mouse.x, mouse.y);
                    const curPtr = barWin.isVertical ? pt.y : pt.x;
                    const travel = Math.max(1, barWin.maxAlong - barWin.minAlong);
                    const rawPos = Math.max(barWin.minAlong, Math.min(barWin.maxAlong, startPlate + (curPtr - startPtr)));
                    let ratio = (rawPos - barWin.minAlong) / travel;
                    if (Math.abs(ratio - 0.5) < 0.022) {
                        ratio = 0.5;
                        barWin.snappedCenter = true;
                    } else {
                        barWin.snappedCenter = false;
                    }
                    barWin.dragOffset = ratio;
                }

                onReleased: {
                    if (!barWin.draggingPos)
                        return;
                    ThemeState.setScreenOffset(barWin.screenName, barWin.dragOffset);
                    barWin.draggingPos = false;
                    barWin.snappedCenter = false;
                }

                onCanceled: {
                    if (!barWin.draggingPos)
                        return;
                    ThemeState.setScreenOffset(barWin.screenName, barWin.dragOffset);
                    barWin.draggingPos = false;
                    barWin.snappedCenter = false;
                }

                onDoubleClicked: {
                    barWin.draggingPos = false;
                    barWin.snappedCenter = false;
                    ThemeState.resetScreenOffset(barWin.screenName);
                }
            }
        }
        }

        component BarCircleButton: Item {
            id: btn
            property string iconName: ""
            property real iconSize: ThemeState.sc(19)
            property real iconFill: 0.0
            property bool active: false
            property bool tonal: false

            signal clicked()

            Layout.alignment: Qt.AlignCenter
            implicitWidth: ThemeState.sc(38)
            implicitHeight: ThemeState.sc(38)

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: btn.active
                    ? ThemeState.m3primaryContainer
                    : (btn.tonal ? ThemeState.m3secondaryContainer : "transparent")

                Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }
            }

            Md3Icon {
                anchors.centerIn: parent
                name: btn.iconName
                size: btn.iconSize
                fill: btn.iconFill
                color: btn.active
                    ? ThemeState.m3onPrimaryContainer
                    : (btn.tonal ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface)
            }

            Md3StateLayer {
                radius: width / 2
                stateColor: btn.active ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                onClicked: btn.clicked()
            }
        }
    }
}
