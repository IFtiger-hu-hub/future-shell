import QtQuick
import "../theme"
import "../services"
import "../../shared"
import "../../shared/FluidPhysics.js" as FluidPhysics

// Permanently-Bridged Viscous Fluid Mitosis & Coalescence Host (MD3 Tray):
//   - Permanent C2 U-cove liquid meniscus bridge whose waist (rNeck) and cove fillets (kBar, kBody)
//     scale proportionally with the source tray icon's own width (anchorIconSpan)!
//   - Three selectable presets in Settings ("smooth" 舒缓Q弹, "honey" 慢流凝脂, "bouncy" 灵动果冻).
Item {
    id: root

    default property alias content: innerHolder.data

    property bool open: false
    property string popupKey: ""
    property bool resizable: false
    property real panelWidth: 360
    property real panelHeight: 400
    property int cornerRadius: ThemeState.sc(32)
    property int edgeOffset: ThemeState.sc(18)

    property string anchorEdge: ThemeState.popupAnchorEdge !== "" ? ThemeState.popupAnchorEdge : ThemeState.edgeFor(ThemeState.activeScreenName)
    property real anchorRim: ThemeState.popupAnchorRim
    property real anchorAlong: ThemeState.popupAnchorAlong
    property real anchorIconSpan: ThemeState.popupIconSpan
    property real barStart: ThemeState.popupBarStart
    property real barSpan: ThemeState.popupBarSpan
    property real barRadius: ThemeState.popupBarRadius
    property real barThickness: ThemeState.sc(52)

    property color plateColor: ThemeState.popupBg
    property color barPlateColor: ThemeState.plateBg
    property color borderColor: ThemeState.glassBorder

    readonly property real scUnit: Math.max(0.75, ThemeState.uiScale)

    property var _phys: FluidPhysics.createState()
    property real sEmerge: 0.0
    property real sUnfold: 0.0
    property real recoilAmp: 0.0

    property real latchedAnchorAlong: -1
    property real latchedIconSpan: -1
    property real latchedRim: -1
    property string latchedEdge: ""
    property real latchedBarStart: 0
    property real latchedBarSpan: 0
    property real latchedBarRadius: 26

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

    readonly property real resolvedIconSpan: (latchedIconSpan > 8 && isFinite(latchedIconSpan))
        ? latchedIconSpan
        : (anchorIconSpan > 8 ? anchorIconSpan : ThemeState.sc(38))
    readonly property real activeIconSpan: (dispIconSpan > 8 && isFinite(dispIconSpan)) ? dispIconSpan : resolvedIconSpan

    property real curGap: -35.0
    property real curAlongC: 200
    property real curAcross: 32.0
    property real curAlong: 32.0
    property bool _hasVisualMass: false
    property int _warmFrames: 0
    property bool springRunning: false
    property bool _inKinematics: false
    property bool _pendingKinematics: false
    property bool _kinematicsQueued: false

    readonly property real bulgeOut: curGap + curAcross
    readonly property bool alive: open || springRunning || _hasVisualMass
    readonly property string edge: latchedEdge !== "" ? latchedEdge : (anchorEdge !== "" ? anchorEdge : "right")
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool resizing: resizeOverlay.resizing
    property real liveOverrideW: 0
    property real liveOverrideH: 0

    readonly property real minPopupW: ThemeState.sc(300)
    readonly property real minPopupH: ThemeState.sc(240)
    readonly property real maxPopupW: {
        const scrW = Math.max(400, width);
        const gap = Math.max(ThemeState.sc(18), edgeOffset);
        if (edge === "left")
            return Math.max(minPopupW, Math.floor(scrW - rimCoord - gap - 16));
        if (edge === "right")
            return Math.max(minPopupW, Math.floor(rimCoord - gap - 16));
        return Math.max(minPopupW, scrW - 24);
    }
    readonly property real maxPopupH: {
        const scrH = Math.max(360, height);
        const gap = Math.max(ThemeState.sc(18), edgeOffset);
        if (edge === "top")
            return Math.max(minPopupH, Math.floor(scrH - rimCoord - gap - 16));
        if (edge === "bottom")
            return Math.max(minPopupH, Math.floor(rimCoord - gap - 16));
        return Math.max(minPopupH, scrH - 24);
    }
    readonly property var savedSize: {
        ThemeState.popupSizes;
        return (resizable && popupKey !== "") ? ThemeState.popupSizeFor(popupKey) : null;
    }
    readonly property real effectivePanelW: (resizing && liveOverrideW > 0)
        ? liveOverrideW
        : (savedSize ? Math.max(minPopupW, Math.min(maxPopupW, savedSize.w)) : panelWidth)
    readonly property real effectivePanelH: (resizing && liveOverrideH > 0)
        ? liveOverrideH
        : (savedSize ? Math.max(minPopupH, Math.min(maxPopupH, savedSize.h)) : panelHeight)

    readonly property real pw: Math.max(80, effectivePanelW)
    readonly property real ph: Math.max(60, effectivePanelH)
    readonly property bool ready: width > 1 && height > 1
    readonly property bool animating: springRunning || glideRunning
    readonly property bool settled: open && !springRunning && !glideRunning

    function defaultRimForEdge(e) {
        const d = ThemeState.sc(52);
        if (e === "top" || e === "left")
            return d;
        if (e === "bottom")
            return height - d;
        return width - d;
    }

    function latchAnchor() {
        const e = anchorEdge !== "" ? anchorEdge : ThemeState.edgeFor(ThemeState.activeScreenName);
        latchedEdge = e;
        if (anchorRim >= 0 && isFinite(anchorRim))
            latchedRim = anchorRim;
        else if (width > 1 && height > 1)
            latchedRim = defaultRimForEdge(e);
        else
            latchedRim = -1;

        if (anchorAlong >= 0 && isFinite(anchorAlong))
            latchedAnchorAlong = anchorAlong;
        else if (width > 1 && height > 1)
            latchedAnchorAlong = (e === "left" || e === "right") ? height * 0.5 : width * 0.5;
        else
            latchedAnchorAlong = -1;

        latchedIconSpan = (anchorIconSpan > 8 && isFinite(anchorIconSpan)) ? anchorIconSpan : ThemeState.sc(38);
        latchedBarSpan = (barSpan > 0 && isFinite(barSpan)) ? barSpan : (vertical ? Math.max(200, height * 0.55) : Math.max(200, width * 0.55));
        latchedBarStart = isFinite(barStart) && barSpan > 0 ? barStart : Math.max(0, latchedAnchorAlong - latchedBarSpan * 0.5);
        latchedBarRadius = barRadius > 0 ? barRadius : ThemeState.sc(22);
    }

    function smooth01(a, b, x) {
        return FluidPhysics.smooth01(a, b, x);
    }

    readonly property real rimCoord: (latchedRim >= 0 && isFinite(latchedRim)) ? latchedRim : defaultRimForEdge(edge)
    readonly property real resolvedAnchorAlong: (latchedAnchorAlong > 0 && isFinite(latchedAnchorAlong))
        ? latchedAnchorAlong
        : (vertical ? height * 0.5 : width * 0.5)
    readonly property real outDir: (edge === "bottom" || edge === "right") ? -1 : 1
    readonly property real desiredGap: Math.min(pw, ph) < ThemeState.sc(170) ? ThemeState.sc(16) : ThemeState.sc(18)
    readonly property real effectiveGap: Math.max(desiredGap, edgeOffset)

    readonly property real px: {
        const m = ThemeState.sc(12);
        if (edge === "left")
            return Math.min(width - pw - m, Math.round(rimCoord + effectiveGap));
        if (edge === "right")
            return Math.max(m, Math.round(rimCoord - pw - effectiveGap));
        return Math.round(Math.max(m, Math.min(width - pw - m, resolvedAnchorAlong - pw * 0.5)));
    }
    readonly property real py: {
        const m = ThemeState.sc(12);
        if (edge === "top")
            return Math.min(height - ph - m, Math.round(rimCoord + effectiveGap));
        if (edge === "bottom")
            return Math.max(m, Math.round(rimCoord - ph - effectiveGap));
        return Math.round(Math.max(m, Math.min(height - ph - m, resolvedAnchorAlong - ph * 0.5)));
    }

    readonly property real restCenterAlong: vertical ? (py + ph * 0.5) : (px + pw * 0.5)
    readonly property real restEdgeAcross: {
        if (edge === "top") return py;
        if (edge === "left") return px;
        if (edge === "right") return px + pw;
        return py + ph;
    }
    readonly property real restGap: Math.max(ThemeState.sc(14), outDir * (restEdgeAcross - rimCoord))
    readonly property real targetAcross: vertical ? pw : ph
    readonly property real targetAlong: vertical ? ph : pw

    function snapDisplayToTargets() {
        dispAnchorAlong = resolvedAnchorAlong;
        dispIconSpan = resolvedIconSpan;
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

    function scheduleKinematics() {
        if (root._kinematicsQueued)
            return;
        root._kinematicsQueued = true;
        Qt.callLater(() => {
            root._kinematicsQueued = false;
            if (root.open || root.springRunning)
                root.syncFromPhysics();
        });
    }

    function triggerGlideOrSnap() {
        if (resizing) {
            snapDisplayToTargets();
            syncFromPhysics();
            return;
        }
        if (!ready || !open || dispAnchorAlong <= 0 || dispCenterAlong <= 0 || dispAcross <= 0 || dispAlong <= 0 || dispCornerRadius <= 0 || dispGap <= 0 || sUnfold < 0.22) {
            snapDisplayToTargets();
            if (!springRunning)
                scheduleKinematics();
            return;
        }
        glideRunning = true;
    }

    property real liveNeckR: ThemeState.sc(11.5)
    property real liveKBody: ThemeState.sc(25.0)
    property real liveKBar: ThemeState.sc(20.5)

    function syncFromPhysics() {
        if (root._inKinematics) {
            root._pendingKinematics = true;
            return;
        }
        root._inKinematics = true;
        try {
            const st = root._phys;
            root.sEmerge = st.e;
            root.sUnfold = st.u;
            root.recoilAmp = st.rec;

            const anc = (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.resolvedAnchorAlong;
            const iSpan = (root.dispIconSpan > 8 && isFinite(root.dispIconSpan)) ? root.dispIconSpan : root.resolvedIconSpan;
            const ctr = (root.dispCenterAlong > 0 && isFinite(root.dispCenterAlong)) ? root.dispCenterAlong : root.restCenterAlong;
            const acr = (root.dispAcross > 0 && isFinite(root.dispAcross)) ? root.dispAcross : root.targetAcross;
            const aln = (root.dispAlong > 0 && isFinite(root.dispAlong)) ? root.dispAlong : root.targetAlong;
            const rad = (root.dispCornerRadius > 0 && isFinite(root.dispCornerRadius)) ? root.dispCornerRadius : root.cornerRadius;
            const gapT = (root.dispGap > 0 && isFinite(root.dispGap)) ? root.dispGap : root.restGap;
            const glideVel = root.glideRunning ? root.vDispCenter : 0.0;

            const wallHalf = Math.max(ThemeState.sc(14), aln * 0.5 - rad * 0.52);
            const br = FluidPhysics.evalBridgeForIcon(st, iSpan, wallHalf, root.scUnit, root.open);
            root.liveNeckR = br.liveNeckR;
            root.liveKBody = br.liveKBody;
            root.liveKBar = br.liveKBar;

            const k = FluidPhysics.computeKinematics(st, root.open, br.budSize, anc, ctr, acr, aln, gapT, root.scUnit, ThemeState.morphFeel, glideVel);
            root.curGap = k.curGap;
            root.curAcross = k.curAcross;
            root.curAlong = k.curAlong;
            root.curAlongC = k.curAlongC;
            root._hasVisualMass = (k.curGap + k.curAcross) > -2.0 || Math.abs(st.rec) > 0.03;
        } finally {
            root._inKinematics = false;
            if (root._pendingKinematics) {
                root._pendingKinematics = false;
                Qt.callLater(() => {
                    if (root.open || root.springRunning)
                        root.syncFromPhysics();
                });
            }
        }
    }

    readonly property real bodyW: Math.max(ThemeState.sc(14), vertical ? curAcross : curAlong)
    readonly property real bodyH: Math.max(ThemeState.sc(14), vertical ? curAlong : curAcross)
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

    readonly property real uProgress: {
        const c = Math.max(0.0, Math.min(1.0, sUnfold));
        return open ? c : FluidPhysics.closeShape(c);
    }
    readonly property real cornerCurve: smooth01(0.06, 0.78, uProgress)
    readonly property real bulgeMix: Math.max(0, Math.min(1, (bulgeOut + 2.0) / Math.max(16.0, ThemeState.sc(26))))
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
        const anc = Math.round((dispAnchorAlong > 0 && isFinite(dispAnchorAlong)) ? dispAnchorAlong : resolvedAnchorAlong);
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
    readonly property bool blurActive: ThemeState.useBlur && ready && bulgeOut > 2.0 && blurBounds.width >= 12 && blurBounds.height >= 12
    readonly property int blurRadius: blurActive
        ? Math.max(0, Math.min(Math.round(bodyRadius), Math.floor(Math.min(blurBounds.width, blurBounds.height) * 0.5)))
        : 0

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
                const p = FluidPhysics.presetParams(ThemeState.morphFeel);
                const steps = 3;
                const dt = (totalDt * p.speed) / steps;
                let dA = root.dispAnchorAlong > 0 ? root.dispAnchorAlong : root.resolvedAnchorAlong;
                let vA = root.vDispAnchor;
                let dIS = root.dispIconSpan > 8 ? root.dispIconSpan : root.resolvedIconSpan;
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
                const tAnc = root.resolvedAnchorAlong;
                const tIS = root.resolvedIconSpan;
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
                const done = FluidPhysics.stepSpring(root._phys, root.open, totalDt, root.scUnit, ThemeState.morphFeel);
                if (done)
                    root.springRunning = false;
            }

            root.syncFromPhysics();
        }
    }

    function snapToClosed() {
        FluidPhysics.resetClosed(_phys);
        _hasVisualMass = false;
        snapDisplayToTargets();
        syncFromPhysics();
    }

    property bool _hadFocus: false
    property bool _graceExpired: false

    Timer {
        id: openGraceTimer
        interval: 420
        repeat: false
        onTriggered: root._graceExpired = true
    }

    Connections {
        target: SystemServices
        function onExternalWindowActivated() {
            if (root.open && root._graceExpired && !root.animating
                    && SystemServices.hasAnyActiveWindow()
                    && !ThemeState.barHovered && (Date.now() - ThemeState.lastSwitchMs) > 450)
                ThemeState.closePopups();
        }
    }

    function restoreFocus() {
        innerHolder.forceActiveFocus();
    }

    function resetSwitchGrace() {
        _hadFocus = false;
        _graceExpired = false;
        openGraceTimer.restart();
    }

    function startOpen() {
        const wasClosed = !alive || bulgeOut <= -1.5;
        latchAnchor();
        if (wasClosed) {
            snapDisplayToTargets();
            _warmFrames = 2;
        }
        FluidPhysics.prepareOpen(_phys, wasClosed);
        _hadFocus = false;
        _graceExpired = false;
        openGraceTimer.restart();
        syncFromPhysics();
        springRunning = true;
    }

    function startClose() {
        if (anchorAlong >= 0 && isFinite(anchorAlong)) {
            latchedAnchorAlong = anchorAlong;
            dispAnchorAlong = anchorAlong;
        }
        if (anchorIconSpan > 8 && isFinite(anchorIconSpan)) {
            latchedIconSpan = anchorIconSpan;
            dispIconSpan = anchorIconSpan;
        }
        if (anchorRim >= 0 && isFinite(anchorRim))
            latchedRim = anchorRim;
        FluidPhysics.prepareClose(_phys);
        _warmFrames = 0;
        springRunning = true;
    }

    onOpenChanged: {
        if (open)
            startOpen();
        else
            startClose();
    }

    onReadyChanged: {
        if (ready && open) {
            if (latchedRim < 0 || latchedAnchorAlong <= 0)
                latchAnchor();
            if (dispAnchorAlong <= 0)
                snapDisplayToTargets();
            syncFromPhysics();
        }
    }

    onTargetAcrossChanged: if (open) triggerGlideOrSnap()
    onTargetAlongChanged: if (open) triggerGlideOrSnap()
    onRestCenterAlongChanged: if (open) triggerGlideOrSnap()
    onRestGapChanged: if (open) triggerGlideOrSnap()
    onCornerRadiusChanged: if (open) triggerGlideOrSnap()

    onAnchorRimChanged: if (open && anchorRim >= 0 && isFinite(anchorRim)) {
        latchedRim = anchorRim;
        triggerGlideOrSnap();
    }
    onAnchorIconSpanChanged: if (open && anchorIconSpan > 8 && isFinite(anchorIconSpan)) {
        latchedIconSpan = anchorIconSpan;
        triggerGlideOrSnap();
    }
    onAnchorAlongChanged: if (open && anchorAlong >= 0 && isFinite(anchorAlong)) {
        const prevAnc = dispAnchorAlong;
        latchedAnchorAlong = anchorAlong;
        triggerGlideOrSnap();
        if (prevAnc > 0 && Math.abs(anchorAlong - prevAnc) > 12) {
            _phys.vSquash += 0.45;
            springRunning = true;
        }
    }
    onAnchorEdgeChanged: if (open && anchorEdge !== "") {
        latchedEdge = anchorEdge;
        snapDisplayToTargets();
        syncFromPhysics();
    }
    onBarSpanChanged: if (open && barSpan > 0 && isFinite(barSpan)) latchedBarSpan = barSpan
    onBarStartChanged: if (open && barSpan > 0 && isFinite(barStart)) latchedBarStart = barStart
    onBarRadiusChanged: if (open && barRadius > 0 && isFinite(barRadius)) latchedBarRadius = barRadius

    Component.onCompleted: {
        if (open) {
            latchAnchor();
            snapToClosed();
            startOpen();
        }
    }

    LiquidGooeySurface {
        id: gooSurface
        anchors.fill: parent
        visible: root.ready && root.alive
        active: root.ready && root.alive
        animating: root.animating
        hasContent: true

        edge: root.edge
        rimCoord: root.rimCoord
        barStart: root.latchedBarStart
        barSpan: root.latchedBarSpan
        barThickness: root.barThickness
        barRadius: root.latchedBarRadius
        anchorAlong: (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.resolvedAnchorAlong
        anchorSpan: root.activeIconSpan
        lobeRecess: 6.0 * (1.0 - root.bulgeMix)
        motionTension: root.motionTension
        bridgeK: root.liveKBody
        barFilletK: root.liveKBar
        neckRadius: root.liveNeckR
        recoilAmp: root.recoilAmp
        recoilSigma: ThemeState.sc(22)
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
        contentOpacity: root.contentReveal

        fillColor: root.plateColor
        barFillColor: root.barPlateColor
        borderColor: root.borderColor
        shadowColor: ThemeState.shadowColor
        shadowOpacity: root.bulgeMix
        shadowEnabled: true

        MouseArea {
            anchors.fill: parent
            enabled: root.open
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => mouse.accepted = true
        }

        FocusScope {
            id: innerHolder
            anchors.fill: parent
            focus: root.open
            onActiveFocusChanged: {
                if (activeFocus)
                    root._hadFocus = true;
                else if (root.open && root._hadFocus && root._graceExpired && !root.animating && !root.resizing
                        && !ThemeState.barHovered && (Date.now() - ThemeState.lastSwitchMs) > 450)
                    ThemeState.closePopups();
            }
        }
    }

    PopupResizeOverlay {
        id: resizeOverlay
        z: 20
        active: root.open && root.resizable && !root.springRunning && root.sUnfold > 0.85
        panelX: root.bodyX
        panelY: root.bodyY
        panelW: root.bodyW
        panelH: root.bodyH
        panelRadius: root.bodyRadius
        barEdge: root.edge
        anchorAlong: (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.resolvedAnchorAlong
        minWidth: root.minPopupW
        minHeight: root.minPopupH
        maxWidth: root.maxPopupW
        maxHeight: root.maxPopupH
        hasCustomSize: root.savedSize !== null
        accentColor: ThemeState.m3primary

        onResizeStarted: {
            root.liveOverrideW = root.pw;
            root.liveOverrideH = root.ph;
        }
        onResizeUpdated: (nw, nh) => {
            root.liveOverrideW = nw;
            root.liveOverrideH = nh;
            root.snapDisplayToTargets();
            root.syncFromPhysics();
        }
        onResizeCommitted: (fw, fh) => {
            if (root.popupKey !== "")
                ThemeState.setPopupSize(root.popupKey, fw, fh);
            root.liveOverrideW = 0;
            root.liveOverrideH = 0;
        }
        onResizeReset: {
            if (root.popupKey !== "") {
                ThemeState.resetPopupSize(root.popupKey);
                root.liveOverrideW = 0;
                root.liveOverrideH = 0;
            }
        }
    }
}
