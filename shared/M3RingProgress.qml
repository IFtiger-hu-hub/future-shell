import QtQuick

// Material 3 Expressive circular progress ring (continuous or segmented dashes).
Canvas {
    id: root

    property real progress: 0.75          // 0..1
    property int segments: 0              // 0 = continuous ring, >0 = segmented ring (e.g. 12)
    property real strokeWidth: 9
    property color activeColor: "#00A6A6"
    property color trackColor: Qt.rgba(0, 0.65, 0.65, 0.18)

    renderStrategy: Canvas.Cooperative
    antialiasing: true

    onProgressChanged: requestPaint()
    onSegmentsChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onActiveColorChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        ctx.reset();
        ctx.clearRect(0, 0, w, h);
        if (w <= 8 || h <= 8)
            return;

        const cx = w * 0.5;
        const cy = h * 0.5;
        const r = Math.max(4, Math.min(w, h) * 0.5 - strokeWidth * 0.5 - 2);
        const p = Math.max(0, Math.min(1, progress));
        const startBase = -Math.PI * 0.5;

        ctx.lineWidth = strokeWidth;
        ctx.lineCap = "round";

        if (segments > 0) {
            const n = segments;
            const step = (Math.PI * 2) / n;
            const gap = Math.min(step * 0.36, (strokeWidth * 1.15) / Math.max(12, r));
            const arcSpan = Math.max(0.05, step - gap);
            const activeCount = Math.round(p * n);
            for (let i = 0; i < n; i++) {
                const a0 = startBase + i * step + gap * 0.5;
                const a1 = a0 + arcSpan;
                ctx.beginPath();
                ctx.arc(cx, cy, r, a0, a1, false);
                ctx.strokeStyle = i < activeCount ? activeColor : trackColor;
                ctx.stroke();
            }
        } else {
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
            ctx.strokeStyle = trackColor;
            ctx.stroke();

            if (p > 0.004) {
                ctx.beginPath();
                ctx.arc(cx, cy, r, startBase, startBase + Math.PI * 2 * p, false);
                ctx.strokeStyle = activeColor;
                ctx.stroke();
            }
        }
    }
}
