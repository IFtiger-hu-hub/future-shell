import QtQuick
import "../theme"
import "../services"
import "../../shared"

// 2-DOF Directional Source-to-Panel Mitosis & Panel-to-Source Coalescence Host (MD3 Tray):
//   Open : 1) Source icon rim swell & circular droplet bud straight out of source icon
//          2) Directional 4-wall unfurl from source icon droplet -> full panel + synchronized UI blossom
//   Rest : Deep U-shaped C2 liquid meniscus coves permanently uniting TrayBar and popup card across an 18px gap
//   Close: 1) Fast radial collapse of panel walls & inner UI directly back onto source icon droplet (0px drift!)
//          2) Centered droplet slurp through hourglass neck into source icon + surface-tension absorption ripple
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
    property color borderColor: ThemeState.glassBorder

    readonly property real scUnit: Math.max(0.75, ThemeState.uiScale)
    readonly property real budSize: ThemeState.sc(28)
    readonly property real closedGap: -(budSize + ThemeState.sc(2.5))

    property real sEmerge: 0.0
    property real vEmerge: 0.0
    property real sUnfold: 0.0
    property real vUnfold: 0.0

    property real curGap: closedGap
    property real curAlongC: 200
    property real curAcross: budSize
    property real curAlong: budSize
    property real recoilAmp: 0
    property real vRecoil: 0
    property bool _absorbFired: false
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

    // Spring-smoothed target geometry so switching between tray icons glides smoothly
    // instead of snapping abruptly to the new icon/menu dimensions.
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
    readonly property bool alive: open || springRunning || bulgeOut > -2.0 || recoilAmp > 0.04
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
        const t = Math.max(0.0, Math.min(1.0, (x - a) / Math.max(0.0001, b - a)));
        return t * t * (3.0 - 2.0 * t);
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

    function closeShape(uC) {
        return uC * uC * (1.65 - 0.65 * uC);
    }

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
                root.applyKinematics(root.sEmerge, root.sUnfold);
        });
    }

    function triggerGlideOrSnap() {
        if (!ready || !open || dispAnchorAlong <= 0 || dispCenterAlong <= 0 || dispAcross <= 0 || dispAlong <= 0 || dispCornerRadius <= 0 || dispGap <= 0 || sUnfold < 0.25) {
            snapDisplayToTargets();
            if (!springRunning)
                scheduleKinematics();
            return;
        }
        glideRunning = true;
    }

    function applyKinematics(eVal, uVal) {
        if (root._inKinematics) {
            root._pendingKinematics = true;
            return;
        }
        root._inKinematics = true;
        try {
            const sc = root.scUnit;
            const e = Math.max(0.0, eVal);
            const u = Math.max(0.0, uVal);
            const d0 = root.budSize;
            const anc = (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.resolvedAnchorAlong;
            const ctr = (root.dispCenterAlong > 0 && isFinite(root.dispCenterAlong)) ? root.dispCenterAlong : root.restCenterAlong;
            const acr = (root.dispAcross > 0 && isFinite(root.dispAcross)) ? root.dispAcross : root.targetAcross;
            const aln = (root.dispAlong > 0 && isFinite(root.dispAlong)) ? root.dispAlong : root.targetAlong;
            const gapT = (root.dispGap > 0 && isFinite(root.dispGap)) ? root.dispGap : root.restGap;
            const bNear = Math.min(10.0 * sc, gapT * 0.58);
            const bFar = bNear + d0;
            const cNear = -(d0 + 2.5 * sc);
            const cFar = -2.5 * sc;

            const emNear = cNear + (bNear - cNear) * e;
            const emFar = cFar + (bFar - cFar) * e;

            const uClamped = Math.min(1.0, u);
            const uOver = u - uClamped;
            let uAcross, uAlong;
            if (root.open) {
                uAcross = (1.0 - Math.pow(1.0 - uClamped, 1.28)) + uOver;
                uAlong = u;
            } else {
                const uS = root.closeShape(uClamped);
                uAcross = uS;
                uAlong = uS;
            }

            const nearEdge = emNear + (gapT - bNear) * uAlong;
            const farEdge = emFar + (gapT + acr - bFar) * uAcross;

            const rStart = ctr - aln * 0.5;
            const rEnd = ctr + aln * 0.5;
            const along0 = (anc - d0 * 0.5) + (rStart - (anc - d0 * 0.5)) * uAlong;
            const along1 = (anc + d0 * 0.5) + (rEnd - (anc + d0 * 0.5)) * uAlong;

            root.curGap = nearEdge;
            root.curAcross = Math.max(16.0 * sc, farEdge - nearEdge);
            root.curAlong = Math.max(16.0 * sc, along1 - along0);
            root.curAlongC = 0.5 * (along0 + along1);
        } finally {
            root._inKinematics = false;
            if (root._pendingKinematics) {
                root._pendingKinematics = false;
                Qt.callLater(() => {
                    if (root.open || root.springRunning)
                        root.applyKinematics(root.sEmerge, root.sUnfold);
                });
            }
        }
    }

    readonly property real maxWallHalf: Math.max(ThemeState.sc(14), targetAlong * 0.5 - cornerRadius * 0.55)
    readonly property real baseNeckR: ThemeState.activePopup === "quicksettings" ? ThemeState.sc(13.0) : ThemeState.sc(11.2)
    readonly property real restNeckR: Math.min(baseNeckR, maxWallHalf * 0.34)
    readonly property real liveKBody: Math.min(ThemeState.sc(29.0), maxWallHalf * 0.74)
    readonly property real liveKBar: Math.min(ThemeState.sc(23.0), liveKBody * 0.82)
    readonly property real liveNeckR: {
        const stretch = Math.max(0.0, Math.min(1.2, curGap / Math.max(1.0, restGap)));
        const taper = smooth01(0.0, 0.35, Math.max(0.0, sEmerge));
        if (open)
            return Math.max(restNeckR * 0.65, Math.min(restNeckR * 1.48, restNeckR * (1.38 - 0.38 * stretch))) * Math.max(0.55, taper);
        return Math.max(restNeckR * 0.55, Math.min(restNeckR * 1.45, restNeckR * (0.95 + 0.35 * (1.0 - Math.min(1.0, sUnfold))))) * Math.max(0.45, taper);
    }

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
        return open ? c : closeShape(c);
    }
    readonly property real cornerCurve: smooth01(0.08, 0.82, uProgress)
    readonly property real bulgeMix: Math.max(0, Math.min(1, (bulgeOut + 2.0) / Math.max(16.0, ThemeState.sc(26))))
    readonly property real targetRadius: (dispCornerRadius > 0 && isFinite(dispCornerRadius)) ? dispCornerRadius : cornerRadius
    readonly property real minBodySide: Math.max(4, Math.min(bodyW, bodyH))
    readonly property real bodyRadius: Math.max(
        2,
        (minBodySide * 0.5) * (1 - cornerCurve) + Math.min(targetRadius, minBodySide * 0.5) * cornerCurve
    )

    readonly property real unifiedScale: {
        const over = Math.max(0.0, sUnfold - 1.0) * 0.28;
        return Math.min(1.04, 0.30 + 0.70 * smooth01(0.0, 1.0, uProgress) + over);
    }
    readonly property real contentReveal: open
        ? smooth01(0.14, 0.72, uProgress)
        : smooth01(0.16, 0.76, uProgress)
    readonly property real motionTension: {
        const sSpd = springRunning ? (Math.abs(vEmerge) * 0.35 + Math.abs(vUnfold) * 0.65) / 4.5 : 0.0;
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
        return Qt.rect(frameX, frameY, frameW, frameH);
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
            const steps = 3;
            const dt = totalDt / steps;
            const sc = root.scUnit;

            let e = root.sEmerge, ve = root.vEmerge;
            let u = root.sUnfold, vu = root.vUnfold;
            let rec = root.recoilAmp, vRec = root.vRecoil;
            let absorbed = root._absorbFired;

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
                if (root.springRunning) {
                    if (root.open) {
                        ve += ((1.0 - e) * 255.0 - ve * 23.0) * dt;
                        e += ve * dt;

                        const uTarget = root.smooth01(0.32, 0.88, Math.max(0.0, e));
                        vu += ((uTarget - u) * 215.0 - vu * 22.2) * dt;
                        u += vu * dt;

                        const earlySwell = 4.5 * sc * root.smooth01(0.02, 0.25, e) * (1.0 - root.smooth01(0.38, 0.92, e));
                        const targetRec = earlySwell + Math.max(-0.5 * sc, Math.min(2.2 * sc, ve * 0.42 * sc));
                        vRec += ((targetRec - rec) * 520.0 - vRec * 26.0) * dt;
                        rec += vRec * dt;
                    } else {
                        vu += ((-0.045 - u) * 430.0 - vu * 39.0) * dt;
                        u += vu * dt;
                        if (u < 0.0) { u = 0.0; if (vu < 0.0) vu = 0.0; }

                        const retractGate = 1.0 - root.smooth01(0.0, 0.18, Math.max(0.0, u));
                        const eTarget = 0.92 * (1.0 - retractGate) - 0.12 * retractGate;
                        ve += ((eTarget - e) * 440.0 - ve * 40.0) * dt;
                        e += ve * dt;

                        if (!absorbed && u <= 0.025 && e <= 0.42) {
                            absorbed = true;
                            vRec += 58.0 * sc;
                        }
                        vRec += (-rec * 540.0 - vRec * 42.0) * dt;
                        rec = Math.max(0.0, rec + vRec * dt);
                    }
                }
                if (root.glideRunning) {
                    vA += ((tAnc - dA) * 360.0 - vA * 34.0) * dt;
                    dA += vA * dt;
                    vC += ((tCtr - dC) * 290.0 - vC * 29.0) * dt;
                    dC += vC * dt;
                    vW += ((tAcr - dW) * 320.0 - vW * 31.0) * dt;
                    dW += vW * dt;
                    vH += ((tAln - dH) * 320.0 - vH * 31.0) * dt;
                    dH += vH * dt;
                    vR += ((tRad - dR) * 320.0 - vR * 31.0) * dt;
                    dR += vR * dt;
                    vG += ((tGap - dG) * 320.0 - vG * 31.0) * dt;
                    dG += vG * dt;
                }
            }

            if (root.glideRunning) {
                const doneGlide = Math.abs(tAnc - dA) < 0.35 && Math.abs(vA) < 4.0
                    && Math.abs(tCtr - dC) < 0.35 && Math.abs(vC) < 4.0
                    && Math.abs(tAcr - dW) < 0.35 && Math.abs(vW) < 4.0
                    && Math.abs(tAln - dH) < 0.35 && Math.abs(vH) < 4.0
                    && Math.abs(tRad - dR) < 0.35 && Math.abs(vR) < 4.0
                    && Math.abs(tGap - dG) < 0.35 && Math.abs(vG) < 4.0;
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

            root.applyKinematics(e, u);

            if (root.springRunning) {
                const doneOpen = root.open
                    && Math.abs(1.0 - e) < 0.004 && Math.abs(ve) < 0.03
                    && Math.abs(1.0 - u) < 0.003 && Math.abs(vu) < 0.03
                    && Math.abs(rec) < 0.05 && Math.abs(vRec) < 0.8;
                const doneClose = !root.open
                    && u < 0.008 && e <= 0.01 && (root.curGap + root.curAcross) <= -1.2 * sc
                    && rec < 0.04 && Math.abs(vRec) < 0.8;

                if (doneOpen || doneClose) {
                    root.sEmerge = root.open ? 1.0 : 0.0;
                    root.vEmerge = 0.0;
                    root.sUnfold = root.open ? 1.0 : 0.0;
                    root.vUnfold = 0.0;
                    root.recoilAmp = 0.0;
                    root.vRecoil = 0.0;
                    root._absorbFired = false;
                    root.applyKinematics(root.sEmerge, root.sUnfold);
                    root.springRunning = false;
                } else {
                    root.sEmerge = e; root.vEmerge = ve;
                    root.sUnfold = u; root.vUnfold = vu;
                    root.recoilAmp = rec; root.vRecoil = vRec;
                    root._absorbFired = absorbed;
                }
            }
        }
    }

    function snapToClosed() {
        sEmerge = 0.0; vEmerge = 0.0;
        sUnfold = 0.0; vUnfold = 0.0;
        recoilAmp = 0; vRecoil = 0;
        _absorbFired = false;
        snapDisplayToTargets();
        applyKinematics(0.0, 0.0);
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
            snapToClosed();
            _warmFrames = 3;
        }
        _absorbFired = false;
        _hadFocus = false;
        _graceExpired = false;
        openGraceTimer.restart();
        springRunning = true;
    }

    function startClose() {
        const curU = Math.max(0.0, Math.min(1.0, sUnfold));
        if (curU > 0.002 && curU < 0.998) {
            let lo = 0.0, hi = 1.0;
            for (let k = 0; k < 8; k++) {
                const mid = 0.5 * (lo + hi);
                if (closeShape(mid) < curU) lo = mid; else hi = mid;
            }
            sUnfold = 0.5 * (lo + hi);
        }
        _absorbFired = false;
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
            applyKinematics(sEmerge, sUnfold);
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
        latchedAnchorAlong = anchorAlong;
        triggerGlideOrSnap();
    }
    onAnchorEdgeChanged: if (open && anchorEdge !== "") {
        latchedEdge = anchorEdge;
        snapDisplayToTargets();
        applyKinematics(sEmerge, sUnfold);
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
