import QtQuick
import "../theme"

Item {
    id: lsi
    property int count: 2
    property int activeIndex: 0
    property real spacing: 2
    property real pillRadius: -1
    property color pillColor: ThemeState.m3primary

    readonly property real slotW: count > 0 ? Math.max(8, (width - spacing * (count - 1)) / count) : width
    readonly property real targetX: activeIndex * (slotW + spacing)

    property real leadX: targetX
    property real leadVel: 0
    property real trailX: targetX
    property real trailVel: 0
    property bool moving: false
    property bool settledLayout: false

    onTargetXChanged: {
        if (!settledLayout || width <= 12) {
            leadX = targetX;
            trailX = targetX;
            moving = false;
            return;
        }
        moving = true;
    }

    onWidthChanged: {
        if (width > 12 && !settledLayout) {
            leadX = targetX;
            trailX = targetX;
            moving = false;
            settledLayout = true;
        } else if (!moving) {
            leadX = targetX;
            trailX = targetX;
        }
    }

    FrameAnimation {
        running: lsi.moving
        onTriggered: {
            const dt = Math.min(0.032, Math.max(0.001, frameTime));
            const tx = lsi.targetX;

            // Dual spring: faster leader + lagging liquid tail (liquid-gooey Move feel)
            const aLead = (tx - lsi.leadX) * 340.0 - lsi.leadVel * 27.5;
            lsi.leadVel += aLead * dt;
            lsi.leadX += lsi.leadVel * dt;

            const aTrail = (tx - lsi.trailX) * 200.0 - lsi.trailVel * 22.0;
            lsi.trailVel += aTrail * dt;
            lsi.trailX += lsi.trailVel * dt;

            if (Math.abs(tx - lsi.leadX) < 0.25 && Math.abs(lsi.leadVel) < 1.0
                && Math.abs(tx - lsi.trailX) < 0.25 && Math.abs(lsi.trailVel) < 1.0) {
                lsi.leadX = tx;
                lsi.trailX = tx;
                lsi.leadVel = 0;
                lsi.trailVel = 0;
                lsi.moving = false;
            }
        }
    }

    // Crisp static pill when at rest (strictly concentric pillRadius when provided)
    Rectangle {
        visible: !lsi.moving
        x: lsi.targetX
        y: 0
        width: lsi.slotW
        height: parent.height
        radius: lsi.pillRadius > 0 ? Math.min(height * 0.5, lsi.pillRadius) : (height * 0.5)
        color: lsi.pillColor
    }

    // Stretched zero-FBO liquid Move capsule bridging trailX -> leadX
    Rectangle {
        visible: lsi.moving
        readonly property real minX: Math.min(lsi.leadX, lsi.trailX)
        readonly property real maxX: Math.max(lsi.leadX, lsi.trailX) + lsi.slotW
        readonly property real stretch: Math.abs(lsi.leadX - lsi.trailX)
        readonly property real squish: Math.min(lsi.height * 0.16, stretch * 0.03)
        x: minX
        y: squish * 0.5
        width: Math.max(lsi.slotW, maxX - minX)
        height: Math.max(8, lsi.height - squish)
        radius: lsi.pillRadius > 0 ? Math.min(height * 0.5, lsi.pillRadius) : (height * 0.5)
        color: lsi.pillColor
    }
}
