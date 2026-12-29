import QtQuick

// Lightweight Material 3 Expressive organic shape primitive.
// Uses static Canvas painting (only repaints on geometry/color/kind changes)
// to avoid spawning heavy Shape CurveRenderer nodes across widget lists.
Canvas {
    id: root

    // "scallop8" | "scallop10" | "scallop12" | "clover" | "burst" | "arch" | "pill" | "squircle"
    property string shapeKind: "scallop8"
    property color fillColor: "#6750A4"
    property color strokeColor: "transparent"
    property real strokeWidth: 0
    property real lobeDepth: 0.085
    property real rotationDeg: 0

    renderStrategy: Canvas.Cooperative
    antialiasing: true

    onShapeKindChanged: requestPaint()
    onFillColorChanged: requestPaint()
    onStrokeColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onLobeDepthChanged: requestPaint()
    onRotationDegChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        ctx.reset();
        ctx.clearRect(0, 0, w, h);
        if (w <= 2 || h <= 2)
            return;

        const pad = strokeWidth > 0 ? (strokeWidth * 0.5 + 1) : 0.5;
        const cx = w * 0.5;
        const cy = h * 0.5;
        const rx = Math.max(2, cx - pad);
        const ry = Math.max(2, cy - pad);
        const baseR = Math.min(rx, ry);

        ctx.save();
        if (rotationDeg !== 0) {
            ctx.translate(cx, cy);
            ctx.rotate(rotationDeg * Math.PI / 180);
            ctx.translate(-cx, -cy);
        }

        ctx.beginPath();
        if (shapeKind === "pill") {
            const r = Math.min(rx, ry);
            const x0 = pad, y0 = pad, bw = w - pad * 2, bh = h - pad * 2;
            ctx.roundedRect(x0, y0, bw, bh, r, r);
        } else if (shapeKind === "squircle") {
            const r = Math.min(rx, ry) * 0.58;
            const x0 = pad, y0 = pad, bw = w - pad * 2, bh = h - pad * 2;
            ctx.roundedRect(x0, y0, bw, bh, r, r);
        } else if (shapeKind === "arch") {
            const x0 = pad, y0 = pad, bw = w - pad * 2, bh = h - pad * 2;
            const botR = Math.min(bw, bh) * 0.18;
            const topR = Math.min(bw * 0.5, Math.max(2, bh - botR));
            ctx.moveTo(x0, y0 + topR);
            ctx.arc(cx, y0 + topR, topR, Math.PI, 0, false);
            ctx.lineTo(x0 + bw, y0 + bh - botR);
            ctx.quadraticCurveTo(x0 + bw, y0 + bh, x0 + bw - botR, y0 + bh);
            ctx.lineTo(x0 + botR, y0 + bh);
            ctx.quadraticCurveTo(x0, y0 + bh, x0, y0 + bh - botR);
            ctx.closePath();
        } else {
            let lobes = 8;
            let amp = lobeDepth;
            let power = 1.0;
            if (shapeKind === "scallop10") {
                lobes = 10;
                amp = lobeDepth * 0.85;
            } else if (shapeKind === "scallop12") {
                lobes = 12;
                amp = lobeDepth * 0.72;
            } else if (shapeKind === "clover") {
                lobes = 4;
                amp = Math.max(0.11, lobeDepth * 1.45);
                power = 0.88;
            } else if (shapeKind === "burst") {
                lobes = 12;
                amp = Math.max(0.10, lobeDepth * 1.25);
                power = 1.35;
            }
            const steps = Math.max(72, lobes * 14);
            const meanR = baseR * (1.0 - amp);
            const deltaR = baseR * amp;
            for (let i = 0; i <= steps; i++) {
                const theta = (i / steps) * Math.PI * 2;
                const rawWave = Math.cos(lobes * theta);
                const shaped = rawWave >= 0
                    ? Math.pow(rawWave, power)
                    : -Math.pow(-rawWave, power);
                const r = meanR + deltaR * shaped;
                const px = cx + Math.cos(theta) * r;
                const py = cy + Math.sin(theta) * r;
                if (i === 0)
                    ctx.moveTo(px, py);
                else
                    ctx.lineTo(px, py);
            }
            ctx.closePath();
        }

        ctx.fillStyle = fillColor;
        ctx.fill();
        if (strokeWidth > 0 && strokeColor.a > 0) {
            ctx.lineWidth = strokeWidth;
            ctx.strokeStyle = strokeColor;
            ctx.stroke();
        }
        ctx.restore();
    }
}
