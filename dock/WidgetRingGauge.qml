import QtQuick

// Lightweight, anti-aliased rounded-cap circular progress gauge.
// Repaints strictly on value/color/size change (0 idle frames; RenderControl-friendly).
Item {
    id: root

    property real value: 0.0
    property color accentColor: Theme.accent
    property real trackAlpha: 0.18
    property real strokeWidth: 7
    property string centerText: ""
    property string centerSubText: ""
    property int centerPixelSize: Math.max(12, Math.round(Math.min(width, height) * 0.23))
    property int subPixelSize: Math.max(9, Math.round(Math.min(width, height) * 0.13))

    implicitWidth: 80
    implicitHeight: 80

    readonly property real clampedValue: Math.max(0, Math.min(1, isFinite(value) ? value : 0))

    onClampedValueChanged: ringCanvas.requestPaint()
    onAccentColorChanged: ringCanvas.requestPaint()
    onStrokeWidthChanged: ringCanvas.requestPaint()
    onTrackAlphaChanged: ringCanvas.requestPaint()

    Canvas {
        id: ringCanvas
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const sz = Math.min(width, height);
            if (sz <= 4)
                return;
            const sw = Math.max(2, Math.min(root.strokeWidth, sz * 0.24));
            const cx = width * 0.5;
            const cy = height * 0.5;
            const r = (sz - sw) * 0.5 - 1;
            if (r <= 1)
                return;

            const c = root.accentColor;

            // Tinted full track (harmonized with active accent at ~18% opacity)
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
            ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, root.trackAlpha);
            ctx.lineWidth = sw;
            ctx.lineCap = "round";
            ctx.stroke();

            // Active progress arc starting at 12 o'clock
            if (root.clampedValue > 0.002) {
                const start = -Math.PI * 0.5;
                const end = start + Math.PI * 2 * root.clampedValue;
                ctx.beginPath();
                ctx.arc(cx, cy, r, start, end, false);
                ctx.strokeStyle = c;
                ctx.lineWidth = sw;
                ctx.lineCap = "round";
                ctx.stroke();
            }
        }
    }

    Column {
        anchors.centerIn: parent
        spacing: 1
        visible: root.centerText !== "" || root.centerSubText !== ""

        Text {
            visible: root.centerText !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.centerText
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: root.centerPixelSize
            font.weight: Font.Bold
            lineHeight: 0.96
            renderType: Text.QtRendering
        }

        Text {
            visible: root.centerSubText !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.centerSubText
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: root.subPixelSize
            font.weight: Font.Medium
            renderType: Text.QtRendering
        }
    }
}
