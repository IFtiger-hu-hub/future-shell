import QtQuick
import "../theme"
import "../services"
import "../../shared"
import "../../shared/FluidPhysics.js" as FluidPhysics

// True Fluid Mitosis (Pinch-Off) & Coalescence Host (MD3 Tray):
//   Open : Coupled droplet emergence & volumetric blossom -> stretched catenoid neck thins to filament ->
//          Rayleigh-Plateau midpoint pinch-off -> TrayBar Ricker ripple + card teardrop snap-back & Q-jelly bounce ->
//          clean, 100% detached floating card at rest!
//   Glide: Floating liquid island morphs & stretches elastically with velocity across tray icons.
//   Close: Centripetal condensation onto live source icon + sympathetic capillary reach ->
//          tips kiss & open C2 liquid funnel -> smooth slurp into TrayBar + damped absorption ripple!
Item {
    id: root

    default property alias content: innerHolder.data

    property bool open: false
    property real panelWidth: 360
    property real panelHeight: 400
    property int cornerRadius: ThemeState.sc(32)
    property int edgeOffset: ThemeState.sc(18)

    property string anchorEdge: ThemeState.popupAnchorEdge !== "" ? ThemeState.popupAnchorEdge : ThemeState.edgeFor(ThemeState.activeScreenName)
    property real anchorRim: ThemeState.popupAnchorRim
    property real anchorAlong: ThemeState.popupAnchorAlong
    property real barStart: ThemeState.popupBarStart
    property real barSpan: ThemeState.popupBarSpan
    property real barRadius: ThemeState.popupBarRadius
    property real barThickness: ThemeState.sc(52)

    property color plateColor: ThemeState.popupBg
    property color barPlateColor: ThemeState.plateBg
    property color borderColor: ThemeState.glassBorder

    readonly property real scUnit: Math.max(0.75, ThemeState.uiScale)
    readonly property real budSize: ThemeState.sc(30)
    readonly property real closedGap: -(budSize + ThemeState.sc(3.0))

    property var _phys: FluidPhysics.createState()
    property real sEmerge: 0.0
    property real sUnfold: 0.0
    property real sBridge: -5.0
    property real recoilAmp: 0.0
    property real panelTeardrop: 0.0

    property real curGap: closedGap
    property real curAlongC: 200
    property real curAcross: budSize
    property real curAlong: budSize
    property int _warmFrames: 0
    property bool springRunning: false
    property bool _inKinematics: false
    property bool _pendingKinematics: false
    property bool _kinematicsQueued: false

    property real latchedAnchorAlong: -1
    property real latchedRim: -1
    property string latchedEdge: ""
    property real latchedBarStart: 0
    property real latchedBarSpan: 0
    property real latchedBarRadius: 26

    property real dispAnchorAlong: -1
    property real vDispAnchor: 0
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

    readonly property real bulgeOut: curGap + curAcross
    readonly property bool alive: open || springRunning || bulgeOut > -2.0
        || Math.abs(recoilAmp) > 0.03 || Math.abs(panelTeardrop) > 0.03
    readonly property string edge: latchedEdge !== "" ? latchedEdge : (anchorEdge !== "" ? anchorEdge : "right")
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property real pw: Math.max(80, panelWidth)
    readonly property real ph: Math.max(60, panelHeight)
    readonly property bool ready: alive && width > 1 && height > 1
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
        dispCenterAlong = restCenterAlong;
        dispAcross = targetAcross;
        dispAlong = targetAlong;
        dispCornerRadius = cornerRadius;
        dispGap = restGap;
        vDispAnchor = 0;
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
        if (!ready || !open || dispAnchorAlong <= 0 || dispCenterAlong <= 0 || dispAcross <= 0 || dispAlong <= 0 || dispCornerRadius <= 0 || dispGap <= 0 || sUnfold < 0.22) {
            snapDisplayToTargets();
            if (!springRunning)
                scheduleKinematics();
            return;
        }
        glideRunning = true;
    }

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
            root.sBridge = st.bridge;
            root.recoilAmp = st.rec;
            root.panelTeardrop = st.tear;

            const anc = (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.resolvedAnchorAlong;
            const ctr = (root.dispCenterAlong > 0 && isFinite(root.dispCenterAlong)) ? root.dispCenterAlong : root.restCenterAlong;
            const acr = (root.dispAcross > 0 && isFinite(root.dispAcross)) ? root.dispAcross : root.targetAcross;
            const aln = (root.dispAlong > 0 && isFinite(root.dispAlong)) ? root.dispAlong : root.targetAlong;
            const gapT = (root.dispGap > 0 && isFinite(root.dispGap)) ? root.dispGap : root.restGap;
            const glideVel = root.glideRunning ? root.vDispCenter : 0.0;

            const k = FluidPhysics.computeKinematics(st, root.open, root.budSize, anc, ctr, acr, aln, gapT, root.scUnit, glideVel);
            root.curGap = k.curGap;
            root.curAcross = k.curAcross;
            root.curAlong = k.curAlong;
            root.curAlongC = k.curAlongC;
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

    readonly property real maxWallHalf: Math.max(ThemeState.sc(14), targetAlong * 0.5 - cornerRadius * 0.55)
    readonly property real baseNeckR: ThemeState.activePopup === "quicksettings" ? ThemeState.sc(13.2) : ThemeState.sc(11.8)
    readonly property real restNeckR: Math.min(baseNeckR, maxWallHalf * 0.36)
    readonly property real liveKBody: Math.min(ThemeState.sc(28.0), maxWallHalf * 0.74)
    readonly property real liveKBar: Math.min(ThemeState.sc(22.5), liveKBody * 0.82)
    readonly property real liveNeckR: FluidPhysics.evalNeckRadius(_phys, restNeckR)

    readonly property real bodyW: Math.max(ThemeState.sc(16), vertical ? curAcross : curAlong)
    readonly property real bodyH: Math.max(ThemeState.sc(16), vertical ? curAlong : curAcross)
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
        const over = Math.max(0.0, sUnfold - 1.0) * 0.34;
        return Math.min(1.045, 0.32 + 0.68 * smooth01(0.0, 1.0, uProgress) + over);
    }
    readonly property real contentReveal: open
        ? smooth01(0.12, 0.68, uProgress)
        : smooth01(0.14, 0.74, uProgress)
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
        if (sBridge > -1.5) {
            const anc = Math.round((dispAnchorAlong > 0 && isFinite(dispAnchorAlong)) ? dispAnchorAlong : resolvedAnchorAlong);
            const neckPad = Math.ceil(Math.max(12, liveNeckR + liveKBar * 0.55));
            if (edge === "bottom") { y1 = Math.max(y1, rim); x0 = Math.min(x0, anc - neckPad); x1 = Math.max(x1, anc + neckPad); }
            else if (edge === "top") { y0 = Math.min(y0, rim); x0 = Math.min(x0, anc - neckPad); x1 = Math.max(x1, anc + neckPad); }
            else if (edge === "right") { x1 = Math.max(x1, rim); y0 = Math.min(y0, anc - neckPad); y1 = Math.max(y1, anc + neckPad); }
            else if (edge === "left") { x0 = Math.min(x0, rim); y0 = Math.min(y0, anc - neckPad); y1 = Math.max(y1, anc + neckPad); }
        }
        if (edge === "bottom") y1 = Math.min(y1, rim);
        else if (edge === "top") y0 = Math.max(y0, rim);
        else if (edge === "right") x1 = Math.min(x1, rim);
        else if (edge === "left") x0 = Math.max(x0, rim);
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
            const totalDt = Math.min(0.028, rawDt);

            if (root.glideRunning) {
                const steps = 3;
                const dt = totalDt / steps;
                let dA = root.dispAnchorAlong > 0 ? root.dispAnchorAlong : root.resolvedAnchorAlong;
                let vA = root.vDispAnchor;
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
                const tCtr = root.restCenterAlong;
                const tAcr = root.targetAcross;
                const tAln = root.targetAlong;
                const tRad = root.cornerRadius;
                const tGap = root.restGap;

                for (let i = 0; i < steps; i++) {
                    vA += ((tAnc - dA) * 380.0 - vA * 34.0) * dt;
                    dA += vA * dt;
                    vC += ((tCtr - dC) * 310.0 - vC * 29.5) * dt;
                    dC += vC * dt;
                    vW += ((tAcr - dW) * 340.0 - vW * 31.5) * dt;
                    dW += vW * dt;
                    vH += ((tAln - dH) * root.scUnit > -1e9 ? (tAln - dH) * 340.0 - vH * 31.5 : 0) * dt;
                    dH += vH * dt;
                    vR += ((tRad - dR) * 340.0 - vR * 31.5) * dt;
                    dR += vR * dt;
                    vG += ((tGap - dG) * 340.0 - vG * 31.5) * dt;
                    dG += vG * dt;
                }

                const doneGlide = Math.abs(tAnc - dA) < 0.35 && Math.abs(vA) < 3.5
                    && Math.abs(tCtr - dC) < 0.35 && Math.abs(vC) < 3.5
                    && Math.abs(tAcr - dW) < 0.35 && Math.abs(vW) < 3.5
                    && Math.abs(tAln - dH) < 0.35 && Math.abs(vH) < 3.5
                    && Math.abs(tRad - dR) < 0.35 && Math.abs(vR) < 3.5
                    && Math.abs(tGap - dG) < 0.35 && Math.abs(vG) < 3.5;
                if (doneGlide) {
                    root.snapDisplayToTargets();
                } else {
                    root.dispAnchorAlong = dA; root.vDispAnchor = vA;
                    root.dispCenterAlong = dC; root.vDispCenter = vC;
                    root.dispAcross = dW; root.vDispAcross = vW;
                    root.dispAlong = dH; root.vDispAlong = vH;
                    root.dispCornerRadius = dR; root.vDispCornerRadius = vR;
                    root.dispGap = dG; root.vDispGap = vG;
                }
            }

            if (root.springRunning) {
                const gapNow = (root.dispGap > 0 && isFinite(root.dispGap)) ? root.dispGap : root.restGap;
                const done = FluidPhysics.stepSpring(root._phys, root.open, totalDt, root.scUnit, "smooth", root.budSize, gapNow);
                if (done)
                    root.springRunning = false;
            }

            root.syncFromPhysics();
        }
    }

    function snapToClosed() {
        FluidPhysics.resetClosed(_phys);
        snapDisplayToTargets();
        syncFromPhysics();
    }

    property bool _hadFocus: false
    property bool _graceExpired: false

    Timer {
        id: openGraceTimer
        interval: 220
        repeat: false
        onTriggered: root._graceExpired = true
    }

    Connections {
        target: SystemServices
        function onExternalWindowActivated() {
            if (root.open && root._graceExpired && (Date.now() - ThemeState.lastSwitchMs) > 280)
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
    onAnchorAlongChanged: if (open && anchorAlong >= 0 && isFinite(anchorAlong)) {
        const prevAnc = dispAnchorAlong;
        latchedAnchorAlong = anchorAlong;
        triggerGlideOrSnap();
        if (_phys.pinched && prevAnc > 0 && Math.abs(anchorAlong - prevAnc) > 12) {
            _phys.vRec += 38.0 * scUnit;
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
        visible: root.ready
        active: root.ready
        animating: root.animating
        hasContent: true

        edge: root.edge
        rimCoord: root.rimCoord
        barStart: root.latchedBarStart
        barSpan: root.latchedBarSpan
        barThickness: root.barThickness
        barRadius: root.latchedBarRadius
        anchorAlong: (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.resolvedAnchorAlong
        anchorSpan: ThemeState.activePopup === "quicksettings"
            ? Math.min(root.latchedBarSpan * 0.42, ThemeState.sc(104))
            : Math.min(ThemeState.sc(72), Math.max(ThemeState.sc(52), Math.min(root.pw, root.ph) * 0.24))
        lobeRecess: 6.0 * (1.0 - root.bulgeMix)
        motionTension: root.motionTension
        bridgeK: root.liveKBody
        barFilletK: root.liveKBar
        neckRadius: root.liveNeckR
        recoilAmp: root.recoilAmp
        recoilSigma: ThemeState.sc(22)
        panelTeardrop: root.panelTeardrop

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
                else if (root.open && root._hadFocus && root._graceExpired
                        && !ThemeState.barHovered && (Date.now() - ThemeState.lastSwitchMs) > 280)
                    ThemeState.closePopups();
            }
        }
    }
}
