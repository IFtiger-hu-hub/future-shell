import QtQuick

// Smooth mouse-wheel scrolling for a Flickable / ListView / GridView.
// Wheel notches ease toward an accumulated target instead of jumping;
// touchpads (pixel deltas) keep their native 1:1 kinetic feel.
//
//   GridView { id: g; SmoothWheel { flick: g } }
WheelHandler {
    id: sw

    property Flickable flick: null
    property real stepPx: 132
    property int duration: 320
    property real goal: 0

    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    target: null

    function bounds() {
        const f = flick;
        const minY = f.originY - f.topMargin;
        const maxY = f.originY + f.contentHeight + f.bottomMargin - f.height;
        return { min: minY, max: Math.max(minY, maxY) };
    }

    onWheel: event => {
        const f = sw.flick;
        if (!f || f.contentHeight <= f.height + 1) {
            event.accepted = false;
            return;
        }
        const b = sw.bounds();
        if (f.flicking)
            f.cancelFlick();
        if (event.pixelDelta.y !== 0 && Math.abs(event.angleDelta.y) % 120 !== 0) {
            // Touchpad: follow the fingers directly.
            anim.stop();
            f.contentY = Math.max(b.min, Math.min(b.max, f.contentY - event.pixelDelta.y));
            sw.goal = f.contentY;
            event.accepted = true;
            return;
        }
        const dy = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
        if (dy === 0)
            return;
        const base = anim.running ? sw.goal : f.contentY;
        const next = Math.max(b.min, Math.min(b.max, base - (dy / 120) * sw.stepPx));
        if (Math.abs(next - f.contentY) < 0.5 && !anim.running) {
            event.accepted = true;
            return;
        }
        sw.goal = next;
        anim.stop();
        anim.from = f.contentY;
        anim.to = next;
        anim.start();
        event.accepted = true;
    }

    property NumberAnimation anim: NumberAnimation {
        target: sw.flick
        property: "contentY"
        duration: sw.duration
        easing.type: Easing.OutCubic
    }

    property Connections dragWatch: Connections {
        target: sw.flick
        function onDraggingChanged() {
            if (sw.flick && sw.flick.dragging)
                sw.anim.stop();
        }
    }
}
