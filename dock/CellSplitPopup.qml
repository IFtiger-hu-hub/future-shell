import QtQuick
import "../shared"

// 2-DOF Directional Source-to-Panel Mitosis & Panel-to-Source Coalescence Host:
//   Open : 1) Source icon rim swell & 28px circular droplet bud straight out of source icon
//          2) Directional 4-wall unfurl from source icon droplet -> full panel + synchronized UI blossom
//   Rest : Deep U-shaped C2 liquid meniscus coves permanently uniting Dockbar and popup card across an 18px gap
//   Close: 1) Fast radial collapse of panel walls & inner UI directly back onto source icon droplet (0px drift!)
//          2) Centered droplet slurp through hourglass neck into source icon + surface-tension absorption ripple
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

    readonly property real budSize: 32.0
    readonly property real closedGap: -(budSize + 2.5)

    // 2-DOF coupled spring coordinates:
    //   sEmerge (0..1): perpendicular droplet emergence from / retraction into source icon
    //   sUnfold (0..1): directional expansion from icon-centered droplet to target panel bounds
    property real sEmerge: 0.0
    property real vEmerge: 0.0
    property real sUnfold: 0.0
    property real vUnfold: 0.0

    property real curGap: closedGap
    property real curAlongC: 200
    property real curAcross: budSize
    property real curAlong: budSize
    property real recoilAmp: 0.0
    property real vRecoil: 0.0
    property bool _absorbFired: false
    property int _holdFrames: 0
    property int _warmFrames: 0
    property bool springRunning: false

    property string lastSplitKey: ""
    property real latchedAnchorAlong: -1
    property string latchedEdge: ""
    property real latchedRim: -1

    // Spring-smoothed target geometry so switching between icons or panels glides smoothly
    // instead of collapsing and re-splitting.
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
    readonly property real bulgeMix: Math.max(0.0, Math.min(1.0, (bulgeOut + 2.0) / 26.0))
    readonly property bool hasCustomSnap: !!(anchorSnapshot && anchorSnapshot.valid && anchorSnapshot.custom)
    readonly property bool alive: open || springRunning || bulgeOut > -2.0 || recoilAmp > 0.04
    readonly property Item popupItem: contentLoader.item
    readonly property string edge: (hasCustomSnap && anchorSnapshot.edge)
        ? anchorSnapshot.edge
        : (edgeOverride !== "" ? edgeOverride : (dockView ? dockView.edge : "bottom"))
    readonly property bool vertical: edge === "left" || edge === "right"
    readonly property bool lightMode: Theme.glassLight

    readonly property real pw: popupItem ? Math.max(80, popupItem.width) : 0
    readonly property real ph: popupItem ? Math.max(60, popupItem.height) : 0
    readonly property bool ready: alive && width > 1 && height > 1 && !!popupItem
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
        latchedEdge = edge;
        latchedRim = rimCoord;
    }

    function smooth01(a, b, x) {
        const t = Math.max(0.0, Math.min(1.0, (x - a) / Math.max(0.0001, b - a)));
        return t * t * (3.0 - 2.0 * t);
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
    readonly property real targetAcross: ready ? (vertical ? pw : ph) : budSize
    readonly property real targetAlong: ready ? (vertical ? ph : pw) : budSize

    // Deterministically map (sEmerge, sUnfold) -> [curGap, curAcross, curAlong, curAlongC]
    // so mitosis ALWAYS originates from the source icon and coalescence ALWAYS converges onto the source icon!
    function closeShape(uC) {
        return uC * uC * (1.65 - 0.65 * uC);
    }

    function snapDisplayToTargets() {
        dispAnchorAlong = restAnchorAlong;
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

    function triggerGlideOrSnap() {
        if (!ready || !open || dispAnchorAlong <= 0 || dispCenterAlong <= 0 || dispAcross <= 0 || dispAlong <= 0 || dispCornerRadius <= 0 || dispGap <= 0 || sUnfold < 0.25) {
            snapDisplayToTargets();
            applyKinematics(sEmerge, sUnfold);
            return;
        }
        glideRunning = true;
    }

    function applyKinematics(eVal, uVal) {
        const e = Math.max(0.0, eVal);
        const u = Math.max(0.0, uVal);
        const d0 = root.budSize;
        const anc = (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.restAnchorAlong;
        const ctr = (root.dispCenterAlong > 0 && isFinite(root.dispCenterAlong)) ? root.dispCenterAlong : root.restCenterAlong;
        const acr = (root.dispAcross > 0 && isFinite(root.dispAcross)) ? root.dispAcross : root.targetAcross;
        const aln = (root.dispAlong > 0 && isFinite(root.dispAlong)) ? root.dispAlong : root.targetAlong;
        const gapT = (root.dispGap > 0 && isFinite(root.dispGap)) ? root.dispGap : root.restGap;
        const bNear = Math.min(15.0, gapT * 0.84);
        const bFar = bNear + d0;
        const cNear = -(d0 + 2.5);
        const cFar = -2.5;

        const emNear = cNear + (bNear - cNear) * e;
        const emFar = cFar + (bFar - cFar) * e;

        const uClamped = Math.min(1.0, u);
        const uOver = u - uClamped;
        let uAcross, uAlong;
        if (root.open) {
            uAcross = (1.0 - Math.pow(1.0 - uClamped, 1.22)) + uOver;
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
        root.curAcross = Math.max(16.0, farEdge - nearEdge);
        root.curAlong = Math.max(16.0, along1 - along0);
        root.curAlongC = 0.5 * (along0 + along1);
    }

    // Proportionally scale hourglass neck & C2 cove fillets from 32px bud -> full panel
    readonly property real maxWallHalf: Math.max(14.0, targetAlong * 0.5 - cornerRadius * 0.55)
    readonly property real restNeckR: Math.min(11.5, maxWallHalf * 0.34)
    readonly property real restKBody: Math.min(29.0, maxWallHalf * 0.74)
    readonly property real restKBar: Math.min(23.0, restKBody * 0.82)
    readonly property real budUnfoldMix: smooth01(0.0, 1.0, uProgress)
    readonly property real liveKBody: Math.min(restKBody, 16.0 + Math.max(0.0, restKBody - 16.0) * budUnfoldMix)
    readonly property real liveKBar: Math.min(restKBar, 14.0 + Math.max(0.0, restKBar - 14.0) * budUnfoldMix)
    readonly property real liveNeckR: {
        const stretch = Math.max(0.0, Math.min(1.2, curGap / Math.max(1.0, restGap)));
        const taper = smooth01(0.0, 0.40, Math.max(0.0, sEmerge));
        if (open)
            return Math.max(restNeckR * 0.65, Math.min(restNeckR * 1.25, restNeckR * (1.15 - 0.15 * stretch))) * (0.45 + 0.55 * taper);
        return Math.max(restNeckR * 0.55, Math.min(restNeckR * 1.35, restNeckR * (0.95 + 0.30 * (1.0 - Math.min(1.0, sUnfold))))) * (0.45 + 0.55 * taper);
    }

    readonly property real bodyW: Math.max(16, vertical ? curAcross : curAlong)
    readonly property real bodyH: Math.max(16, vertical ? curAlong : curAcross)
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

    readonly property rect visualBounds: (!ready || frameW <= 0 || frameH <= 0)
        ? Qt.rect(0, 0, 0, 0)
        : Qt.rect(frameX, frameY, frameW, frameH)

    readonly property rect blurBounds: {
        if (!ready || bulgeOut <= 2.0 || frameW <= 0 || frameH <= 0)
            return Qt.rect(0, 0, 0, 0);
        const rim = Math.round(rimCoord);
        let x0 = frameX;
        let y0 = frameY;
        let x1 = frameRight;
        let y1 = frameBottom;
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
        sEmerge = 0.0; vEmerge = 0.0;
        sUnfold = 0.0; vUnfold = 0.0;
        recoilAmp = 0.0; vRecoil = 0.0;
        _absorbFired = false;
        snapDisplayToTargets();
        applyKinematics(0.0, 0.0);
    }

    function startOpen() {
        const wasClosed = !alive || bulgeOut <= -1.5;
        latchAnchor();
        lastSplitKey = splitKey;
        if (wasClosed) {
            snapToClosed();
            _holdFrames = 2;
            _warmFrames = 4;
        }
        _absorbFired = false;
        springRunning = true;
    }

    function handleTargetSwitch() {
        if (!open)
            return;
        const crossBar = latchedEdge !== ""
            && (latchedEdge !== edge || (latchedRim >= 0 && Math.abs(latchedRim - rimCoord) > 24));
        if (crossBar) {
            latchAnchor();
            snapToClosed();
            _holdFrames = 1;
            _warmFrames = 3;
            springRunning = true;
            return;
        }
        latchAnchor();
        triggerGlideOrSnap();
        if (sUnfold >= 0.25)
            switchFade.restart();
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
        _holdFrames = 0;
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
                Qt.callLater(gc);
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

    onSplitKeyChanged: {
        if (open && splitKey !== "" && splitKey !== lastSplitKey) {
            lastSplitKey = splitKey;
            handleTargetSwitch();
        }
    }

    onReadyChanged: {
        if (ready && (open || springRunning)) {
            if (open && sEmerge <= 0.01) {
                latchAnchor();
                snapDisplayToTargets();
                _holdFrames = Math.max(_holdFrames, 2);
                _warmFrames = Math.max(_warmFrames, 4);
                applyKinematics(0.0, 0.0);
                return;
            }
            if (open && latchedAnchorAlong <= 0)
                latchAnchor();
            if (open && dispAnchorAlong <= 0)
                snapDisplayToTargets();
            applyKinematics(sEmerge, sUnfold);
        }
    }

    onTargetAcrossChanged: if (open) triggerGlideOrSnap()
    onTargetAlongChanged: if (open) triggerGlideOrSnap()
    onRestCenterAlongChanged: if (open) triggerGlideOrSnap()
    onRestGapChanged: if (open) triggerGlideOrSnap()
    onCornerRadiusChanged: if (open) triggerGlideOrSnap()

    onAnchorSnapshotChanged: if (open) handleTargetSwitch()
    onAnchorItemChanged: if (open) handleTargetSwitch()
    onEdgeOverrideChanged: if (open) handleTargetSwitch()
    onAlongCoordOverrideChanged: if (open) handleTargetSwitch()
    onRimCoordOverrideChanged: if (open) handleTargetSwitch()

    Component.onCompleted: {
        if (open) {
            latchAnchor();
            snapToClosed();
            startOpen();
        }
    }

    // Spring parameters mapped to smooth / snappy / bouncy presets
    readonly property real kEmergeOpen: Config.morphFeel === "snappy" ? 250.0 : (Config.morphFeel === "bouncy" ? 205.0 : 195.0)
    readonly property real dEmergeOpen: Config.morphFeel === "snappy" ? 25.0 : (Config.morphFeel === "bouncy" ? 19.5 : 22.0)
    readonly property real kUnfoldOpen: Config.morphFeel === "snappy" ? 265.0 : (Config.morphFeel === "bouncy" ? 215.0 : 205.0)
    readonly property real dUnfoldOpen: Config.morphFeel === "snappy" ? 25.5 : (Config.morphFeel === "bouncy" ? 17.5 : 22.0)
    readonly property real kGlideAnchor: Config.morphFeel === "snappy" ? 440.0 : (Config.morphFeel === "bouncy" ? 340.0 : 360.0)
    readonly property real dGlideAnchor: Config.morphFeel === "snappy" ? 38.0 : (Config.morphFeel === "bouncy" ? 29.0 : 34.0)
    readonly property real kGlideCenter: Config.morphFeel === "snappy" ? 360.0 : (Config.morphFeel === "bouncy" ? 275.0 : 290.0)
    readonly property real dGlideCenter: Config.morphFeel === "snappy" ? 34.0 : (Config.morphFeel === "bouncy" ? 25.0 : 29.0)
    readonly property real kGlideSize: Config.morphFeel === "snappy" ? 390.0 : (Config.morphFeel === "bouncy" ? 305.0 : 320.0)
    readonly property real dGlideSize: Config.morphFeel === "snappy" ? 36.0 : (Config.morphFeel === "bouncy" ? 27.0 : 31.0)

    FrameAnimation {
        id: springClock
        running: (root.springRunning || root.glideRunning) && root.ready
        onTriggered: {
            if (root.springRunning && root.open && root._holdFrames > 0) {
                root._holdFrames--;
                root.applyKinematics(root.sEmerge, root.sUnfold);
                return;
            }
            let rawDt = frameTime > 0 ? frameTime : (1 / 60);
            if (root._warmFrames > 0) {
                rawDt = Math.min(1 / 60, rawDt);
                root._warmFrames--;
            }
            const totalDt = Math.min(0.028, rawDt);
            const steps = 3;
            const dt = totalDt / steps;

            let e = root.sEmerge, ve = root.vEmerge;
            let u = root.sUnfold, vu = root.vUnfold;
            let rec = root.recoilAmp, vRec = root.vRecoil;
            let absorbed = root._absorbFired;

            let dA = root.dispAnchorAlong > 0 ? root.dispAnchorAlong : root.restAnchorAlong;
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
            const tAnc = root.restAnchorAlong;
            const tCtr = root.restCenterAlong;
            const tAcr = root.targetAcross;
            const tAln = root.targetAlong;
            const tRad = root.cornerRadius;
            const tGap = root.restGap;

            for (let i = 0; i < steps; i++) {
                if (root.springRunning) {
                    if (root.open) {
                        // Stage 1: Circular droplet emerges & stretches hourglass neck from source icon BEFORE unfolding
                        ve += ((1.0 - e) * root.kEmergeOpen - ve * root.dEmergeOpen) * dt;
                        e += ve * dt;

                        // Stage 2 -> 3: Once neck is visibly stretched out of source icon, bloom outward into panel
                        const uTarget = root.smooth01(0.66, 0.96, Math.max(0.0, e));
                        vu += ((uTarget - u) * root.kUnfoldOpen - vu * root.dUnfoldOpen) * dt;
                        u += vu * dt;

                        const earlySwell = 5.0 * root.smooth01(0.02, 0.28, e) * (1.0 - root.smooth01(0.55, 0.95, e));
                        const targetRec = earlySwell + Math.max(-0.5, Math.min(2.4, ve * 0.42));
                        vRec += ((targetRec - rec) * 520.0 - vRec * 26.0) * dt;
                        rec += vRec * dt;
                    } else {
                        // Reverse Coalescence Phase 1: Convex collapse of even 900px panels into a 28px droplet centered on source icon!
                        vu += ((-0.045 - u) * 430.0 - vu * 39.0) * dt;
                        u += vu * dt;
                        if (u < 0.0) { u = 0.0; if (vu < 0.0) vu = 0.0; }

                        // Reverse Coalescence Phase 2: Hold hourglass neck outside bar until panel condenses into icon droplet, then slurp!
                        const retractGate = 1.0 - root.smooth01(0.0, 0.18, Math.max(0.0, u));
                        const eTarget = 0.92 * (1.0 - retractGate) - 0.12 * retractGate;
                        ve += ((eTarget - e) * 440.0 - ve * 40.0) * dt;
                        e += ve * dt;

                        if (!absorbed && u <= 0.025 && e <= 0.42) {
                            absorbed = true;
                            vRec += 58.0;
                        }
                        vRec += (-rec * 540.0 - vRec * 42.0) * dt;
                        rec = Math.max(0.0, rec + vRec * dt);
                    }
                }
                if (root.glideRunning) {
                    vA += ((tAnc - dA) * root.kGlideAnchor - vA * root.dGlideAnchor) * dt;
                    dA += vA * dt;
                    vC += ((tCtr - dC) * root.kGlideCenter - vC * root.dGlideCenter) * dt;
                    dC += vC * dt;
                    vW += ((tAcr - dW) * root.kGlideSize - vW * root.dGlideSize) * dt;
                    dW += vW * dt;
                    vH += ((tAln - dH) * root.kGlideSize - vH * root.dGlideSize) * dt;
                    dH += vH * dt;
                    vR += ((tRad - dR) * root.kGlideSize - vR * root.dGlideSize) * dt;
                    dR += vR * dt;
                    vG += ((tGap - dG) * root.kGlideSize - vG * root.dGlideSize) * dt;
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
                    && u < 0.008 && e <= 0.01 && (root.curGap + root.curAcross) <= -1.2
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

    LiquidGooeySurface {
        id: gooSurface
        anchors.fill: parent
        z: 1
        visible: root.ready
        active: root.ready
        animating: root.animating
        hasContent: true

        edge: root.edge
        rimCoord: root.rimCoord
        barStart: root.resolvedBarStart
        barSpan: root.resolvedBarSpan
        barThickness: root.resolvedBarThickness
        barRadius: root.resolvedBarRadius
        anchorAlong: (root.dispAnchorAlong > 0 && isFinite(root.dispAnchorAlong)) ? root.dispAnchorAlong : root.restAnchorAlong
        anchorSpan: Math.min(72, Math.max(48, Math.min(root.pw, root.ph) * 0.24))
        bridgeK: root.liveKBody
        barFilletK: root.liveKBar
        neckRadius: root.liveNeckR
        recoilAmp: root.recoilAmp
        recoilSigma: 22.0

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
            duration: 140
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
}
