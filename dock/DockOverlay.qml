import Quickshell
import Quickshell.Wayland
import QtQuick
import "../tray/theme"

PanelWindow {
    id: overlay

    required property var dockView

    screen: dockView ? dockView.screen : null
    visible: true
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property string activeKind: {
        if (!dockView)
            return "";
        if (dockView.menuOpen && dockView.menuItems && dockView.menuItems.length > 0)
            return "menu";
        if (dockView.previewOpen)
            return "preview";
        if (dockView.folderOpen)
            return "folder";
        if (dockView.groupOpen)
            return "group";
        if (dockView.widgetOpen && dockView.activeWidgetId !== "")
            return "widget";
        if (dockView.launcherOpen)
            return "launcher";
        if (dockView.settingsHere)
            return "settings";
        return "";
    }
    property string latchedKind: ""
    property string latchedWidgetId: ""
    readonly property string effectiveKind: activeKind !== "" ? activeKind : latchedKind
    readonly property string effectiveWidgetId: (dockView && dockView.widgetOpen && dockView.activeWidgetId !== "")
        ? dockView.activeWidgetId
        : latchedWidgetId

    onActiveKindChanged: {
        if (activeKind !== "") {
            if (ThemeState.activePopup !== "")
                ThemeState.closePopups();
            const switching = latchedKind !== "" && latchedKind !== activeKind;
            latchedKind = activeKind;
            if (activeKind === "widget" && dockView && dockView.activeWidgetId !== "")
                latchedWidgetId = dockView.activeWidgetId;
            surface.resetDismissGrace();
            if (overlay.modalOverlay) {
                if (switching) {
                    overlay.focusGrabPulse = true;
                    focusPulseTimer.restart();
                }
                Qt.callLater(() => {
                    if (overlay.modalOverlay && !surface.activeFocus)
                        surface.forceActiveFocus();
                });
            }
        }
        if (activeKind !== "menu") {
            subCloseTimer.stop();
            dockSubMenu.close();
        }
    }

    readonly property bool modalOverlay: !!(dockView && (
        dockView.settingsHere
        || dockView.menuOpen
        || dockView.launcherOpen
        || dockView.widgetOpen
        || (dockView.folderOpen && dockView.folderPinned)
        || (dockView.groupOpen && dockView.groupPinned)
        || (dockView.previewOpen && dockView.previewPinned)
    ))
    readonly property bool anyAlive: popupHost.alive

    onAnyAliveChanged: {
        if (dockView)
            dockView.overlayBusy = anyAlive;
    }

    property bool focusGrabPulse: false
    readonly property bool wantLauncherFocus: !!(dockView && dockView.launcherOpen)
    property int kbFocusMode: WlrKeyboardFocus.None

    function syncKbFocus() {
        const next = focusGrabPulse
            ? WlrKeyboardFocus.Exclusive
            : (modalOverlay ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None);
        if (kbFocusMode !== next)
            kbFocusMode = next;
    }

    onFocusGrabPulseChanged: syncKbFocus()
    onModalOverlayChanged: {
        syncKbFocus();
        if (modalOverlay && (activeKind === "folder" || activeKind === "group" || activeKind === "widget")) {
            focusGrabPulse = true;
            focusPulseTimer.restart();
        }
    }

    Connections {
        target: dockView
        function onActiveWidgetIdChanged() {
            if (dockView && dockView.widgetOpen && dockView.activeWidgetId !== "")
                overlay.latchedWidgetId = dockView.activeWidgetId;
        }
    }

    Component.onCompleted: {
        if (dockView)
            dockView.overlayBusy = anyAlive;
        syncKbFocus();
    }

    Component.onDestruction: {
        if (dockView)
            dockView.overlayBusy = false;
    }

    onWantLauncherFocusChanged: {
        if (wantLauncherFocus) {
            focusGrabPulse = true;
            focusPulseTimer.restart();
        } else if (!overlay.modalOverlay) {
            focusGrabPulse = false;
            focusPulseTimer.stop();
        }
    }

    Timer {
        id: focusPulseTimer
        interval: 75
        repeat: false
        onTriggered: overlay.focusGrabPulse = false
    }

    WlrLayershell.namespace: "future-dock-overlay-" + (dockView ? dockView.screenName : "")
    // Keep popups on WlrLayer.Top (KWin AboveLayer) so Wayland IME candidate
    // popups (InputPanelV1Window on OverlayLayer) always stack above them.
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: kbFocusMode

    readonly property Item activeHost: popupHost.blurActive ? popupHost : null

    readonly property Item inputHost: (popupHost.open && popupHost.popupItem && popupHost.popupItem.visible)
        ? popupHost
        : null

    readonly property rect activeBounds: activeHost ? activeHost.blurBounds : Qt.rect(0, 0, 0, 0)
    readonly property rect inputBounds: {
        let res = inputHost ? inputHost.visualBounds : Qt.rect(0, 0, 0, 0);
        const mergeRect = r => {
            if (!r || r.width <= 0 || r.height <= 0)
                return;
            if (res.width <= 0 || res.height <= 0) {
                res = r;
                return;
            }
            const x0 = Math.min(res.x, r.x);
            const y0 = Math.min(res.y, r.y);
            const x1 = Math.max(res.x + res.width, r.x + r.width);
            const y1 = Math.max(res.y + res.height, r.y + r.height);
            res = Qt.rect(x0, y0, x1 - x0, y1 - y0);
        };
        if (inputHost === popupHost && overlay.activeKind === "menu" && dockSubMenu.shown)
            mergeRect(dockSubMenu.visualBounds);
        if (surface.activePopMenu && surface.activePopMenu.shown)
            mergeRect(surface.activePopMenu.visualBounds);
        return res;
    }

    mask: Region {
        x: overlay.inputBounds.x
        y: overlay.inputBounds.y
        width: overlay.inputBounds.width
        height: overlay.inputBounds.height
    }

    BackgroundEffect.blurRegion: Region {
        x: Theme.useBlur ? overlay.activeBounds.x : 0
        y: Theme.useBlur ? overlay.activeBounds.y : 0
        width: Theme.useBlur ? overlay.activeBounds.width : 0
        height: Theme.useBlur ? overlay.activeBounds.height : 0
        radius: (Theme.useBlur && overlay.activeHost) ? overlay.activeHost.blurRadius : 0
    }

    FocusScope {
        id: surface
        anchors.fill: parent
        focus: overlay.modalOverlay
        readonly property bool isPopMenuRoot: true
        property var activePopMenu: null

        property bool hadSurfaceFocus: false
        property bool graceExpired: false

        Timer {
            id: overlayGraceTimer
            interval: 220
            repeat: false
            onTriggered: surface.graceExpired = true
        }

        function resetDismissGrace() {
            hadSurfaceFocus = false;
            graceExpired = false;
            if (overlay.modalOverlay)
                overlayGraceTimer.restart();
        }

        onActiveFocusChanged: {
            const recentWheelPreview = overlay.activeKind === "preview" && overlay.dockView
                && (Date.now() - overlay.dockView.lastWheelSwitchMs) < 600;
            if (activeFocus)
                hadSurfaceFocus = true;
            else if (overlay.modalOverlay && hadSurfaceFocus && graceExpired && overlay.dockView
                    && !overlay.dockView.overIcons && !overlay.dockView.overPreview && !overlay.dockView.overWidget && !recentWheelPreview
                    && (Date.now() - overlay.dockView.lastPopupSwitchMs) > 280)
                overlay.dockView.dismissPopups();
        }

        Connections {
            target: overlay
            function onModalOverlayChanged() { surface.resetDismissGrace(); }
        }

        Connections {
            target: Tasks
            function onActiveWindowSwitched() {
                const recentWheelPreview = overlay.activeKind === "preview" && overlay.dockView
                    && (Date.now() - overlay.dockView.lastWheelSwitchMs) < 600;
                if (overlay.modalOverlay && surface.graceExpired && overlay.dockView
                        && !recentWheelPreview
                        && (Date.now() - overlay.dockView.lastPopupSwitchMs) > 280)
                    overlay.dockView.dismissPopups();
            }
        }

        Keys.onEscapePressed: event => {
            if (overlay.dockView)
                overlay.dockView.dismissPopups();
            event.accepted = true;
        }

        property bool prewarmReady: false
        property bool gpuWarmed: false
        Timer {
            interval: 350
            running: true
            repeat: false
            onTriggered: surface.prewarmReady = true
        }

        Loader {
            id: gpuWarmupLoader
            active: surface.prewarmReady && !surface.gpuWarmed && overlay.width > 1 && overlay.height > 1
            sourceComponent: Item {
                id: warmupBox
                width: 4
                height: 4
                opacity: 0.001
                property int ticks: 0
                Rectangle {
                    id: warmupSrcItem
                    width: 4
                    height: 4
                    color: "transparent"
                }
                ShaderEffectSource {
                    id: warmupTex
                    width: 4
                    height: 4
                    sourceItem: warmupSrcItem
                    hideSource: true
                    live: true
                    visible: false
                }
                ShaderEffect {
                    width: 4
                    height: 4
                    supportsAtlasTextures: true
                    property real uK: 20.0
                    property real uRecoil: 0.0
                    property real uContentAlpha: 0.0
                    property vector4d uBoxRect: Qt.vector4d(0, 0, 4, 4)
                    property vector4d uBodyRect: Qt.vector4d(2, 2, 1, 1)
                    property vector4d uBarRect: Qt.vector4d(2, 2, 2, 2)
                    property vector4d uSocketRect: Qt.vector4d(0, 1, 1, 1)
                    property vector4d uRadii: Qt.vector4d(1, 1, 1, 3)
                    property vector4d uExtra: Qt.vector4d(0, 2, 2, 0)
                    property vector4d uFillColor: Qt.vector4d(1, 1, 1, 0)
                    property vector4d uBorderColor: Qt.vector4d(1, 1, 1, 0)
                    property vector4d uShadowColor: Qt.vector4d(0, 0, 0, 0)
                    property vector4d uShadowParams: Qt.vector4d(0, 0, 0, -20)
                    property var contentTex: warmupTex
                    fragmentShader: Qt.resolvedUrl("../shared/shaders/meniscus_gooey.frag.qsb")
                }
                FrameAnimation {
                    running: true
                    onTriggered: {
                        warmupBox.ticks++;
                        if (warmupBox.ticks >= 3)
                            surface.gpuWarmed = true;
                    }
                }
            }
        }

        CellSplitPopup {
            id: popupHost
            z: 40
            dockView: overlay.dockView
            open: overlay.activeKind !== ""
            prewarm: false
            idleUnloadMs: 12000
            positionFromHost: true
            onKeepAliveChanged: {
                if (!keepAlive && !alive && overlay.activeKind === "") {
                    overlay.latchedKind = "";
                    overlay.latchedWidgetId = "";
                }
            }
            anchorItem: {
                if (!overlay.dockView)
                    return null;
                switch (overlay.effectiveKind) {
                case "settings": return overlay.dockView.settingsAnchor;
                case "launcher": return !overlay.dockView.launcherCustomAnchor ? overlay.dockView.launcherAnchor : null;
                case "folder": return overlay.dockView.folderAnchor;
                case "group": return overlay.dockView.groupAnchor;
                case "widget": return overlay.dockView.widgetAnchor;
                case "preview": return overlay.dockView.previewAnchor;
                case "menu": return overlay.dockView.menuAnchor;
                default: return null;
                }
            }
            anchorSnapshot: {
                if (!overlay.dockView)
                    return null;
                switch (overlay.effectiveKind) {
                case "settings": return overlay.dockView.settingsSnap;
                case "launcher": return overlay.dockView.launcherSnap;
                case "folder": return overlay.dockView.folderSnap;
                case "group": return overlay.dockView.groupSnap;
                case "widget": return overlay.dockView.widgetSnap;
                case "preview": return overlay.dockView.previewSnap;
                case "menu": return overlay.dockView.menuSnap;
                default: return null;
                }
            }
            edgeOverride: (overlay.effectiveKind === "launcher" && overlay.dockView && overlay.dockView.launcherCustomAnchor)
                ? overlay.dockView.launcherCustomEdge : ""
            rimCoordOverride: (overlay.effectiveKind === "launcher" && overlay.dockView && overlay.dockView.launcherCustomAnchor)
                ? overlay.dockView.launcherCustomRim : -1
            alongCoordOverride: (overlay.effectiveKind === "launcher" && overlay.dockView && overlay.dockView.launcherCustomAnchor)
                ? overlay.dockView.launcherCustomAlong : -1
            barStartOverride: (overlay.effectiveKind === "launcher" && overlay.dockView && overlay.dockView.launcherCustomAnchor)
                ? overlay.dockView.launcherCustomBarStart : 0
            barSpanOverride: (overlay.effectiveKind === "launcher" && overlay.dockView && overlay.dockView.launcherCustomAnchor)
                ? overlay.dockView.launcherCustomBarSpan : 0
            barRadiusOverride: (overlay.effectiveKind === "launcher" && overlay.dockView && overlay.dockView.launcherCustomAnchor)
                ? overlay.dockView.launcherCustomBarRadius : 26
            splitKey: {
                if (!overlay.dockView)
                    return "";
                switch (overlay.effectiveKind) {
                case "settings": return "settings";
                case "launcher": return overlay.dockView.launcherCustomAnchor
                    ? ("launcher-tray:" + overlay.dockView.launcherCustomEdge)
                    : "launcher-dock";
                case "folder": return "folder:" + overlay.dockView.folderPath;
                case "group": return "group:" + overlay.dockView.groupToken;
                case "widget": return "widget:" + overlay.effectiveWidgetId;
                case "preview": return "preview:" + overlay.dockView.previewAppId;
                case "menu": return "menu:" + overlay.dockView.menuKind + ":" + overlay.dockView.menuAppId + ":" + overlay.dockView.menuSeq;
                default: return "";
                }
            }
            cornerRadius: {
                switch (overlay.effectiveKind) {
                case "settings":
                case "launcher": return 24;
                case "group":
                case "widget": return 22;
                case "folder": return 20;
                case "preview": return 18;
                case "menu": return 16;
                default: return 24;
                }
            }
            edgeOffset: overlay.effectiveKind === "menu" ? 16 : 18
            contentComponent: {
                switch (overlay.effectiveKind) {
                case "settings": return settingsComp;
                case "launcher": return launcherComp;
                case "folder": return folderComp;
                case "group": return groupComp;
                case "widget":
                    if (overlay.effectiveWidgetId === "Weather")
                        return weatherWidgetComp;
                    if (overlay.effectiveWidgetId === "Calendar")
                        return calendarWidgetComp;
                    return clockWidgetComp;
                case "preview": return previewComp;
                case "menu": return menuComp;
                default: return null;
                }
            }
        }

        Component {
            id: settingsComp
            SettingsPanel {
                dockView: overlay.dockView
                opened: popupHost.alive && overlay.effectiveKind === "settings"
            }
        }

        Component {
            id: launcherComp
            AppLauncher {
                dockView: overlay.dockView
                opened: popupHost.open && overlay.activeKind === "launcher"
            }
        }

        Component {
            id: folderComp
            FolderStack {
                dockView: overlay.dockView
                folderPath: overlay.dockView ? overlay.dockView.folderPath : ""
                anchorItem: overlay.dockView ? overlay.dockView.folderAnchor : null
                interactiveOpen: popupHost.open && overlay.activeKind === "folder"
            }
        }

        Component {
            id: groupComp
            GroupStack {
                dockView: overlay.dockView
                token: overlay.dockView ? overlay.dockView.groupToken : ""
                anchorItem: overlay.dockView ? overlay.dockView.groupAnchor : null
                interactiveOpen: popupHost.open && overlay.activeKind === "group"
            }
        }

        Component {
            id: clockWidgetComp
            ClockPopup {
                dockView: overlay.dockView
                opened: popupHost.open && overlay.activeKind === "widget" && overlay.effectiveWidgetId === "Clock"
            }
        }

        Component {
            id: weatherWidgetComp
            WeatherPopup {
                dockView: overlay.dockView
                opened: popupHost.open && overlay.activeKind === "widget" && overlay.effectiveWidgetId === "Weather"
            }
        }

        Component {
            id: calendarWidgetComp
            CalendarPopup {
                dockView: overlay.dockView
                opened: popupHost.open && overlay.activeKind === "widget" && overlay.effectiveWidgetId === "Calendar"
            }
        }

        Component {
            id: previewComp
            WindowPreview {
                dockView: overlay.dockView
                opened: popupHost.alive && overlay.effectiveKind === "preview"
                interactiveOpen: popupHost.open && overlay.activeKind === "preview"
                appId: overlay.dockView ? overlay.dockView.previewAppId : ""
                appName: overlay.dockView ? overlay.dockView.previewAppName : ""
                anchorItem: overlay.dockView ? overlay.dockView.previewAnchor : null
                iconSource: overlay.dockView ? overlay.dockView.previewIcon : ""
            }
        }

        Component {
            id: menuComp
            DockMenuPanel {
                items: overlay.dockView ? overlay.dockView.menuItems : []
                open: popupHost.open && overlay.activeKind === "menu"
                alive: popupHost.alive && overlay.effectiveKind === "menu"
                maxHeight: Math.max(120, (overlay.dockView && overlay.dockView.screen ? overlay.dockView.screen.height : 800) - 24)
                subMenuShown: dockSubMenu.shown
                onTriggered: item => {
                    subCloseTimer.stop();
                    dockSubMenu.close();
                    if (overlay.dockView)
                        overlay.dockView.runAction(item);
                }
                onRequestClose: {
                    subCloseTimer.stop();
                    dockSubMenu.close();
                    if (overlay.dockView)
                        overlay.dockView.menuOpen = false;
                }
                onOpenSubRequested: (index, subItems, rowYInCard) => {
                    subCloseTimer.stop();
                    const mx = popupHost.px;
                    const my = popupHost.py;
                    const mw = popupHost.pw;
                    const spaceRight = overlay.width - (mx + mw);
                    const openX = spaceRight >= (dockSubMenu.menuW - 4)
                        ? (mx + mw - 4)
                        : Math.max(8, mx - dockSubMenu.menuW + 4);
                    dockSubMenu.popupAligned(openX, my + rowYInCard - 6, 0, 0, subItems);
                }
                onCloseSubRequested: {
                    if (dockSubMenu.shown)
                        subCloseTimer.restart();
                }
                onSubMoveRequested: step => dockSubMenu.moveMainFocus(step)
                onSubTriggerRequested: dockSubMenu.triggerFocusedMain()
                onSubBackRequested: {
                    subCloseTimer.stop();
                    dockSubMenu.close();
                }
            }
        }

        Timer {
            id: subCloseTimer
            interval: 260
            repeat: false
            onTriggered: {
                if (!dockSubMenu.hoveredAny) {
                    dockSubMenu.close();
                    if (overlay.effectiveKind === "menu" && popupHost.popupItem) {
                        popupHost.popupItem.subParentIndex = -1;
                        popupHost.popupItem.subFocused = false;
                    }
                }
            }
        }

        PopMenu {
            id: dockSubMenu
            z: 65
            captureBackdrop: false
            takeFocusOnPopup: false
            fallbackWidth: overlay.dockView && overlay.dockView.screen ? overlay.dockView.screen.width : 1280
            fallbackHeight: overlay.dockView && overlay.dockView.screen ? overlay.dockView.screen.height : 800
            onHoveredAnyChanged: {
                if (hoveredAny)
                    subCloseTimer.stop();
            }
            onTriggered: item => {
                subCloseTimer.stop();
                dockSubMenu.close();
                if (overlay.dockView)
                    overlay.dockView.runAction(item);
            }
        }

        Component.onCompleted: surface.resetDismissGrace()
    }
}
