import QtQuick
import "../shared"
import "../shared/FluidPhysics.js" as FluidPhysics

// Permanently-Bridged Viscous Fluid Mitosis & Coalescence Host (Dockbar):
//   - Permanent C2 U-cove liquid meniscus bridge whose waist (rNeck) and cove fillets (kBar, kBody)
//     scale proportionally with the source icon's own width (iconSpan)!
//   - Three selectable presets in Settings ("smooth" 舒缓Q弹, "honey" 慢流凝脂, "bouncy" 灵动果冻).
Item {
    id: root

    required property var dockView
    property bool open: false
    property bool prewarm: false
    property int idleUnloadMs: 15000
    property bool keepAlive: false
    property Item anchorItem: null
    property var anchorSnapshot: null
    property string edgeOverride: ""
    property real rimCoordOverride: -1
    property real alongCoordOverride: -1
    property int cornerRadius: 24
    property bool positionFromHost: false
    property int edgeOffset: 18
    property real barStartOverride: 0
    property real barSpanOverride: 0
    property real barRadiusOverride: 26
    property string splitKey: ""
    property Component contentComponent: null

    readonly property bool isCellSplit: true
    readonly property bool cellSplitActive: true

    property var _phys: FluidPhysics.createState()
    property real sEmerge: 0.0
    property real sUnfold: 0.0
    property real recoilAmp: 0.0

    property string lastSplitKey: ""
    property real latchedAnchorAlong: -1
    property real latchedIconSpan: -1
    property string latchedEdge: ""
    property real latchedRim: -1

    // Spring-smoothed target geometry (including dispIconSpan!) for mercury-smooth gliding across icons
    property real dispAnchorAlong: -1
    property real vDispAnchor: 0
    property real dispIconSpan: -1
    property real vDispIconSpan: 0
    property real dispCenterAlong: -1
    property real vDispCenter: 0
    property real dispAcross: -1
    property real vDispAcross: 0
    property real dispAlong: -1
    property real vDispAlong: 0
    property real dispCornerRadius: -1
    property real vDispCornerRadius: 0
    property real dispGap: -1
    property real vDispGap: 0
    property bool glideRunning: false

    function sampleIconSpan() {
        if (anchorSnapshot && anchorSnapshot.valid && anchorSnapshot.iconSpan > 8)
            return anchorSnapshot.iconSpan;
        if (anchorItem && anchorItem.baseIconSize > 8)
            return anchorItem.baseIconSize;
        if (dockView && dockView.iconSize > 8)
            return dockView.iconSize;
        return 42.0;
    }

    readonly property real restIconSpan: latchedIconSpan > 8 ? latchedIconSpan : sampleIconSpan()
    readonly property real activeIconSpan: (dispIconSpan > 8 && isFinite(dispIconSpan)) ? dispIconSpan : restIconSpan

    property real curGap: -35.0
    property real curAlongC: 200
    property real curAcross: 32.0
    property real curAlong: 32.0
    property bool _hasVisualMass: false
    property bool _syncQueued: false
    property bool _inSync: false
    property int _warmFrames: 0
    property bool springRunning: false

    readonly property real bulgeOut: curGap + curAcross
    readonly property real bulgeMix: Math.max(0.0, Math.min(1.0, (bulgeOut + 2.0) / 26.0))
    readonly property bool hasCustomSnap: !!(anchorSnapshot && anchorSnapshot.valid && anchorSnapshot.custom)
    readonly property bool alive: open || springRunning || _hasVisualMass
    readonly property Item popupItem: contentLoader.item
    readonly property Item actualPopupItem: (popupItem && ("source" in popupItem) && popupItem.item) ? popupItem.item : popupItem
    readonly property bool popupResizable: !!(open && actualPopupItem && ("overrideWidth" in actualPopupItem))
    readonly property bool resizing: resizeOverlay.resizing
    readonly property string edge: (hasCustomSnap && anchorSnapshot.edge)
        ? anchorSnapshot.edge
        : (edgeOverride !== "" ? edgeOverride : (dockView ? dockView.edge : "bottom"))
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool lightMode: Theme.glassLight

    readonly property real maxPopupW: {
        const scrW = Math.max(400, width);
        if (edge === "left")
            return Math.max(320, Math.floor(scrW - rimCoord - effectiveGap - 16));
        if (edge === "right")
            return Math.max(320, Math.floor(rimCoord - effectiveGap - 16));
        return Math.max(320, scrW - 24);
    }
    readonly property real maxPopupH: {
        const scrH = Math.max(360, height);
        if (edge === "top")
            return Math.max(280, Math.floor(scrH - rimCoord - effectiveGap - 16));
        if (edge === "bottom")
            return Math.max(280, Math.floor(rimCoord - effectiveGap - 16));
        return Math.max(280, scrH - 24);
    }

    function applySavedPopupSize() {
        const it = root.actualPopupItem;
        if (!it || !("overrideWidth" in it) || root.resizing)
            return;
        const saved = (root.splitKey !== "") ? Config.popupSizeFor(root.splitKey) : null;
        if (!saved) {
            it.overrideWidth = 0;
            it.overrideHeight = 0;
            return;
        }
        const minW = ("minPopupWidth" in it) ? Number(it.minPopupWidth) : 300;
        const minH = ("minPopupHeight" in it) ? Number(it.minPopupHeight) : 280;
        it.overrideWidth = Math.max(minW, Math.min(root.maxPopupW, saved.w));
        it.overrideHeight = Math.max(minH, Math.min(root.maxPopupH, saved.h));
    }

    onActualPopupItemChanged: Qt.callLater(applySavedPopupSize)
    onMaxPopupWChanged: if (open && !resizing) Qt.callLater(applySavedPopupSize)
    onMaxPopupHChanged: if (open && !resizing) Qt.callLater(applySavedPopupSize)

    Connections {
        target: Config
        function onPopupSizesChanged() {
            if (!root.resizing)
                root.applySavedPopupSize();
        }
    }

    readonly property real pw: popupItem ? Math.max(80, popupItem.width) : 0
    readonly property real ph: popupItem ? Math.max(60, popupItem.height) : 0
    // Decoupled from `alive`/`bulgeOut` so `syncFromPhysics()` updating `curGap`/`curAcross` NEVER forms a binding loop!
    readonly property bool ready: width > 1 && height > 1 && !!popupItem
        && (typeof popupItem.windows === "undefined" || popupItem.windows.length > 0) && pw > 1 && ph > 1
    readonly property bool animating: springRunning || glideRunning
    readonly property bool settled: open && !springRunning && !glideRunning

    readonly property real rimCoord: (hasCustomSnap && anchorSnapshot.rim >= 0)
        ? anchorSnapshot.rim
        : (rimCoordOverride >= 0
            ? rimCoordOverride
            : (dockView
                ? dockView.dockRimCoord
                : (edge === "bottom" ? height : (edge === "right" ? width : 0))))

    function sampleAnchorAlong() {
        if (anchorSnapshot && anchorSnapshot.valid && isFinite(anchorSnapshot.along) && anchorSnapshot.along > 0)
            return anchorSnapshot.along;
        if (alongCoordOverride >= 0 && isFinite(alongCoordOverride))
            return alongCoordOverride;
        if (dockView && anchorItem && anchorItem.visible && anchorItem.width >= 1 && anchorItem.height >= 1) {
            const p = dockView.liveAnchorPoint(anchorItem);
            const v = vertical ? p.y : p.x;
            if (isFinite(v) && v > 0)
                return v;
        }
        if (dockView) {
            const c = vertical ? (dockView.plateTop + dockView.plateH * 0.5) : (dockView.plateLeft + dockView.plateW * 0.5);
            if (isFinite(c) && c > 0)
                return c;
        }
        return vertical ? height * 0.5 : width * 0.5;
    }

    function latchAnchor() {
        latchedAnchorAlong = sampleAnchorAlong();
        latchedIconSpan = sampleIconSpan();
        latchedEdge = edge;
        latchedRim = rimCoord;
    }

    function smooth01(a, b, x) {
        return FluidPhysics.smooth01(a, b, x);
    }

    readonly property real restAnchorAlong: latchedAnchorAlong > 0 ? latchedAnchorAlong : sampleAnchorAlong()
    readonly property real desiredGap: (ready && Math.min(pw, ph) < 170) ? 16 : 18
    readonly property real effectiveGap: Math.max(desiredGap, edgeOffset)
    readonly property real outDir: (edge === "bottom" || edge === "right") ? -1 : 1

    readonly property real px: {
        if (!popupItem)
            return 0;
        if (!positionFromHost)
            return popupItem.x;
        if (edge === "left")
            return Math.min(width - pw - 12, Math.round(rimCoord + effectiveGap));
        if (edge === "right")
            return Math.max(12, Math.round(rimCoord - pw - effectiveGap));
        return Math.round(Math.max(12, Math.min(width - pw - 12, restAnchorAlong - pw * 0.5)));
    }
    readonly property real py: {
        if (!popupItem)
            return 0;
        if (!positionFromHost)
            return popupItem.y;
        if (edge === "top")
            return Math.min(height - ph - 12, Math.round(rimCoord + effectiveGap));
        if (edge === "bottom")
            return Math.max(12, Math.round(rimCoord - ph - effectiveGap));
        return Math.round(Math.max(12, Math.min(height - ph - 12, restAnchorAlong - ph * 0.5)));
    }

    readonly property real restCenterAlong: vertical ? (py + ph * 0.5) : (px + pw * 0.5)
    readonly property real restEdgeAcross: {
        if (edge === "top") return py;
        if (edge === "left") return px;
        if (edge === "right") return px + pw;
        return py + ph;
    }
    readonly property real restGap: ready ? Math.max(14, outDir * (restEdgeAcross - rimCoord)) : effectiveGap
    // Decoupled from `dispIconSpan`/`budSize` so `snapDisplayToTargets()` NEVER forms a binding loop on `targetAcross`!
    readonly property real targetAcross: ready ? (vertical ? pw : ph) : 32.0
    readonly property real targetAlong: ready ? (vertical ? ph : pw) : 32.0

    function snapDisplayToTargets() {
        dispAnchorAlong = restAnchorAlong;
        dispIconSpan = restIconSpan;
        dispCenterAlong = restCenterAlong;
        dispAcross = targetAcross;
        dispAlong = targetAlong;
        dispCornerRadius = cornerRadius;
        dispGap = restGap;
        vDispAnchor = 0;
        vDispIconSpan = 0;
        vDispCenter = 0;
        vDispAcross = 0;
        vDispAlong = 0;
        vDispCornerRadius = 0;
        vDispGap = 0;
        glideRunning = false;
    }

    function scheduleSync() {
        if (root._syncQueued)
            return;
        root._syncQueued = true;
        Qt.callLater(() => {
            root._syncQueued = false;
            if (root.open || root.springRunning || root._hasVisualMass)
                root.syncFromPhysics();
        });
    }

    function triggerGlideOrSnap() {
        if (!ready || !open)
            return;
        if (resizing) {
            snapDisplayToTargets();
            syncFromPhysics();
            return;
        }
        if (dispAnchorAlong <= 0 || dispCenterAlong <= 0 || dispAcross <= 40 || dispAlong <= 40 || dispCornerRadius <= 0 || dispGap <= 0 || sUnfold < 0.22) {
            snapDisplayToTargets();
            if (!springRunning)
                scheduleSync();
            return;
        }
        glideRunning = true;
        scheduleSync();
    }

    property real liveNeckR: 11.5
    property real liveKBody: 25.0
    property real liveKBar: 20.5

    function syncFromPhysics() {
        if (root._inSync)
            return;
        root._inSync = true;
        try {
            const st = root._phys;
            root.sEmerge = st.e;
            root.sUnfold = st.u;
            root.recoilAmp = st.rec;

            const anc = (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.restAnchorAlong;
            const iSpan = (root.dispIconSpan > 8 && isFinite(root.dispIconSpan)) ? root.dispIconSpan : root.restIconSpan;
            const ctr = (root.dispCenterAlong > 0 && isFinite(root.dispCenterAlong)) ? root.dispCenterAlong : root.restCenterAlong;
            const acr = (root.dispAcross > 40 && isFinite(root.dispAcross)) ? root.dispAcross : root.targetAcross;
            const aln = (root.dispAlong > 40 && isFinite(root.dispAlong)) ? root.dispAlong : root.targetAlong;
            const rad = (root.dispCornerRadius > 0 && isFinite(root.dispCornerRadius)) ? root.dispCornerRadius : root.cornerRadius;
            const gapT = (root.dispGap > 0 && isFinite(root.dispGap)) ? root.dispGap : root.restGap;
            const glideVel = root.glideRunning ? root.vDispCenter : 0.0;

            const wallHalf = Math.max(14.0, aln * 0.5 - rad * 0.52);
            const br = FluidPhysics.evalBridgeForIcon(st, iSpan, wallHalf, 1.0, root.open);
            root.liveNeckR = br.liveNeckR;
            root.liveKBody = br.liveKBody;
            root.liveKBar = br.liveKBar;

            const k = FluidPhysics.computeKinematics(st, root.open, br.budSize, anc, ctr, acr, aln, gapT, 1.0, Config.morphFeel, glideVel);
            root.curGap = k.curGap;
            root.curAcross = k.curAcross;
            root.curAlong = k.curAlong;
            root.curAlongC = k.curAlongC;
            root._hasVisualMass = (k.curGap + k.curAcross) > -2.0 || Math.abs(st.rec) > 0.03;
            // Invariant guard: when open and ready, never leave disp* stuck on a previous
            // component's dimensions (e.g. menu 236x213 -> widget 372x424).
            if (root.open && root.ready && !root.glideRunning) {
                const sizeMismatch = Math.abs(root.targetAlong - root.dispAlong) > 0.75
                    || Math.abs(root.targetAcross - root.dispAcross) > 0.75
                    || Math.abs(root.restCenterAlong - root.dispCenterAlong) > 0.75
                    || Math.abs(root.restGap - root.dispGap) > 0.75;
                if (sizeMismatch) {
                    if (root.sUnfold < 0.22 || root.dispAlong <= 40 || root.dispAcross <= 40)
                        root.snapDisplayToTargets();
                    else
                        root.glideRunning = true;
                }
            }
        } finally {
            root._inSync = false;
        }
    }

    readonly property real uProgress: {
        const c = Math.max(0.0, Math.min(1.0, sUnfold));
        return open ? c : FluidPhysics.closeShape(c);
    }

    readonly property real bodyW: Math.max(14, vertical ? curAcross : curAlong)
    readonly property real bodyH: Math.max(14, vertical ? curAlong : curAcross)
    readonly property real bodyEdgeAcross: rimCoord + outDir * curGap

    readonly property real bodyX: {
        if (edge === "left")
            return bodyEdgeAcross;
        if (edge === "right")
            return bodyEdgeAcross - bodyW;
        return curAlongC - bodyW * 0.5;
    }
    readonly property real bodyY: {
        if (edge === "top")
            return bodyEdgeAcross;
        if (edge === "bottom")
            return bodyEdgeAcross - bodyH;
        return curAlongC - bodyH * 0.5;
    }

    readonly property real cornerCurve: smooth01(0.06, 0.78, uProgress)
    readonly property real targetRadius: (dispCornerRadius > 0 && isFinite(dispCornerRadius)) ? dispCornerRadius : cornerRadius
    readonly property real minBodySide: Math.max(4, Math.min(bodyW, bodyH))
    readonly property real bodyRadius: Math.max(
        2,
        (minBodySide * 0.5) * (1 - cornerCurve) + Math.min(targetRadius, minBodySide * 0.5) * cornerCurve
    )

    readonly property real unifiedScale: {
        const over = Math.max(0.0, sUnfold - 1.0) * 0.32;
        return Math.min(1.045, 0.34 + 0.66 * smooth01(0.0, 1.0, uProgress) + over);
    }
    readonly property real contentReveal: open
        ? smooth01(0.12, 0.66, uProgress)
        : smooth01(0.14, 0.72, uProgress)
    readonly property real motionTension: {
        const st = root._phys;
        const sSpd = springRunning ? (Math.abs(st.ve) * 0.35 + Math.abs(st.vu) * 0.65) / 4.5 : 0.0;
        const gSpd = glideRunning ? Math.min(0.65, (Math.abs(vDispAnchor) + Math.abs(vDispCenter)) / 1800.0) : 0.0;
        return Math.min(1.0, Math.max(sSpd, gSpd));
    }
    readonly property real bodyCenterX: bodyX + bodyW * 0.5
    readonly property real bodyCenterY: bodyY + bodyH * 0.5

    readonly property int frameX: ready ? Math.max(0, Math.round(bodyX)) : 0
    readonly property int frameY: ready ? Math.max(0, Math.round(bodyY)) : 0
    readonly property int frameRight: ready ? Math.min(Math.round(width), Math.round(bodyX + bodyW)) : 0
    readonly property int frameBottom: ready ? Math.min(Math.round(height), Math.round(bodyY + bodyH)) : 0
    readonly property int frameW: Math.max(0, frameRight - frameX)
    readonly property int frameH: Math.max(0, frameBottom - frameY)
    readonly property int maskX: edge === "left" ? Math.max(frameX, Math.ceil(rimCoord)) : frameX
    readonly property int maskY: edge === "top" ? Math.max(frameY, Math.ceil(rimCoord)) : frameY
    readonly property int maskRight: edge === "right" ? Math.min(frameRight, Math.floor(rimCoord)) : frameRight
    readonly property int maskBottom: edge === "bottom" ? Math.min(frameBottom, Math.floor(rimCoord)) : frameBottom
    readonly property int maskW: Math.max(0, maskRight - maskX)
    readonly property int maskH: Math.max(0, maskBottom - maskY)

    readonly property rect visualBounds: (!ready || !open || maskW <= 0 || maskH <= 0)
        ? Qt.rect(0, 0, 0, 0)
        : Qt.rect(maskX, maskY, maskW, maskH)

    readonly property rect blurBounds: {
        if (!ready || bulgeOut <= 2.0 || frameW <= 0 || frameH <= 0)
            return Qt.rect(0, 0, 0, 0);
        const rim = Math.round(rimCoord);
        let x0 = frameX;
        let y0 = frameY;
        let x1 = frameRight;
        let y1 = frameBottom;
        // Include permanent liquid meniscus bridge inside KWin blur region seamlessly!
        const anc = Math.round((dispAnchorAlong > 0 && isFinite(dispAnchorAlong)) ? dispAnchorAlong : restAnchorAlong);
        const neckPad = Math.ceil(Math.max(12, liveNeckR + liveKBar * 0.50));
        if (edge === "bottom") { y1 = Math.min(rim, Math.max(y1, rim)); x0 = Math.min(x0, anc - neckPad); x1 = Math.max(x1, anc + neckPad); }
        else if (edge === "top") { y0 = Math.max(rim, Math.min(y0, rim)); x0 = Math.min(x0, anc - neckPad); x1 = Math.max(x1, anc + neckPad); }
        else if (edge === "right") { x1 = Math.min(rim, Math.max(x1, rim)); y0 = Math.min(y0, anc - neckPad); y1 = Math.max(y1, anc + neckPad); }
        else if (edge === "left") { x0 = Math.max(rim, Math.min(x0, rim)); y0 = Math.min(y0, anc - neckPad); y1 = Math.max(y1, anc + neckPad); }
        const bw = x1 - x0;
        const bh = y1 - y0;
        if (bw <= 0 || bh <= 0)
            return Qt.rect(0, 0, 0, 0);
        return Qt.rect(x0, y0, bw, bh);
    }
    readonly property bool blurActive: Theme.useBlur && ready && bulgeOut > 2.0 && blurBounds.width >= 12 && blurBounds.height >= 12
    readonly property int blurRadius: blurActive
        ? Math.max(4, Math.min(Math.round(bodyRadius), Math.floor(Math.min(blurBounds.width, blurBounds.height) * 0.5)))
        : 0

    function mixColor(a, b, k) {
        const clamped = Math.max(0, Math.min(1, k));
        return Qt.rgba(
            a.r + (b.r - a.r) * clamped,
            a.g + (b.g - a.g) * clamped,
            a.b + (b.b - a.b) * clamped,
            a.a + (b.a - a.a) * clamped
        );
    }

    readonly property color resolvedFillColor: mixColor(Theme.popoverTop, Theme.popoverBottom, 0.5)
    readonly property color resolvedBarFillColor: {
        if (edge === "bottom")
            return Theme.glassTop;
        if (edge === "top")
            return Theme.glassBottom;
        return mixColor(Theme.glassTop, Theme.glassBottom, 0.5);
    }
    readonly property real resolvedBarStart: (hasCustomSnap && anchorSnapshot.barSpan > 8)
        ? anchorSnapshot.barStart
        : ((rimCoordOverride >= 0 && barSpanOverride > 8)
            ? barStartOverride
            : (dockView ? (vertical ? dockView.plateTop : dockView.plateLeft) : 0))
    readonly property real resolvedBarSpan: (hasCustomSnap && anchorSnapshot.barSpan > 8)
        ? anchorSnapshot.barSpan
        : ((rimCoordOverride >= 0 && barSpanOverride > 8)
            ? barSpanOverride
            : (dockView ? (vertical ? dockView.plateH : dockView.plateW) : 300))
    readonly property real resolvedBarThickness: (hasCustomSnap && anchorSnapshot.barSpan > 8)
        ? (anchorSnapshot.barThickness > 0 ? anchorSnapshot.barThickness : 52)
        : ((rimCoordOverride >= 0 && barSpanOverride > 8)
            ? 52
            : (dockView ? dockView.plateHeight : 56))
    readonly property real resolvedBarRadius: (hasCustomSnap && anchorSnapshot.barSpan > 8)
        ? (anchorSnapshot.barRadius > 0 ? anchorSnapshot.barRadius : 26)
        : ((rimCoordOverride >= 0 && barSpanOverride > 8)
            ? barRadiusOverride
            : (dockView ? dockView.plateRadius : 24))

    anchors.fill: parent
    visible: alive

    function snapToClosed() {
        FluidPhysics.resetClosed(_phys);
        _hasVisualMass = false;
        snapDisplayToTargets();
        syncFromPhysics();
    }

    function startOpen() {
        const wasClosed = !alive || bulgeOut <= -1.5;
        latchAnchor();
        lastSplitKey = splitKey;
        if (wasClosed) {
            snapDisplayToTargets();
            _warmFrames = 2;
        }
        FluidPhysics.prepareOpen(_phys, wasClosed);
        syncFromPhysics();
        springRunning = true;
    }

    function handleTargetSwitch() {
        if (!open)
            return;
        const crossBar = latchedEdge !== ""
            && (latchedEdge !== edge || (latchedRim >= 0 && Math.abs(latchedRim - rimCoord) > 24));
        if (crossBar) {
            latchAnchor();
            snapDisplayToTargets();
            FluidPhysics.prepareOpen(_phys, true);
            _warmFrames = 2;
            syncFromPhysics();
            springRunning = true;
            return;
        }
        latchAnchor();
        triggerGlideOrSnap();
        if (sUnfold >= 0.25) {
            _phys.vSquash += 0.45;
            springRunning = true;
            switchFade.restart();
        }
    }

    function startClose() {
        latchAnchor();
        dispAnchorAlong = restAnchorAlong;
        dispIconSpan = restIconSpan;
        FluidPhysics.prepareClose(_phys);
        _warmFrames = 0;
        springRunning = true;
    }

    Timer {
        id: idleUnloadTimer
        interval: Math.max(100, root.idleUnloadMs)
        repeat: false
        onTriggered: {
            if (!root.open && !root.alive) {
                root.keepAlive = false;
            }
        }
    }

    onAliveChanged: {
        if (alive) {
            idleUnloadTimer.stop();
            keepAlive = true;
        } else if (!open && idleUnloadMs > 0) {
            idleUnloadTimer.restart();
        }
    }

    onOpenChanged: {
        if (open) {
            idleUnloadTimer.stop();
            keepAlive = true;
            startOpen();
        } else {
            startClose();
        }
    }

    property bool _targetSwitchQueued: false

    function scheduleTargetSwitch() {
        if (!open || _targetSwitchQueued)
            return;
        _targetSwitchQueued = true;
        Qt.callLater(() => {
            root._targetSwitchQueued = false;
            if (root.open)
                root.handleTargetSwitch();
        });
    }

    onSplitKeyChanged: {
        Qt.callLater(applySavedPopupSize);
        if (open && splitKey !== "" && splitKey !== lastSplitKey) {
            lastSplitKey = splitKey;
            scheduleTargetSwitch();
        }
    }

    onReadyChanged: {
        if (ready && (open || springRunning)) {
            latchAnchor();
            if (!open || sUnfold < 0.22 || dispAcross <= 40 || dispAlong <= 40) {
                snapDisplayToTargets();
                _warmFrames = Math.max(_warmFrames, 2);
            } else {
                glideRunning = true;
            }
            scheduleSync();
        }
    }

    onPopupItemChanged: {
        if (open) {
            Qt.callLater(() => {
                if (root.open && root.ready) {
                    if (Math.abs(root.targetAlong - root.dispAlong) > 0.5
                            || Math.abs(root.targetAcross - root.dispAcross) > 0.5
                            || Math.abs(root.restCenterAlong - root.dispCenterAlong) > 0.5
                            || Math.abs(root.restGap - root.dispGap) > 0.5) {
                        root.triggerGlideOrSnap();
                    }
                    root.scheduleSync();
                }
            });
        }
    }

    onContentComponentChanged: {
        if (open && contentComponent !== null) {
            root._warmFrames = Math.max(root._warmFrames, 2);
            Qt.callLater(() => {
                if (root.open && root.ready) {
                    root.triggerGlideOrSnap();
                    root.scheduleSync();
                }
            });
        }
    }

    onTargetAcrossChanged: if (open) triggerGlideOrSnap()
    onTargetAlongChanged: if (open) triggerGlideOrSnap()
    onRestCenterAlongChanged: if (open) triggerGlideOrSnap()
    onRestGapChanged: if (open) triggerGlideOrSnap()
    onCornerRadiusChanged: if (open) triggerGlideOrSnap()

    onAnchorSnapshotChanged: if (open) scheduleTargetSwitch()
    onAnchorItemChanged: if (open) scheduleTargetSwitch()
    onEdgeOverrideChanged: if (open) scheduleTargetSwitch()
    onAlongCoordOverrideChanged: if (open) scheduleTargetSwitch()
    onRimCoordOverrideChanged: if (open) scheduleTargetSwitch()

    Component.onCompleted: {
        if (open) {
            latchAnchor();
            snapToClosed();
            startOpen();
        }
    }

    FrameAnimation {
        id: springClock
        running: (root.springRunning || root.glideRunning) && root.ready
        onTriggered: {
            let rawDt = frameTime > 0 ? frameTime : (1 / 60);
            if (root._warmFrames > 0) {
                rawDt = Math.min(1 / 60, rawDt);
                root._warmFrames--;
            }
            const totalDt = Math.min(0.032, rawDt);

            if (root.glideRunning) {
                const p = FluidPhysics.presetParams(Config.morphFeel);
                const steps = 3;
                const dt = (totalDt * p.speed) / steps;
                let dA = root.dispAnchorAlong > 0 ? root.dispAnchorAlong : root.restAnchorAlong;
                let vA = root.vDispAnchor;
                let dIS = root.dispIconSpan > 8 ? root.dispIconSpan : root.restIconSpan;
                let vIS = root.vDispIconSpan;
                let dC = root.dispCenterAlong > 0 ? root.dispCenterAlong : root.restCenterAlong;
                let vC = root.vDispCenter;
                let dW = root.dispAcross > 0 ? root.dispAcross : root.targetAcross;
                let vW = root.vDispAcross;
                let dH = root.dispAlong > 0 ? root.dispAlong : root.targetAlong;
                let vH = root.vDispAlong;
                let dR = root.dispCornerRadius > 0 ? root.dispCornerRadius : root.cornerRadius;
                let vR = root.vDispCornerRadius;
                let dG = root.dispGap > 0 ? root.dispGap : root.restGap;
                let vG = root.vDispGap;
                const tAnc = root.restAnchorAlong;
                const tIS = root.restIconSpan;
                const tCtr = root.restCenterAlong;
                const tAcr = root.targetAcross;
                const tAln = root.targetAlong;
                const tRad = root.cornerRadius;
                const tGap = root.restGap;

                for (let i = 0; i < steps; i++) {
                    vA += ((tAnc - dA) * p.kGlideAnc - vA * p.dGlideAnc) * dt;
                    dA += vA * dt;
                    vIS += ((tIS - dIS) * p.kGlideSize - vIS * p.dGlideSize) * dt;
                    dIS += vIS * dt;
                    vC += ((tCtr - dC) * p.kGlideCtr - vC * p.dGlideCtr) * dt;
                    dC += vC * dt;
                    vW += ((tAcr - dW) * p.kGlideSize - vW * p.dGlideSize) * dt;
                    dW += vW * dt;
                    vH += ((tAln - dH) * p.kGlideSize - vH * p.dGlideSize) * dt;
                    dH += vH * dt;
                    vR += ((tRad - dR) * p.kGlideSize - vR * p.dGlideSize) * dt;
                    dR += vR * dt;
                    vG += ((tGap - dG) * p.kGlideSize - vG * p.dGlideSize) * dt;
                    dG += vG * dt;
                }

                const doneGlide = Math.abs(tAnc - dA) < 0.35 && Math.abs(vA) < 3.0
                    && Math.abs(tIS - dIS) < 0.35 && Math.abs(vIS) < 3.0
                    && Math.abs(tCtr - dC) < 0.35 && Math.abs(vC) < 3.0
                    && Math.abs(tAcr - dW) < 0.35 && Math.abs(vW) < 3.0
                    && Math.abs(tAln - dH) < 0.35 && Math.abs(vH) < 3.0
                    && Math.abs(tRad - dR) < 0.35 && Math.abs(vR) < 3.0
                    && Math.abs(tGap - dG) < 0.35 && Math.abs(vG) < 3.0;
                if (doneGlide) {
                    root.snapDisplayToTargets();
                } else {
                    root.dispAnchorAlong = dA; root.vDispAnchor = vA;
                    root.dispIconSpan = dIS; root.vDispIconSpan = vIS;
                    root.dispCenterAlong = dC; root.vDispCenter = vC;
                    root.dispAcross = dW; root.vDispAcross = vW;
                    root.dispAlong = dH; root.vDispAlong = vH;
                    root.dispCornerRadius = dR; root.vDispCornerRadius = vR;
                    root.dispGap = dG; root.vDispGap = vG;
                }
            }

            if (root.springRunning) {
                const done = FluidPhysics.stepSpring(root._phys, root.open, totalDt, 1.0, Config.morphFeel);
                if (done)
                    root.springRunning = false;
            }

            root.syncFromPhysics();
        }
    }

    LiquidGooeySurface {
        id: gooSurface
        anchors.fill: parent
        z: 1
        visible: root.ready && root.alive
        active: root.ready && root.alive
        animating: root.animating
        hasContent: true

        edge: root.edge
        rimCoord: root.rimCoord
        barStart: root.resolvedBarStart
        barSpan: root.resolvedBarSpan
        barThickness: root.resolvedBarThickness
        barRadius: root.resolvedBarRadius
        anchorAlong: (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.restAnchorAlong
        anchorSpan: root.activeIconSpan
        bridgeK: root.liveKBody
        barFilletK: root.liveKBar
        neckRadius: root.liveNeckR
        recoilAmp: root.recoilAmp
        recoilSigma: 22.0
        panelTeardrop: 0.0

        bodyX: root.bodyX
        bodyY: root.bodyY
        bodyW: root.bodyW
        bodyH: root.bodyH
        bodyRadius: root.bodyRadius

        contentWidth: root.pw
        contentHeight: root.ph
        contentScale: root.unifiedScale
        contentCenterX: root.bodyCenterX
        contentCenterY: root.bodyCenterY
        lobeRecess: 6.0 * (1.0 - root.bulgeMix)
        motionTension: root.motionTension
        contentOpacity: root.contentReveal

        fillColor: root.resolvedFillColor
        barFillColor: root.resolvedBarFillColor
        borderColor: Theme.popoverBorder
        shadowColor: root.lightMode ? Qt.rgba(0, 0, 0, 0.17) : Qt.rgba(0, 0, 0, 0.50)
        shadowOpacity: root.bulgeMix
        shadowEnabled: true

        NumberAnimation {
            id: switchFade
            target: contentLoader
            property: "opacity"
            from: 0.42
            to: 1.0
            duration: 160
            easing.type: Easing.OutCubic
        }

        Loader {
            id: contentLoader
            active: root.alive || root.keepAlive || root.prewarm
            visible: root.alive
            enabled: root.open
            sourceComponent: root.contentComponent
            x: (root.positionFromHost || !item) ? 0 : -root.px
            y: (root.positionFromHost || !item) ? 0 : -root.py
        }
    }

    PopupResizeOverlay {
        id: resizeOverlay
        z: 20
        active: root.open && root.popupResizable && !root.springRunning && root.sUnfold > 0.85
        panelX: root.bodyX
        panelY: root.bodyY
        panelW: root.bodyW
        panelH: root.bodyH
        panelRadius: root.bodyRadius
        barEdge: root.edge
        anchorAlong: (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.restAnchorAlong
        minWidth: (root.actualPopupItem && ("minPopupWidth" in root.actualPopupItem)) ? root.actualPopupItem.minPopupWidth : 300
        minHeight: (root.actualPopupItem && ("minPopupHeight" in root.actualPopupItem)) ? root.actualPopupItem.minPopupHeight : 280
        maxWidth: root.maxPopupW
        maxHeight: root.maxPopupH
        hasCustomSize: {
            Config.popupSizes;
            return root.splitKey !== "" && Config.popupSizeFor(root.splitKey) !== null;
        }
        accentColor: Theme.accent

        onResizeUpdated: (nw, nh) => {
            if (!root.actualPopupItem)
                return;
            root.actualPopupItem.overrideWidth = nw;
            root.actualPopupItem.overrideHeight = nh;
            root.snapDisplayToTargets();
            root.syncFromPhysics();
        }
        onResizeCommitted: (fw, fh) => {
            if (root.splitKey !== "")
                Config.setPopupSize(root.splitKey, fw, fh);
        }
        onResizeReset: {
            if (root.splitKey !== "") {
                Config.resetPopupSize(root.splitKey);
                if (root.actualPopupItem) {
                    root.actualPopupItem.overrideWidth = 0;
                    root.actualPopupItem.overrideHeight = 0;
                }
                Config.toast("已恢复面板默认大小");
            }
        }
    }
}
