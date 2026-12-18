.pragma library

// Unified Coupled Fluid Mitosis (Pinch-Off) & Coalescence Physics Kernel
// Physical gap-driven Rayleigh-Plateau neck thinning, midpoint pinch-off, bipolar capillary recoil,
// volume-preserving Q-jelly bounce, and pre-contact kiss coalescence.

function smooth01(a, b, x) {
    const span = b - a;
    if (Math.abs(span) < 0.0001)
        return x >= a ? 1.0 : 0.0;
    const t = Math.max(0.0, Math.min(1.0, (x - a) / span));
    return t * t * (3.0 - 2.0 * t);
}

function closeShape(uC) {
    return uC * uC * (1.72 - 0.72 * uC);
}

function createState() {
    return {
        e: 0.0,
        ve: 0.0,
        u: 0.0,
        vu: 0.0,
        bridge: -5.0,
        vBridge: 0.0,
        rec: 0.0,
        vRec: 0.0,
        tear: 0.0,
        vTear: 0.0,
        squash: 0.0,
        vSquash: 0.0,
        lastGap: -35.0,
        pinched: false,
        coalesced: false,
        absorbed: false
    };
}

function resetClosed(st) {
    st.e = 0.0; st.ve = 0.0;
    st.u = 0.0; st.vu = 0.0;
    st.bridge = -5.0; st.vBridge = 0.0;
    st.rec = 0.0; st.vRec = 0.0;
    st.tear = 0.0; st.vTear = 0.0;
    st.squash = 0.0; st.vSquash = 0.0;
    st.lastGap = -35.0;
    st.pinched = false;
    st.coalesced = false;
    st.absorbed = false;
}

function prepareOpen(st, wasClosed) {
    if (wasClosed) {
        resetClosed(st);
        st.bridge = 0.85;
    } else {
        st.pinched = (st.lastGap > 11.5 && st.bridge < -1.5);
        if (!st.pinched && st.bridge < 0.5)
            st.bridge = 0.75;
    }
    st.coalesced = false;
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
    // If closing while still attached (before pinch-off), stay connected seamlessly
    st.coalesced = !st.pinched && st.bridge > -0.5;
    st.absorbed = false;
}

function presetParams(feel) {
    if (feel === "snappy") {
        return {
            kE: 410.0, dE: 35.0,
            kU: 390.0, dU: 32.5,
            pinchSquashImpulse: 1.05,
            pinchRecImpulse: 135.0,
            pinchTearImpulse: 155.0,
            absorbImpulse: 145.0,
            kSquash: 680.0, dSquash: 28.0
        };
    }
    if (feel === "bouncy") {
        return {
            kE: 325.0, dE: 23.5,
            kU: 310.0, dU: 21.0,
            pinchSquashImpulse: 1.95,
            pinchRecImpulse: 185.0,
            pinchTearImpulse: 210.0,
            absorbImpulse: 210.0,
            kSquash: 540.0, dSquash: 18.5
        };
    }
    // "smooth" default: responsive, silky & Q-elastic (~3.5% jelly bounce, settles ~380ms)
    return {
        kE: 345.0, dE: 28.5,
        kU: 330.0, dU: 26.2,
        pinchSquashImpulse: 1.50,
        pinchRecImpulse: 160.0,
        pinchTearImpulse: 182.0,
        absorbImpulse: 175.0,
        kSquash: 590.0, dSquash: 22.5
    };
}

function estimateGap(e, u, isOpen, d0, gapT, sc) {
    const bNear = Math.min(13.0 * sc, gapT * 0.74);
    const cNear = -(d0 + 3.0 * sc);
    const emNear = cNear + (bNear - cNear) * e;
    const uClamped = Math.min(1.0, Math.max(0.0, u));
    const uS = isOpen ? uClamped : closeShape(uClamped);
    return emNear + (gapT - bNear) * uS;
}

