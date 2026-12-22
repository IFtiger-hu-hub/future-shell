.pragma library

// Soothing, Permanently-Bridged Viscous Fluid Mitosis & Coalescence Kernel
// Exact 1:1 physics from the approved WebGL SDF Demo:
//   - A ("smooth") : 舒缓Q弹 (speed=0.90, kE=138, dE=16.8, kU=126, dU=14.8, bounce=1.00)
//   - B ("honey")  : 慢流凝脂 (speed=0.72, kE=108, dE=16.6, kU=98,  dU=14.8, bounce=0.65)
//   - C ("bouncy") : 灵动果冻 (speed=1.04, kE=162, dE=15.6, kU=152, dU=13.4, bounce=1.45)
//   - Permanent C2 U-cove liquid meniscus bridge whose waist (rNeck) and cove fillets (kBar, kBody)
//     derive proportionally from the source icon's own visual width (iconSpan)!

function smooth01(a, b, x) {
    const span = b - a;
    if (Math.abs(span) < 0.0001)
        return x >= a ? 1.0 : 0.0;
    const t = Math.max(0.0, Math.min(1.0, (x - a) / span));
    return t * t * (3.0 - 2.0 * t);
}

function closeShape(uC) {
    const c = Math.max(0.0, Math.min(1.0, uC));
    return c * c * (1.75 - 0.75 * c);
}

function normalizeFeel(feel) {
    if (feel === "honey" || feel === "bouncy")
        return feel;
    return "smooth";
}

function presetParams(feel) {
    if (feel === "honey") {
        // B · 慢流凝脂
        return {
            speed: 0.72,
            kE: 108.0, dE: 16.6,
            kU: 98.0,  dU: 14.8,
            bounce: 0.65,
            kGlideAnc: 185.0, dGlideAnc: 23.0,
            kGlideCtr: 155.0, dGlideCtr: 20.5,
            kGlideSize: 170.0, dGlideSize: 21.5
        };
    }
    if (feel === "bouncy") {
        // C · 灵动果冻
        return {
            speed: 1.04,
            kE: 162.0, dE: 15.6,
            kU: 152.0, dU: 13.4,
            bounce: 1.45,
            kGlideAnc: 235.0, dGlideAnc: 23.5,
            kGlideCtr: 195.0, dGlideCtr: 20.0,
            kGlideSize: 210.0, dGlideSize: 21.0
        };
    }
    // A · 舒缓Q弹 (default "smooth")
    return {
        speed: 0.90,
        kE: 138.0, dE: 16.8,
        kU: 126.0, dU: 14.8,
        bounce: 1.00,
        kGlideAnc: 210.0, dGlideAnc: 24.0,
        kGlideCtr: 175.0, dGlideCtr: 21.0,
        kGlideSize: 190.0, dGlideSize: 22.0
    };
}

function createState() {
    return {
        e: 0.0,
        ve: 0.0,
        u: 0.0,
        vu: 0.0,
        rec: 0.0,
        vRec: 0.0,
        squash: 0.0,
        vSquash: 0.0,
        absorbed: false
    };
}

function resetClosed(st) {
    st.e = 0.0; st.ve = 0.0;
    st.u = 0.0; st.vu = 0.0;
    st.rec = 0.0; st.vRec = 0.0;
    st.squash = 0.0; st.vSquash = 0.0;
    st.absorbed = false;
}

function prepareOpen(st, wasClosed) {
    if (wasClosed)
        resetClosed(st);
    st.absorbed = false;
}

function prepareClose(st) {
    const curU = Math.max(0.0, Math.min(1.0, st.u));
    if (curU > 0.002 && curU < 0.998) {
        let lo = 0.0, hi = 1.0;
        for (let k = 0; k < 8; k++) {
            const mid = 0.5 * (lo + hi);
            if (closeShape(mid) < curU) lo = mid; else hi = mid;
        }
        st.u = 0.5 * (lo + hi);
    } else if (st.u >= 0.998) {
        st.u = 1.0;
    }
    st.absorbed = false;
}

