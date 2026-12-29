import QtQuick

// Material 3 Expressive wavy / squiggly divider & progress indicator.
// Static by default (zero frame cost); when `animated: true` and `visible`,
// smoothly flows the wave phase at a gentle pace for active playback / focus timers.
Canvas {
    id: root

    property real progress: 1.0           // 0..1 (1.0 = full wavy divider)
    property color activeColor: "#6750A4"
    property color trackColor: Qt.rgba(0.4, 0.31, 0.64, 0.22)
    property real strokeWidth: 3.0
    property real amplitude: 3.2
    property real wavelength: 16.0
    property bool animated: false
    property real phase: 0.0

    implicitHeight: Math.max(10, Math.ceil((amplitude + strokeWidth) * 2 + 2))
    renderStrategy: Canvas.Cooperative
    antialiasing: true

    onProgressChanged: requestPaint()
    onActiveColorChanged: requestPaint()
    onTrackColorChanged: requestPaint()
    onStrokeWidthChanged: requestPaint()
    onAmplitudeChanged: requestPaint()
    onWavelengthChanged: requestPaint()
    onPhaseChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    Timer {
        interval: 45
        repeat: true
        running: root.animated && root.visible && root.opacity > 0.01 && root.progress > 0.01
        onTriggered: root.phase = (root.phase + 0.16) % (Math.PI * 2)
    }

    onPaint: {
        const ctx = getContext("2d");
        const w = width;
        const h = height;
        ctx.reset();
        ctx.clearRect(0, 0, w, h);
        if (w <= 4 || h <= 2)
            return;

        const pad = Math.max(2, strokeWidth * 0.6);
        const usableW = Math.max(1, w - pad * 2);
        const p = Math.max(0, Math.min(1, progress));
        const splitX = pad + usableW * p;
        const midY = h * 0.5;
        const amp = Math.min(amplitude, Math.max(1.2, (h - strokeWidth) * 0.42));
        const wl = Math.max(8, wavelength);

        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.lineWidth = strokeWidth;

        // Inactive straight track on the right
        if (p < 0.995) {
            const trackStart = p > 0.01 ? Math.min(w - pad, splitX + strokeWidth * 1.4) : pad;
            if (trackStart < w - pad) {
                ctx.beginPath();
                ctx.moveTo(trackStart, midY);
                ctx.lineTo(w - pad, midY);
                ctx.strokeStyle = trackColor;
                ctx.stroke();
            }
        }

        // Active wavy stroke on the left
        if (p > 0.005) {
            ctx.beginPath();
            const step = 2;
            const endX = Math.max(pad + 1, splitX);
            for (let x = pad; x <= endX; x += step) {
                const t = ((x - pad) / wl) * Math.PI * 2 - phase;
                const y = midY + Math.sin(t) * amp;
                if (x === pad)
                    ctx.moveTo(x, y);
                else
                    ctx.lineTo(x, y);
            }
            const endT = ((endX - pad) / wl) * Math.PI * 2 - phase;
            ctx.lineTo(endX, midY + Math.sin(endT) * amp);
            ctx.strokeStyle = activeColor;
            ctx.stroke();
        }
    }
}