function stepSpring(st, isOpen, totalDt, sc, feel, budSize, restGap) {
    const p = presetParams(feel);
    const d0 = budSize > 4 ? budSize : (32.0 * sc);
    const gapT = restGap > 4 ? restGap : (18.0 * sc);
    const pinchGap = Math.max(11.0 * sc, gapT * 0.75);
    const kissGap = Math.max(11.5 * sc, gapT * 0.72);

    const steps = 4;
    const dt = Math.min(0.028, Math.max(0.001, totalDt)) / steps;

    let e = st.e, ve = st.ve;
    let u = st.u, vu = st.vu;
    let br = st.bridge, vBr = st.vBridge;
    let rec = st.rec, vRec = st.vRec;
    let tear = st.tear, vTear = st.vTear;
    let sq = st.squash, vSq = st.vSquash;
    let pinched = st.pinched;
    let coalesced = st.coalesced;
    let absorbed = st.absorbed;
    let liveGap = st.lastGap;

    for (let i = 0; i < steps; i++) {
        if (isOpen) {
            // 1. Coupled translational emergence & volumetric blossom
            ve += ((1.0 - e) * p.kE - ve * p.dE) * dt;
            e += ve * dt;

            const uTarget = smooth01(0.08, 0.60, Math.max(0.0, e));
            vu += ((uTarget - u) * p.kU - vu * p.dU) * dt;
            u += vu * dt;

            liveGap = estimateGap(e, u, true, d0, gapT, sc);

            if (!pinched) {
                // Physical neck thinning driven by actual air gap (0px -> pinchGap)
                const farOut = liveGap + d0;
                const emerge = smooth01(1.5 * sc, 12.0 * sc, farOut);
                const gapStretch = smooth01(-0.5 * sc, pinchGap * 0.90, liveGap);
                // Thins continuously from 1.05 -> 0.45 -> 0.07 right up to Rayleigh-Plateau snap!
                const brTarget = 1.06 * emerge * (1.0 - 0.94 * gapStretch);
                vBr += ((brTarget - br) * 3200.0 - vBr * 110.0) * dt;
                br += vBr * dt;

                const barPull = (5.8 * sc) * emerge * (0.45 + 0.55 * gapStretch);
                vRec += ((barPull - rec) * 760.0 - vRec * 32.0) * dt;
                rec += vRec * dt;

                const tearPull = (8.4 * sc) * smooth01(-3.0 * sc, pinchGap * 0.82, liveGap);
                vTear += ((tearPull - tear) * 780.0 - vTear * 34.0) * dt;
                tear += vTear * dt;

                // Axial stretch along pull vector while tethered by liquid neck
                const sqTarget = -0.044 * gapStretch;
                vSq += ((sqTarget - sq) * 540.0 - vSq * 30.0) * dt;
                sq += vSq * dt;

                // Rayleigh-Plateau pinch-off once stretched thread reaches pinchGap (~13.5px)!
                if (liveGap >= pinchGap) {
                    pinched = true;
                    vRec -= p.pinchRecImpulse * sc;
                    vTear -= p.pinchTearImpulse * sc;
                    vSq += p.pinchSquashImpulse;
                }
            } else {
                // Midpoint snap & conical tip retraction (rNeck: +2 -> 0 -> -5)
                vBr += ((-5.1 - br) * 1050.0 - vBr * 56.0) * dt;
                br += vBr * dt;

                // Damped surface-tension ripple on parent bar rim
                vRec += (-rec * 720.0 - vRec * 24.0) * dt;
                rec += vRec * dt;

                // Damped teardrop snap-back on detached card's facing wall
                vTear += (-tear * 780.0 - vTear * 28.0) * dt;
                tear += vTear * dt;

                // Volume-preserving Q-jelly bounce on newly freed floating card
                vSq += (-sq * p.kSquash - vSq * p.dSquash) * dt;
                sq += vSq * dt;
            }
        } else {
            // CLOSING: Centripetal condensation + approach -> kiss coalescence -> slurp -> absorption wave
            vu += ((-0.035 - u) * 410.0 - vu * 37.0) * dt;
            u += vu * dt;
            if (u < 0.0) { u = 0.0; if (vu < 0.0) vu = 0.0; }

            if (!coalesced) {
                // Pull floating card toward parent bar while condensing
                const eApproach = 0.52 + 0.48 * u;
                ve += ((eApproach - e) * 380.0 - ve * 33.0) * dt;
                e += ve * dt;

                liveGap = estimateGap(e, u, false, d0, gapT, sc);

                // Pre-contact capillary reach: bar rim & incoming droplet bulge out to kiss across kissGap!
                const reach = smooth01(gapT * 0.98, kissGap, liveGap);
                const barReach = (5.4 * sc) * reach;
                const tearReach = (7.2 * sc) * reach;
                vRec += ((barReach - rec) * 920.0 - vRec * 38.0) * dt;
                rec += vRec * dt;
                vTear += ((tearReach - tear) * 960.0 - vTear * 38.0) * dt;
                tear += vTear * dt;

                const brPre = -5.0 + 4.95 * reach;
                vBr += ((brPre - br) * 2000.0 - vBr * 86.0) * dt;
                br += vBr * dt;

                vSq += ((-0.034 * reach - sq) * 560.0 - vSq * 30.0) * dt;
                sq += vSq * dt;

                if (liveGap <= kissGap) {
                    coalesced = true;
                    if (br < 0.08)
                        br = 0.08;
                }
            } else {
                // Tips kissed! Bloom C2 hourglass funnel WHILE droplet is still crossing gap (+13px -> -35px)
                const slurpGate = 1.0 - smooth01(0.0, 0.42, u);
                const eTarget = 0.62 * (1.0 - slurpGate) - 0.14 * slurpGate;
                ve += ((eTarget - e) * 460.0 - ve * 38.0) * dt;
                e += ve * dt;

                liveGap = estimateGap(e, u, false, d0, gapT, sc);

                const stillCrossing = (liveGap + d0) > 1.5 * sc;
                const brOpen = stillCrossing ? 1.05 : -5.0;
                vBr += ((brOpen - br) * 2200.0 - vBr * 90.0) * dt;
                br += vBr * dt;

                vTear += (-tear * 780.0 - vTear * 38.0) * dt;
                tear += vTear * dt;

                vSq += (-sq * 580.0 - vSq * 36.0) * dt;
                sq += vSq * dt;

                // Fire lush absorption wave right as droplet plunges across rimCoord!
                if (!absorbed && (liveGap + d0 * 0.55) <= 0.0) {
                    absorbed = true;
                    vRec += p.absorbImpulse * sc;
                }
                vRec += (-rec * 680.0 - vRec * 22.0) * dt;
                rec += vRec * dt;
            }
        }
    }

    st.e = e; st.ve = ve;
    st.u = u; st.vu = vu;
    st.bridge = Math.max(-5.2, Math.min(1.25, br)); st.vBridge = vBr;
    st.rec = rec; st.vRec = vRec;
    st.tear = tear; st.vTear = vTear;
    st.squash = sq; st.vSquash = vSq;
    st.lastGap = liveGap;
    st.pinched = pinched;
    st.coalesced = coalesced;
    st.absorbed = absorbed;

    const doneOpen = isOpen
        && pinched
        && br <= -4.85
        && Math.abs(1.0 - e) < 0.0025 && Math.abs(ve) < 0.025
        && Math.abs(1.0 - u) < 0.0025 && Math.abs(vu) < 0.025
        && Math.abs(rec) < 0.04 && Math.abs(vRec) < 0.6
        && Math.abs(tear) < 0.04 && Math.abs(vTear) < 0.6
        && Math.abs(sq) < 0.0012 && Math.abs(vSq) < 0.02;

    const doneClose = !isOpen
        && u < 0.006 && (liveGap + d0) <= -1.5 * sc
        && Math.abs(rec) < 0.04 && Math.abs(vRec) < 0.6
        && Math.abs(tear) < 0.04 && Math.abs(vTear) < 0.6;

    if (doneOpen) {
        st.e = 1.0; st.ve = 0.0;
        st.u = 1.0; st.vu = 0.0;
        st.bridge = -5.0; st.vBridge = 0.0;
        st.rec = 0.0; st.vRec = 0.0;
        st.tear = 0.0; st.vTear = 0.0;
        st.squash = 0.0; st.vSquash = 0.0;
        st.lastGap = gapT;
        return true;
    }
    if (doneClose) {
        resetClosed(st);
        return true;
    }
    return false;
}

