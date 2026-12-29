import QtQuick

// Unified Dock Widget Tile Host:
//   - Grid sizing: spanUnits = 2 (default 2x1) => cardAlong = 2 * S + 1 * G, outer slotRest = 2 * (S + G)
//     (generalized for N in {1, 2, 3}: cardAlong = N * S + (N - 1) * G, slotRest = N * (S + G))
//   - Automatic vertical-dock transposition: horizontal Dock => (2S+G) × S; vertical Dock => S × (2S+G)
//   - Unified recessed MD3 / Glass squircle tile base matching groupTile curvature (S * 0.24)
//   - Click to toggle liquid meniscus detail popup, right-click for span/order/hide menu, drag to reorder
Item {
    id: root

    property var dockView: null
    property string widgetId: ""
    property bool enter: false
    property bool leaving: false
    property bool lifeReady: false
    property int cellHeight: (dockView ? dockView.iconSize : Config.iconSize) + 20
    property real presence: 1
    property real presenceGoal: 1
    property bool settling: false

    readonly property string kind: "widget"
    readonly property string slotKind: "widget"
    readonly property string appId: widgetId

    readonly property bool vertical: dockView ? dockView.vertical : false
    readonly property string edge: dockView ? dockView.edge : "bottom"
    readonly property int iconUnit: dockView ? dockView.iconSize : Config.iconSize
    readonly property int gapUnit: Config.iconSpacing
    readonly property int defaultSpan: Widgets.defaultSpanFor(widgetId)
    // `autoSpanUnits` comes from Dock's width-budget auto-degradation (>0 overrides configured span).
    property int autoSpanUnits: 0
    readonly property int configuredSpanUnits: {
        Config.widgetSpans;
        return Config.widgetSpanFor(widgetId, defaultSpan);
    }
    readonly property int spanUnits: (autoSpanUnits >= 1 && autoSpanUnits <= 3)
        ? Math.min(configuredSpanUnits, autoSpanUnits)
        : configuredSpanUnits

    // Exact N-icon + (N-1)-gap card span (default 2x1 => 2*S + G!)
    readonly property real cardAlong: spanUnits * iconUnit + (spanUnits - 1) * gapUnit
    readonly property real cardAcross: iconUnit
    readonly property real cardW: vertical ? cardAcross : cardAlong
    readonly property real cardH: vertical ? cardAlong : cardAcross
    readonly property real slotRest: cardAlong + gapUnit
    readonly property real restWidth: slotRest * presence

    // Used by Dock.captureAnchor(item) so the C2 liquid meniscus bridge matches the widget tile's actual along-dock width!
    readonly property real baseIconSize: Math.round(cardAlong)
    readonly property point iconEdgePoint: Qt.point(width * 0.5, height * 0.5)
    readonly property string tipText: ""

    readonly property bool popupOpenHere: !!(dockView && dockView.widgetOpen && dockView.activeWidgetId === widgetId)
    readonly property bool hot: tileHover.hovered
    property bool pressed: false
    property bool dragging: false
    property real dragStartCoord: 0

    width: vertical ? cellHeight : restWidth
    height: vertical ? restWidth : cellHeight
    opacity: presence < 0.001 ? 0 : Math.min(1, presence * 1.25)
    z: dragging ? 20 : (hot ? 4 : 0)

    function retarget() {
        presenceGoal = leaving ? 0 : 1;
    }

    function trackSettle() {
        const moving = Math.abs(presence - presenceGoal) > 0.0015;
        if (moving === settling)
            return;
        settling = moving;
        if (dockView)
            dockView.settlingSlots = Math.max(0, dockView.settlingSlots + (moving ? 1 : -1));
    }

    onEnterChanged: {
        if (lifeReady || !enter)
            return;
        presence = 0;
        presenceGoal = 0;
    }
    onLeavingChanged: if (lifeReady) retarget()
    onPresenceGoalChanged: trackSettle()

    Component.onCompleted: {
        if (enter) {
            presence = 0;
            presenceGoal = 0;
            lifeReady = true;
            Qt.callLater(retarget);
        } else {
            presence = leaving ? 0 : 1;
            presenceGoal = presence;
            lifeReady = true;
        }
    }

    Component.onDestruction: {
        if (settling && dockView)
            dockView.settlingSlots = Math.max(0, dockView.settlingSlots - 1);
    }

    FrameAnimation {
        running: Math.abs(root.presence - root.presenceGoal) > 0.001
        onTriggered: {
            const dt = frameTime > 0 ? frameTime : 0.016;
            const a = 1 - Math.exp(-dt / 0.11);
            const goal = root.presenceGoal;
            let next = root.presence + (goal - root.presence) * a;
            if (Math.abs(next - goal) < 0.001)
                next = goal;
            root.presence = next;
            root.trackSettle();
            if (next === 0 && root.leaving && root.dockView)
                root.dockView.releaseSlot("widget", root.widgetId);
        }
    }

    Rectangle {
        id: tileCard
        anchors.centerIn: parent
        width: root.cardW
        height: root.cardH
        radius: root.spanUnits === 1
            ? Math.max(14, Math.round(root.iconUnit * 0.34))
            : Math.min(height * 0.5, Math.max(16, Math.round(root.iconUnit * 0.38)))
        clip: true
        scale: root.pressed ? 0.95 : ((root.hot || root.popupOpenHere) ? 1.028 : 1.0)
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        // Pure Material 3 Expressive tonal nesting (borderless surfaceLowest/High -> primaryContainer/secondaryContainer)
        // Child widgets (e.g. Translate selection highlight) can drive `hasCustomBg` + `customBgColor` directly on `tileCard`
        // so rounded corners stay crisp without unclipped inner Rectangles or extra FBO masks.
        readonly property color restFill: Theme.isLight ? Theme.m3surfaceLowest : Theme.m3surfaceHigh
        readonly property color hoverFill: Theme.isLight ? Theme.m3surfaceLow : Theme.m3surfaceHighest
        readonly property color openFill: Theme.m3primaryContainer
        readonly property bool childHasCustomBg: !!(loader.item && ("hasCustomBg" in loader.item) && loader.item.hasCustomBg)
        readonly property color childCustomBg: (childHasCustomBg && ("customBgColor" in loader.item)) ? loader.item.customBgColor : restFill

        color: root.popupOpenHere ? openFill : (childHasCustomBg ? childCustomBg : (root.hot ? hoverFill : restFill))
        border.width: root.popupOpenHere ? 1.5 : 0
        border.color: root.popupOpenHere ? Theme.m3primary : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        Loader {
            id: loader
            anchors.fill: parent
            source: root.widgetId !== "" ? Widgets.sourceFor(root.widgetId) : ""
            onLoaded: root.syncChildProps()
            onStatusChanged: {
                if (status === Loader.Error)
                    console.warn("future-dock: widget failed:", root.widgetId, source);
            }
        }
    }

    function syncChildProps() {
        const it = loader.item;
        if (!it)
            return;
        if ("dockView" in it) it.dockView = Qt.binding(() => root.dockView);
        if ("vertical" in it) it.vertical = Qt.binding(() => root.vertical);
        if ("spanUnits" in it) it.spanUnits = Qt.binding(() => root.spanUnits);
        if ("iconUnit" in it) it.iconUnit = Qt.binding(() => root.iconUnit);
        if ("popupOpen" in it) it.popupOpen = Qt.binding(() => root.popupOpenHere);
        if ("tileRadius" in it) it.tileRadius = Qt.binding(() => tileCard.radius);
        if ("tileHovered" in it) it.tileHovered = Qt.binding(() => root.hot);
    }

    HoverHandler {
        id: tileHover
        cursorShape: Qt.PointingHandCursor
        onHoveredChanged: {
            if (!root.dockView)
                return;
            if (hovered && root.dockView.tipIcon)
                root.dockView.tipIcon = null;
        }
    }

    MouseArea {
        anchors.fill: tileCard
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property real pressAlong: 0
        property bool movedReorder: false

        onPressed: mouse => {
            root.pressed = true;
            movedReorder = false;
            const gpt = mapToItem(root.parent, mouse.x, mouse.y);
            pressAlong = root.vertical ? gpt.y : gpt.x;
        }
        onPositionChanged: mouse => {
            if (!(mouse.buttons & Qt.LeftButton) || Config.lockLayout || Widgets.enabledIds.length <= 1)
                return;
            const gpt = mapToItem(root.parent, mouse.x, mouse.y);
            const curAlong = root.vertical ? gpt.y : gpt.x;
            const diff = curAlong - pressAlong;
            const stepThresh = Math.max(36, root.slotRest * 0.58);
            if (Math.abs(diff) >= stepThresh) {
                const step = diff > 0 ? 1 : -1;
                Config.moveWidget(root.widgetId, step, Widgets.enabledIds);
                pressAlong = curAlong;
                movedReorder = true;
                root.dragging = true;
            }
        }
        onReleased: mouse => {
            root.pressed = false;
            const wasReorder = movedReorder;
            root.dragging = false;
            movedReorder = false;
            if (wasReorder || !root.dockView)
                return;
            if (mouse.button === Qt.RightButton) {
                root.dockView.openMenu(root);
            } else if (mouse.button === Qt.LeftButton) {
                if (Widgets.hasPopupFor(root.widgetId)) {
                    root.dockView.toggleWidgetPopup(root, root.widgetId);
                } else if (loader.item && typeof loader.item.handlePrimaryClick === "function") {
                    loader.item.handlePrimaryClick(mouse.x, mouse.y);
                }
            }
        }
        onCanceled: {
            root.pressed = false;
            root.dragging = false;
            movedReorder = false;
        }
    }
}
