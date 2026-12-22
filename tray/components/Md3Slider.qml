import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "../theme"

Item {
    id: root

    property string icon: "light_mode"
    property real value: 0.5
    property string label: ""
    property bool iconClickable: false
    property int throttleMs: 45
    property real topRadius: ThemeState.sc(18)
    property real bottomRadius: ThemeState.sc(18)

    signal moved(real newValue)
    signal iconClicked()

    implicitHeight: ThemeState.sc(58)
    height: ThemeState.sc(58)

    readonly property real _extClamped: Math.max(0, Math.min(1, isNaN(value) ? 0.5 : value))
    property real liveRatio: _extClamped
    property bool _holdExternal: false

    // During pointer drag (and short 220ms post-release settle window), UI tracks liveRatio at display rate
    // so slower hardware/DBus feedback never pulls the thumb backwards.
    readonly property real clamped: (dragArea.pressed || _holdExternal) ? liveRatio : _extClamped
    readonly property int pct: Math.round(clamped * 100)
    readonly property bool dragging: dragArea.pressed

    on_ExtClampedChanged: {
        if (!dragArea.pressed && !_holdExternal)
            liveRatio = _extClamped;
    }

    Timer {
        id: extHoldTimer
        interval: 220
        repeat: false
        onTriggered: {
            root._holdExternal = false;
            root.liveRatio = root._extClamped;
        }
    }

    // Leading + trailing throttle for hardware writes (DBus / DDC-CI / PipeWire)
    property real _pendingEmit: -1
    property bool _throttleActive: false

    Timer {
        id: emitThrottleTimer
        interval: root.throttleMs
        repeat: false
        onTriggered: {
            if (root._pendingEmit >= 0) {
                const v = root._pendingEmit;
                root._pendingEmit = -1;
                root.moved(v);
                emitThrottleTimer.restart();
            } else {
                root._throttleActive = false;
            }
        }
    }

    function scheduleMoved(v, immediate) {
        const c = Math.max(0, Math.min(1, v));
        liveRatio = c;
        _holdExternal = true;
        extHoldTimer.restart();
        if (immediate || !_throttleActive) {
            _pendingEmit = -1;
            _throttleActive = true;
            emitThrottleTimer.restart();
            root.moved(c);
        } else {
            _pendingEmit = c;
        }
    }

    // Liquid Move velocity spring state (tails behind dragged handle to form a stretched teardrop)
    property real tailRatio: clamped
    property real tailVel: 0
    property bool gooMoving: false

    onClampedChanged: {
        if (Math.abs(clamped - tailRatio) > 0.002)
            gooMoving = true;
    }

    onDraggingChanged: {
        if (dragging || Math.abs(clamped - tailRatio) > 0.002)
            gooMoving = true;
    }

    FrameAnimation {
        running: root.gooMoving || root.dragging
        onTriggered: {
            const dt = Math.min(0.032, Math.max(0.001, frameTime));
            const target = root.clamped;
            const stiffness = 210.0;
            const damping = 21.0;
            const accel = (target - root.tailRatio) * stiffness - root.tailVel * damping;
            root.tailVel += accel * dt;
            root.tailRatio += root.tailVel * dt;

            if (!root.dragging && Math.abs(target - root.tailRatio) < 0.002 && Math.abs(root.tailVel) < 0.005) {
                root.tailRatio = target;
                root.tailVel = 0;
                root.gooMoving = false;
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topRadius
        topRightRadius: root.topRadius
        bottomLeftRadius: root.bottomRadius
        bottomRightRadius: root.bottomRadius
        color: ThemeState.tileBg
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: ThemeState.sc(8)
        anchors.rightMargin: ThemeState.sc(12)
        spacing: ThemeState.sc(10)

        Rectangle {
            id: iconBox
            readonly property real tlR: Math.max(ThemeState.sc(6), root.topRadius - ThemeState.sc(8))
            readonly property real blR: Math.max(ThemeState.sc(6), root.bottomRadius - ThemeState.sc(8))
            Layout.preferredWidth: ThemeState.sc(40)
            Layout.preferredHeight: ThemeState.sc(40)
            topLeftRadius: tlR
            bottomLeftRadius: blR
            topRightRadius: ThemeState.sc(10)
            bottomRightRadius: ThemeState.sc(10)
            color: root.clamped > 0.01 ? ThemeState.m3primaryContainer : ThemeState.wellInCardBg

            Md3Icon {
                anchors.centerIn: parent
                name: root.icon
                size: ThemeState.sc(19)
                fill: root.clamped > 0.01 ? 1.0 : 0.0
                color: root.clamped > 0.01 ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
            }

            Md3StateLayer {
                visible: root.iconClickable
                topLeftRadius: iconBox.topLeftRadius
                topRightRadius: iconBox.topRightRadius
                bottomLeftRadius: iconBox.bottomLeftRadius
                bottomRightRadius: iconBox.bottomRightRadius
                stateColor: root.clamped > 0.01 ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                onClicked: root.iconClicked()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: ThemeState.sc(4)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: root.label
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(12)
                    font.weight: Font.Medium
                    color: ThemeState.m3onSurface
                    elide: Text.ElideRight
                }
                Text {
                    text: root.pct + "%"
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(12)
                    font.weight: Font.DemiBold
                    color: ThemeState.m3primary
                }
            }

            Item {
                id: trackBox
                Layout.fillWidth: true
                Layout.preferredHeight: ThemeState.sc(22)

                readonly property real handleW: ThemeState.sc(4)
                readonly property real gap: ThemeState.sc(5)
                readonly property real padX: ThemeState.sc(12)
                readonly property real usableW: Math.max(8, width - handleW - gap * 2)
                readonly property real filledW: Math.max(ThemeState.sc(6), usableW * root.clamped)

                readonly property real lagDeltaPx: (root.clamped - root.tailRatio) * usableW
                readonly property bool showGooMove: root.dragging || Math.abs(lagDeltaPx) > 1.2
                readonly property real headCenterX: Math.max(ThemeState.sc(9), Math.min(width - ThemeState.sc(9), filledW + gap + handleW * 0.5))
                readonly property real tailCenterX: Math.max(ThemeState.sc(9), Math.min(width - ThemeState.sc(9), headCenterX - lagDeltaPx * 0.85))
                readonly property real stretchExtra: Math.min(ThemeState.sc(18), Math.abs(lagDeltaPx) * 0.45)

                // Stationary crisp M3 Expressive unfilled track
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: ThemeState.sc(14)
                    radius: height * 0.5
                    color: ThemeState.m3secondaryContainer

                    Rectangle {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: ThemeState.sc(5)
                        width: ThemeState.sc(4)
                        height: ThemeState.sc(4)
                        radius: width * 0.5
                        color: ThemeState.m3primary
                    }
                }

                // Crisp resting M3 Expressive bar + vertical pill stop-gap thumb (0 GPU cost)
                Item {
                    anchors.fill: parent
                    visible: !trackBox.showGooMove

                    Rectangle {
                        id: filledRect
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: trackBox.filledW
                        height: ThemeState.sc(14)
                        topLeftRadius: height * 0.5
                        bottomLeftRadius: height * 0.5
                        topRightRadius: ThemeState.sc(3.5)
                        bottomRightRadius: ThemeState.sc(3.5)
                        color: ThemeState.m3primary
                    }

                    Rectangle {
                        anchors.left: filledRect.right
                        anchors.leftMargin: trackBox.gap
                        anchors.verticalCenter: parent.verticalCenter
                        width: trackBox.handleW
                        height: ThemeState.sc(20)
                        radius: width * 0.5
                        color: ThemeState.m3primary
                    }
                }

                // Zero-FBO analytical CurveRenderer teardrop droplet when dragging
                Item {
                    id: vectorDragLayer
                    visible: trackBox.showGooMove && trackBox.width > 12
                    anchors.fill: parent

                    readonly property real pinchEdge: Math.max(ThemeState.sc(8), Math.min(trackBox.headCenterX, trackBox.tailCenterX) - ThemeState.sc(10))

                    // Pinched filled track
                    Rectangle {
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: vectorDragLayer.pinchEdge
                        height: ThemeState.sc(11)
                        radius: height * 0.5
                        color: ThemeState.m3primary
                    }

                    // Velocity teardrop handle + trailing liquid droplet bridge (lazy-loaded only while dragging)
                    Loader {
                        active: vectorDragLayer.visible
                        x: -trackBox.padX
                        anchors.verticalCenter: parent.verticalCenter
                        width: trackBox.width + trackBox.padX * 2
                        height: ThemeState.sc(32)

                        sourceComponent: Shape {
                            id: dropShape
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            readonly property string dropPath: {
                                const cy = height * 0.5;
                                const headRx = Math.max(ThemeState.sc(7), (ThemeState.sc(15) + trackBox.stretchExtra) * 0.5);
                                const headRy = (root.dragging ? ThemeState.sc(20) : ThemeState.sc(17)) * 0.5;
                                const hx = trackBox.padX + trackBox.headCenterX;
                                const tx = trackBox.padX + trackBox.tailCenterX;
                                const dx = hx - tx;
                                const adx = Math.abs(dx);
                                if (adx < 2.0) {
                                    const k = 0.5523;
                                    return "M " + (hx - headRx).toFixed(2) + " " + cy.toFixed(2)
                                        + " C " + (hx - headRx).toFixed(2) + " " + (cy - headRy * k).toFixed(2) + ", " + (hx - headRx * k).toFixed(2) + " " + (cy - headRy).toFixed(2) + ", " + hx.toFixed(2) + " " + (cy - headRy).toFixed(2)
                                        + " C " + (hx + headRx * k).toFixed(2) + " " + (cy - headRy).toFixed(2) + ", " + (hx + headRx).toFixed(2) + " " + (cy - headRy * k).toFixed(2) + ", " + (hx + headRx).toFixed(2) + " " + cy.toFixed(2)
                                        + " C " + (hx + headRx).toFixed(2) + " " + (cy + headRy * k).toFixed(2) + ", " + (hx + headRx * k).toFixed(2) + " " + (cy + headRy).toFixed(2) + ", " + hx.toFixed(2) + " " + (cy + headRy).toFixed(2)
                                        + " C " + (hx - headRx * k).toFixed(2) + " " + (cy + headRy).toFixed(2) + ", " + (hx - headRx).toFixed(2) + " " + (cy + headRy * k).toFixed(2) + ", " + (hx - headRx).toFixed(2) + " " + cy.toFixed(2)
                                        + " Z";
                                }
                                // Teardrop stretching toward tail
                                const dir = dx >= 0 ? 1 : -1;
                                const frontX = hx + dir * headRx * 0.85;
                                const tailR = Math.max(ThemeState.sc(4.5), Math.min(headRy * 0.85, ThemeState.sc(6.5) + adx * 0.08));
                                const backX = tx - dir * tailR;
                                const span = Math.abs(frontX - backX);
                                const domeC = frontX - dir * Math.min(span * 0.34, headRx * 0.85);
                                const k = 0.5523;
                                return "M " + backX.toFixed(2) + " " + cy.toFixed(2)
                                    + " C " + backX.toFixed(2) + " " + (cy - tailR * k).toFixed(2) + ", " + (tx - dir * tailR * 0.3).toFixed(2) + " " + (cy - tailR).toFixed(2) + ", " + (tx + dir * Math.min(span * 0.25, tailR)).toFixed(2) + " " + (cy - Math.max(3, tailR * 0.65)).toFixed(2)
                                    + " C " + (hx - dir * headRx * 0.95).toFixed(2) + " " + (cy - headRy).toFixed(2) + ", " + domeC.toFixed(2) + " " + (cy - headRy).toFixed(2) + ", " + hx.toFixed(2) + " " + (cy - headRy).toFixed(2)
                                    + " C " + (hx + dir * headRx * k).toFixed(2) + " " + (cy - headRy).toFixed(2) + ", " + frontX.toFixed(2) + " " + (cy - headRy * k).toFixed(2) + ", " + frontX.toFixed(2) + " " + cy.toFixed(2)
                                    + " C " + frontX.toFixed(2) + " " + (cy + headRy * k).toFixed(2) + ", " + (hx + dir * headRx * k).toFixed(2) + " " + (cy + headRy).toFixed(2) + ", " + hx.toFixed(2) + " " + (cy + headRy).toFixed(2)
                                    + " C " + domeC.toFixed(2) + " " + (cy + headRy).toFixed(2) + ", " + (hx - dir * headRx * 0.95).toFixed(2) + " " + (cy + headRy).toFixed(2) + ", " + (tx + dir * Math.min(span * 0.25, tailR)).toFixed(2) + " " + (cy + Math.max(3, tailR * 0.65)).toFixed(2)
                                    + " C " + (tx - dir * tailR * 0.3).toFixed(2) + " " + (cy + tailR).toFixed(2) + ", " + backX.toFixed(2) + " " + (cy + tailR * k).toFixed(2) + ", " + backX.toFixed(2) + " " + cy.toFixed(2)
                                    + " Z";
                            }

                            ShapePath {
                                fillColor: ThemeState.m3primary
                                strokeColor: "transparent"
                                strokeWidth: 0
                                PathSvg { path: dropShape.dropPath }
                            }
                        }
                    }
                }

                MouseArea {
                    id: dragArea
                    anchors.fill: parent
                    anchors.topMargin: -ThemeState.sc(4)
                    anchors.bottomMargin: -ThemeState.sc(4)
                    cursorShape: Qt.PointingHandCursor

                    function ratioForX(mx) {
                        return Math.max(0, Math.min(1, (mx - trackBox.handleW / 2) / Math.max(1, trackBox.width - trackBox.handleW)));
                    }

                    onPressed: mouse => root.scheduleMoved(ratioForX(mouse.x), true)
                    onPositionChanged: mouse => {
                        if (pressed)
                            root.scheduleMoved(ratioForX(mouse.x), false);
                    }
                    onReleased: mouse => root.scheduleMoved(ratioForX(mouse.x), true)
                    onCanceled: {
                        if (root._pendingEmit >= 0) {
                            const v = root._pendingEmit;
                            root._pendingEmit = -1;
                            root.moved(v);
                        }
                    }
                    onWheel: wheel => {
                        const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                        root.scheduleMoved(Math.max(0, Math.min(1, root.clamped + step)), false);
                    }
                }
            }
        }
    }
}
