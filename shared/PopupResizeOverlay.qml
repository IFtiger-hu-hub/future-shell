import QtQuick
import "../tray/theme"

// Shared interactive edge & 4-corner drag-to-resize overlay for liquid-meniscus popups
// (used by both Dock `CellSplitPopup` and Tray `Md3CellSplitHost`).
// Double-clicking any edge/corner handle resets the popup back to its default size.
Item {
    id: root
    anchors.fill: parent

    property bool active: false
    property real panelX: 0
    property real panelY: 0
    property real panelW: 360
    property real panelH: 360
    property real panelRadius: 26
    property string barEdge: "bottom"     // "bottom" | "top" | "left" | "right"
    property real anchorAlong: 400
    property real minWidth: 300
    property real minHeight: 280
    property real maxWidth: 960
    property real maxHeight: 860
    property bool hasCustomSize: false
    property color accentColor: ThemeState.m3primary

    property bool resizing: false
    property int activeSideX: 0
    property int activeSideY: 0
    property real liveW: panelW
    property real liveH: panelH

    signal resizeStarted()
    signal resizeUpdated(real newWidth, real newHeight)
    signal resizeCommitted(real finalWidth, real finalHeight)
    signal resizeReset()

    visible: active && panelW > 40 && panelH > 40

    property real _startMx: 0
    property real _startMy: 0
    property real _origW: 360
    property real _origH: 360
    property real _origLeft: 0
    property real _origRight: 360
    property real _origTop: 0
    property real _origBottom: 360
    property bool _didDrag: false

    readonly property bool anyHandleHovered: topEdgeMouse.containsMouse
        || bottomEdgeMouse.containsMouse
        || leftEdgeMouse.containsMouse
        || rightEdgeMouse.containsMouse
        || tlCornerMouse.containsMouse
        || trCornerMouse.containsMouse
        || blCornerMouse.containsMouse
        || brCornerMouse.containsMouse

    function _beginDrag(localItem, mouseX, mouseY, sx, sy) {
        const pt = localItem.mapToItem(root, mouseX, mouseY);
        _startMx = pt.x;
        _startMy = pt.y;
        _origW = root.panelW;
        _origH = root.panelH;
        _origLeft = root.panelX;
        _origRight = root.panelX + root.panelW;
        _origTop = root.panelY;
        _origBottom = root.panelY + root.panelH;
        liveW = _origW;
        liveH = _origH;
        activeSideX = sx;
        activeSideY = sy;
        _didDrag = false;
        resizing = true;
        root.resizeStarted();
    }

    function _stepDrag(localItem, mouseX, mouseY) {
        if (!resizing)
            return;
        const pt = localItem.mapToItem(root, mouseX, mouseY);
        const dx = pt.x - _startMx;
        const dy = pt.y - _startMy;
        const hostW = Math.max(320, root.width);
        const hostH = Math.max(280, root.height);
        const horizBar = (root.barEdge === "bottom" || root.barEdge === "top");
        const margin = 12;

        let nextW = _origW;
        let nextH = _origH;

        if (activeSideX !== 0) {
            if (horizBar) {
                const ancX = root.anchorAlong;
                if (activeSideX > 0) {
                    const wantR = Math.min(hostW - margin, _origRight + dx);
                    if (_origRight >= hostW - margin - 1.5 && (ancX + _origW * 0.5) > (hostW - margin)) {
                        nextW = _origW + dx;
                    } else {
                        const wSym = 2.0 * (wantR - ancX);
                        const wClamped = wantR - margin;
                        nextW = (ancX - wSym * 0.5 < margin) ? wClamped : wSym;
                    }
                } else {
                    const wantL = Math.max(margin, _origLeft + dx);
                    if (_origLeft <= margin + 1.5 && (ancX - _origW * 0.5) < margin) {
                        nextW = _origW - dx;
                    } else {
                        const wSym = 2.0 * (ancX - wantL);
                        const wClamped = (hostW - margin) - wantL;
                        nextW = (ancX + wSym * 0.5 > hostW - margin) ? wClamped : wSym;
                    }
                }
            } else {
                nextW = _origW + (activeSideX > 0 ? dx : -dx);
            }
        }

        if (activeSideY !== 0) {
            if (!horizBar) {
                const ancY = root.anchorAlong;
                if (activeSideY > 0) {
                    const wantB = Math.min(hostH - margin, _origBottom + dy);
                    if (_origBottom >= hostH - margin - 1.5 && (ancY + _origH * 0.5) > (hostH - margin)) {
                        nextH = _origH + dy;
                    } else {
                        const hSym = 2.0 * (wantB - ancY);
                        const hClamped = wantB - margin;
                        nextH = (ancY - hSym * 0.5 < margin) ? hClamped : hSym;
                    }
                } else {
                    const wantT = Math.max(margin, _origTop + dy);
                    if (_origTop <= margin + 1.5 && (ancY - _origH * 0.5) < margin) {
                        nextH = _origH - dy;
                    } else {
                        const hSym = 2.0 * (ancY - wantT);
                        const hClamped = (hostH - margin) - wantT;
                        nextH = (ancY + hSym * 0.5 > hostH - margin) ? hClamped : hSym;
                    }
                }
            } else {
                nextH = _origH + (activeSideY > 0 ? dy : -dy);
            }
        }

        const clampedW = Math.round(Math.max(root.minWidth, Math.min(root.maxWidth, nextW)));
        const clampedH = Math.round(Math.max(root.minHeight, Math.min(root.maxHeight, nextH)));
        if (clampedW !== liveW || clampedH !== liveH) {
            _didDrag = true;
            liveW = clampedW;
            liveH = clampedH;
            root.resizeUpdated(clampedW, clampedH);
        }
    }

    function _finishDrag() {
        if (!resizing)
            return;
        const fw = liveW;
        const fh = liveH;
        const moved = _didDrag;
        resizing = false;
        activeSideX = 0;
        activeSideY = 0;
        _didDrag = false;
        if (moved)
            root.resizeCommitted(fw, fh);
    }

    function _cancelDrag() {
        if (!resizing)
            return;
        resizing = false;
        activeSideX = 0;
        activeSideY = 0;
        _didDrag = false;
    }

    // Visual subtle border highlight & corner grip anchored to the live popup frame
    Item {
        id: frameBox
        x: Math.round(root.panelX)
        y: Math.round(root.panelY)
        width: Math.round(root.panelW)
        height: Math.round(root.panelH)

        // Subtle accent border feedback when hovering resize handles or actively resizing
        Rectangle {
            visible: root.resizing || root.anyHandleHovered
            anchors.fill: parent
            radius: root.panelRadius
            color: "transparent"
            border.width: root.resizing ? 2 : 1.5
            border.color: root.accentColor
            opacity: root.resizing ? 0.85 : 0.42
        }

        // Subtle free-corner diagonal resize grip lines
        Canvas {
            id: gripCanvas
            readonly property bool placeLeft: root.barEdge === "right"
            readonly property bool placeTop: root.barEdge === "bottom"
            anchors.bottom: placeTop ? undefined : parent.bottom
            anchors.top: placeTop ? parent.top : undefined
            anchors.right: placeLeft ? undefined : parent.right
            anchors.left: placeLeft ? parent.left : undefined
            anchors.margins: 7
            width: 15
            height: 15
            opacity: (root.resizing || tlCornerMouse.containsMouse || trCornerMouse.containsMouse || brCornerMouse.containsMouse || blCornerMouse.containsMouse)
                ? 0.90
                : (root.anyHandleHovered ? 0.58 : 0.28)
            Behavior on opacity { NumberAnimation { duration: 140 } }

            onPlaceLeftChanged: requestPaint()
            onPlaceTopChanged: requestPaint()
            Connections {
                target: ThemeState
                function onIsLightChanged() { gripCanvas.requestPaint(); }
            }

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.strokeStyle = ThemeState.isLight ? "rgba(17, 19, 23, 0.65)" : "rgba(245, 247, 250, 0.72)";
                ctx.lineWidth = 1.6;
                ctx.lineCap = "round";

                ctx.beginPath();
                if (placeLeft && placeTop) {
                    ctx.moveTo(2, 9); ctx.lineTo(9, 2);
                    ctx.moveTo(2, 5); ctx.lineTo(5, 2);
                } else if (!placeLeft && placeTop) {
                    ctx.moveTo(13, 9); ctx.lineTo(6, 2);
                    ctx.moveTo(13, 5); ctx.lineTo(10, 2);
                } else if (placeLeft) {
                    ctx.moveTo(2, 6); ctx.lineTo(9, 13);
                    ctx.moveTo(2, 10); ctx.lineTo(5, 13);
                } else {
                    ctx.moveTo(13, 6); ctx.lineTo(6, 13);
                    ctx.moveTo(13, 10); ctx.lineTo(10, 13);
                }
                ctx.stroke();
            }
        }

        // Live dimensions badge shown during drag (or reset hint pill when hovering corner with custom size)
        Rectangle {
            visible: root.resizing || (root.hasCustomSize && (tlCornerMouse.containsMouse || trCornerMouse.containsMouse || blCornerMouse.containsMouse || brCornerMouse.containsMouse))
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: 10
            height: 24
            width: badgeTxt.implicitWidth + 18
            radius: 12
            color: ThemeState.isLight ? "#14161A" : "#F4F5F7"
            z: 30

            Text {
                id: badgeTxt
                anchors.centerIn: parent
                text: root.resizing
                    ? (Math.round(root.panelW) + " × " + Math.round(root.panelH))
                    : "双击边框恢复默认大小"
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 11
                font.weight: Font.Bold
                color: ThemeState.isLight ? "#FFFFFF" : "#111317"
            }
        }

        // ── 3 Free Outer Edge Grab Strips (12px thick, inset from 22px corners) ──
        MouseArea {
            id: topEdgeMouse
            visible: root.barEdge !== "top"
            x: 20
            y: -6
            width: Math.max(0, parent.width - 40)
            height: 12
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(topEdgeMouse, mouse.x, mouse.y, 0, -1)
            onPositionChanged: mouse => root._stepDrag(topEdgeMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        MouseArea {
            id: bottomEdgeMouse
            visible: root.barEdge !== "bottom"
            x: 20
            y: parent.height - 6
            width: Math.max(0, parent.width - 40)
            height: 12
            hoverEnabled: true
            cursorShape: Qt.SizeVerCursor
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(bottomEdgeMouse, mouse.x, mouse.y, 0, 1)
            onPositionChanged: mouse => root._stepDrag(bottomEdgeMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        MouseArea {
            id: leftEdgeMouse
            visible: root.barEdge !== "left"
            x: -6
            y: 20
            width: 12
            height: Math.max(0, parent.height - 40)
            hoverEnabled: true
            cursorShape: Qt.SizeHorCursor
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(leftEdgeMouse, mouse.x, mouse.y, -1, 0)
            onPositionChanged: mouse => root._stepDrag(leftEdgeMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        MouseArea {
            id: rightEdgeMouse
            visible: root.barEdge !== "right"
            x: parent.width - 6
            y: 20
            width: 12
            height: Math.max(0, parent.height - 40)
            hoverEnabled: true
            cursorShape: Qt.SizeHorCursor
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(rightEdgeMouse, mouse.x, mouse.y, 1, 0)
            onPositionChanged: mouse => root._stepDrag(rightEdgeMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        // ── 4 Corner Grab Zones (22x22; anchored axis zeroed on bar-facing corners) ──
        MouseArea {
            id: tlCornerMouse
            readonly property int sx: root.barEdge === "left" ? 0 : -1
            readonly property int sy: root.barEdge === "top" ? 0 : -1
            x: -6
            y: -6
            width: 22
            height: 22
            hoverEnabled: true
            cursorShape: sx === 0 ? Qt.SizeVerCursor : (sy === 0 ? Qt.SizeHorCursor : Qt.SizeFDiagCursor)
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(tlCornerMouse, mouse.x, mouse.y, sx, sy)
            onPositionChanged: mouse => root._stepDrag(tlCornerMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        MouseArea {
            id: trCornerMouse
            readonly property int sx: root.barEdge === "right" ? 0 : 1
            readonly property int sy: root.barEdge === "top" ? 0 : -1
            x: parent.width - 16
            y: -6
            width: 22
            height: 22
            hoverEnabled: true
            cursorShape: sx === 0 ? Qt.SizeVerCursor : (sy === 0 ? Qt.SizeHorCursor : Qt.SizeBDiagCursor)
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(trCornerMouse, mouse.x, mouse.y, sx, sy)
            onPositionChanged: mouse => root._stepDrag(trCornerMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        MouseArea {
            id: blCornerMouse
            readonly property int sx: root.barEdge === "left" ? 0 : -1
            readonly property int sy: root.barEdge === "bottom" ? 0 : 1
            x: -6
            y: parent.height - 16
            width: 22
            height: 22
            hoverEnabled: true
            cursorShape: sx === 0 ? Qt.SizeVerCursor : (sy === 0 ? Qt.SizeHorCursor : Qt.SizeBDiagCursor)
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(blCornerMouse, mouse.x, mouse.y, sx, sy)
            onPositionChanged: mouse => root._stepDrag(blCornerMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }

        MouseArea {
            id: brCornerMouse
            readonly property int sx: root.barEdge === "right" ? 0 : 1
            readonly property int sy: root.barEdge === "bottom" ? 0 : 1
            x: parent.width - 16
            y: parent.height - 16
            width: 22
            height: 22
            hoverEnabled: true
            cursorShape: sx === 0 ? Qt.SizeVerCursor : (sy === 0 ? Qt.SizeHorCursor : Qt.SizeFDiagCursor)
            onDoubleClicked: { root._cancelDrag(); root.resizeReset(); }
            onPressed: mouse => root._beginDrag(brCornerMouse, mouse.x, mouse.y, sx, sy)
            onPositionChanged: mouse => root._stepDrag(brCornerMouse, mouse.x, mouse.y)
            onReleased: root._finishDrag()
            onCanceled: root._cancelDrag()
        }
    }
}