function stepSpring(st, isOpen, totalDt, sc, feel) {
    const p = presetParams(feel);
    const steps = 4;
    const dt = (Math.min(0.032, Math.max(0.001, totalDt)) * p.speed) / steps;

    let e = st.e, ve = st.ve;
    let u = st.u, vu = st.vu;
    let rec = st.rec, vRec = st.vRec;
    let sq = st.squash, vSq = st.vSquash;
    let absorbed = st.absorbed;

    for (let i = 0; i < steps; i++) {
        if (isOpen) {
            // Soothing viscous emergence & seamless blossom (permanently bridged!)
            ve += ((1.0 - e) * p.kE - ve * p.dE) * dt;
            e += ve * dt;

            const uTarget = smooth01(0.08, 0.68, Math.max(0.0, e));
            vu += ((uTarget - u) * p.kU - vu * p.dU) * dt;
            u += vu * dt;

            // Gentle surface-tension rim swell as liquid flows out of bar
            const swell = (3.8 * sc) * smooth01(0.02, 0.25, e) * (1.0 - smooth01(0.55, 0.98, e));
            const recTarget = swell + Math.max(-0.6 * sc, Math.min(2.0 * sc, ve * 0.38 * sc));
            vRec += ((recTarget - rec) * 320.0 - vRec * 22.0) * dt;
            rec += vRec * dt;

            // Soft volume-preserving Q-elastic cushion breath as panel unfolds
            const sqTarget = (vu * 0.012 - (u - 1.0) * 0.22) * p.bounce;
            vSq += ((sqTarget - sq) * 260.0 - vSq * 16.0) * dt;
            sq += vSq * dt;
        } else {
            // Soothing coalescence: condense radially onto source icon along the connected bridge, then flow in!
            vu += ((-0.03 - u) * (p.kU * 1.65) - vu * (p.dU * 1.55)) * dt;
            u += vu * dt;
            if (u < 0.0) { u = 0.0; if (vu < 0.0) vu = 0.0; }

            // Hold liquid bridge gently outside rim until panel condenses into icon droplet, then draw into bar
            const retractGate = 1.0 - smooth01(0.0, 0.26, u);
            const eTarget = 0.88 * (1.0 - retractGate) - 0.14 * retractGate;
            ve += ((eTarget - e) * (p.kE * 1.75) - ve * (p.dE * 1.60)) * dt;
            e += ve * dt;

            if (!absorbed && u <= 0.04 && e <= 0.36) {
                absorbed = true;
                vRec += 54.0 * sc * p.bounce;
            }
            vRec += (-rec * 380.0 - vRec * 21.0) * dt;
            rec += vRec * dt;

            vSq += (-sq * 320.0 - vSq * 22.0) * dt;
            sq += vSq * dt;
        }
    }

    st.e = e; st.ve = ve;
    st.u = u; st.vu = vu;
    st.rec = rec; st.vRec = vRec;
    st.squash = sq; st.vSquash = vSq;
    st.absorbed = absorbed;

    const doneOpen = isOpen
        && Math.abs(1.0 - e) < 0.0025 && Math.abs(ve) < 0.02
        && Math.abs(1.0 - u) < 0.0025 && Math.abs(vu) < 0.02
        && Math.abs(rec) < 0.035 && Math.abs(vRec) < 0.5
        && Math.abs(sq) < 0.0012 && Math.abs(vSq) < 0.015;

    const doneClose = !isOpen
        && u < 0.006 && e <= -0.02
        && Math.abs(rec) < 0.035 && Math.abs(vRec) < 0.5;

    if (doneOpen) {
        st.e = 1.0; st.ve = 0.0;
        st.u = 1.0; st.vu = 0.0;
        st.rec = 0.0; st.vRec = 0.0;
        st.squash = 0.0; st.vSquash = 0.0;
        return true;
    }
    if (doneClose) {
        resetClosed(st);
        return true;
    }
    return false;
}