function computeKinematics(st, isOpen, d0, anc, ctr, acr, aln, gapT, sc, glideVelAlong) {
    const e = st.e;
    const u = Math.max(0.0, st.u);
    const bNear = Math.min(13.0 * sc, gapT * 0.74);
    const cNear = -(d0 + 3.0 * sc);

    const emNear = cNear + (bNear - cNear) * e;
    const uClamped = Math.min(1.0, u);
    const uOver = u - uClamped;
    const uS = isOpen ? uClamped : closeShape(uClamped);
    const uAcrossCurve = isOpen ? (1.0 - Math.pow(1.0 - uClamped, 1.16)) : uS;

    const baseNear = emNear + (gapT - bNear) * uS;
    const baseAcross = d0 + (acr - d0) * uAcrossCurve;
    const baseAlong = d0 + (aln - d0) * uS;
    const baseCenterAlong = anc + (ctr - anc) * uS;

    // Velocity-coupled lateral glide stretch + pinch-off volume-preserving Q-jelly squash
    const gStretch = Math.min(0.042, Math.abs(glideVelAlong || 0.0) / (2500.0 * Math.max(0.75, sc)));
    const totSquash = st.squash + gStretch;
    const volScale = 1.0 + uOver * 0.42;

    const acrossMult = Math.max(0.80, volScale * (1.0 - totSquash * 0.82));
    const alongMult = Math.max(0.80, volScale * (1.0 + totSquash * 0.92));

    const finalAcross = Math.max(16.0 * sc, baseAcross * acrossMult);
    const finalAlong = Math.max(16.0 * sc, baseAlong * alongMult);
    const baseMidAcross = baseNear + baseAcross * 0.5;

    return {
        curGap: baseMidAcross - finalAcross * 0.5,
        curAcross: finalAcross,
        curAlong: finalAlong,
        curAlongC: baseCenterAlong
    };
}

function evalNeckRadius(st, restNeckR) {
    if (st.bridge > 0.0)
        return restNeckR * Math.pow(st.bridge, 0.76);
    return st.bridge;
}