// Icon-width-grounded liquid bridge dimensions:
//   - Waist diameter (2 * rNeck) matches the source icon / widget tile width (W)
//   - Smooth C2 U-cove fillets (kBar, kBody) flare cleanly into the bar and popup wall
function evalBridgeForIcon(st, iconSpan, maxWallHalf, sc, isOpen) {
    const wallCap = Math.max(88.0 * sc, maxWallHalf * 1.72);
    const w = Math.max(20.0 * sc, Math.min(wallCap, iconSpan > 0 ? iconSpan : (40.0 * sc)));
    const budSize = Math.max(20.0 * sc, Math.min(maxWallHalf * 1.45, w * 0.88));
    const restNeckR = Math.max(6.5 * sc, Math.min(w * 0.50, maxWallHalf * 0.68));
    const restKBody = Math.max(12.0 * sc, Math.min(Math.max(w * 0.42, 18.0 * sc), Math.max(12.0 * sc, maxWallHalf - restNeckR * 0.65)));
    const restKBar  = Math.max(10.5 * sc, Math.min(restKBody * 0.85, w * 0.40));

    const e = Math.max(0.0, st.e);
    const uClamped = Math.max(0.0, Math.min(1.0, st.u));
    const uS = isOpen ? uClamped : closeShape(uClamped);
    const unfoldMix = smooth01(0.0, 1.0, uS);

    // Gentle waisting during rapid mid-stretch, then refills plump & steady at rest!
    const stretchVel = Math.min(1.0, Math.abs(st.ve) * 0.34 + Math.abs(st.vu) * 0.24);
    const taper = smooth01(0.0, 0.32, e);
    const liveNeckR = restNeckR * (1.0 - 0.24 * stretchVel) * (0.45 + 0.55 * taper);

    const minKB = Math.min(restKBody, 12.0 * sc);
    const minKBar = Math.min(restKBar, 10.5 * sc);
    const liveKBody = minKB + Math.max(0.0, restKBody - minKB) * unfoldMix;
    const liveKBar  = minKBar + Math.max(0.0, restKBar - minKBar) * unfoldMix;

    return {
        budSize: budSize,
        restNeckR: restNeckR,
        liveNeckR: liveNeckR,
        liveKBody: liveKBody,
        liveKBar: liveKBar
    };
}

function computeKinematics(st, isOpen, d0, anc, ctr, acr, aln, gapT, sc, feel, glideVelAlong) {
    const p = presetParams(feel);
    const e = Math.max(0.0, st.e);
    const uRaw = Math.max(0.0, st.u);
    const uClamped = Math.min(1.0, uRaw);
    const uOver = uRaw - uClamped;
    const uS = isOpen ? uClamped : closeShape(uClamped);
    const uAcrossCurve = isOpen ? (1.0 - Math.pow(1.0 - uClamped, 1.15)) : uS;

    const bNear = Math.min(12.5 * sc, gapT * 0.78);
    const cNear = -(d0 + 2.5 * sc);
    const emNear = cNear + (bNear - cNear) * e;

    const baseNear = emNear + (gapT - bNear) * uS;
    const baseAcross = d0 + (acr - d0) * uAcrossCurve;
    const baseAlong = d0 + (aln - d0) * uS;
    const baseCenterAlong = anc + (ctr - anc) * uS;

    const gStretch = Math.min(0.032, Math.abs(glideVelAlong || 0.0) / (2400.0 * Math.max(0.75, sc)));
    const totSquash = st.squash + gStretch;
    const volScale = 1.0 + uOver * 0.48 * p.bounce;

    const finalAcross = Math.max(14.0 * sc, baseAcross * volScale * (1.0 - totSquash * 0.65));
    const finalAlong  = Math.max(14.0 * sc, baseAlong  * volScale * (1.0 + totSquash * 0.75));
    const curGap = (baseNear + baseAcross * 0.5) - finalAcross * 0.5;

    return {
        curGap: curGap,
        curAcross: finalAcross,
        curAlong: finalAlong,
        curAlongC: baseCenterAlong
    };
}
