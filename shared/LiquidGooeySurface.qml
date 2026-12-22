import QtQuick

// Single-pass analytical GPU SDF Fluid Fission & Coalescence Surface (meniscus_gooey.frag.qsb v3).
// Evaluates signed Rayleigh-Plateau catenoid neck thinning & midpoint pinch-off, bipolar capillary
// snap-back waves (Ricker wavelet on parent bar + teardrop oscillation on card), seamless bar-to-card
// color blending, unified 1.15px rim border, analytical elevation shadow, and SDF UI clipping.
Item {
    id: root

    default property alias content: contentSlot.data
    property bool hasContent: true
    property real contentWidth: 320
    property real contentHeight: 240
    property real contentScale: 1.0
    property real contentCenterX: bodyX + bodyW * 0.5
    property real contentCenterY: bodyY + bodyH * 0.5
    property real contentOpacity: 1.0

    // Direction of the bar relative to the screen: "left" | "right" | "top" | "bottom"
    property string edge: "left"
    // Outer edge of the bar facing into the screen (where popup bridges out from)
    property real rimCoord: 64
    // Bar geometry along cross-axis and thickness
    property real barStart: 0
    property real barSpan: 400
    property real barThickness: 52
    property real barRadius: 26

    // Anchor bud center along the bar axis, span, and spring dynamics
    property real anchorAlong: 200
    property real anchorSpan: 56
    property real lobeRecess: 0.0
    property real motionTension: 0.0

    // Fluid meniscus, signed pinch-off neck, & bipolar surface-tension parameters:
    //   bridgeK       : fillet radius onto popup card (kBody)
    //   barFilletK    : fillet radius onto parent bar (kBar)
    //   neckRadius    : signed catenoid radius (+R attached, 0 -> -5 Rayleigh-Plateau pinch-off)
    //   recoilAmp     : parent bar Ricker surface-tension wave amplitude (px, + bulge / - dimple)
    //   panelTeardrop : popup facing-wall capillary teardrop / snap-back amplitude (px)
    property real bridgeK: 28.0
    property real barFilletK: 22.5
    property real neckRadius: -5.0
    property real recoilAmp: 0.0
    property real recoilSigma: 20.0
    property real panelTeardrop: 0.0

    // Animated panel frame in root coordinates
    property real bodyX: 80
    property real bodyY: 40
    property real bodyW: 320
    property real bodyH: 240
    property real bodyRadius: 24

    // Active animation flag & colors
    property bool active: true
    property bool animating: false
    property color fillColor: "#eff0f4"
    property color barFillColor: fillColor
    property color borderColor: "#c2cbd9"
    property color shadowColor: "#38000000"
    property real shadowOpacity: 1.0
    property bool shadowEnabled: true

    // Legacy compatibility properties (preserved for host API)
    property real gooBlurRadius: 36
    property int gooSamples: 53
    property real gooDeviation: 13.0
    property real rimThreshold: 0.352
    property real fillThreshold: 0.390
    property real maskSpread: 0.015
    property real edgeDilate: 2.8

    readonly property bool cellSplitActive: true
    readonly property bool isVerticalBar: edge === "left" || edge === "right"
    readonly property int edgeCode: edge === "left" ? 0 : (edge === "right" ? 1 : (edge === "top" ? 2 : 3))
    readonly property bool isGlassSurface: fillColor.a < 0.99

    readonly property color resolvedRimColor: {
        if (isGlassSurface) {
            return Qt.rgba(borderColor.r, borderColor.g, borderColor.b, Math.max(0.38, borderColor.a));
        }
        const a = Math.max(0.28, borderColor.a);
        const bg = fillColor;
        return Qt.rgba(
            bg.r * (1 - a) + borderColor.r * a,
            bg.g * (1 - a) + borderColor.g * a,
            bg.b * (1 - a) + borderColor.b * a,
            1.0
        );
    }

    readonly property real resolvedBarSpan: Math.max(36, barSpan)
    readonly property real effBarThick: Math.max(16, barThickness)
    readonly property real effBarRadius: Math.min(effBarThick * 0.5, Math.max(2, barRadius))
    readonly property real posNeckR: Math.max(0.0, neckRadius)
    // Allow anchors dead-center on top/bottom/left/right end icons (e.g. top-right 9-dot Launcher at barStart + 32px!)
    readonly property real endCapMargin: Math.min(
        resolvedBarSpan * 0.45,
        Math.max(effBarRadius * 0.68, effBarRadius * 0.52 + posNeckR * 0.42)
    )
    readonly property real barAlongMin: barStart + endCapMargin
    readonly property real barAlongMax: Math.max(barAlongMin, barStart + resolvedBarSpan - endCapMargin)
    readonly property real clampedAnchor: Math.max(barAlongMin, Math.min(barAlongMax, anchorAlong))

    readonly property real outDir: (edge === "bottom" || edge === "right") ? -1 : 1
    readonly property real barAcrossCenter: rimCoord - outDir * effBarThick * 0.5
    readonly property real barAlongCenter: barStart + resolvedBarSpan * 0.5

    readonly property real bodyFaceAcross: {
        if (edge === "left") return bodyX;
        if (edge === "right") return bodyX + bodyW;
        if (edge === "top") return bodyY;
        return bodyY + bodyH;
    }
    readonly property real bodyGap: outDir * (bodyFaceAcross - rimCoord)
    readonly property real acrossSpan: isVerticalBar ? bodyW : bodyH
    readonly property real uFar: bodyGap + acrossSpan
    readonly property real bodyAlongStart: isVerticalBar ? bodyY : bodyX
    readonly property real bodyAlongEnd: bodyAlongStart + (isVerticalBar ? bodyH : bodyW)
    readonly property real bodyAlongSpan: Math.max(2, bodyAlongEnd - bodyAlongStart)
    readonly property real safeRadius: Math.max(2, Math.min(bodyRadius, acrossSpan * 0.495, bodyAlongSpan * 0.495))

    readonly property real panelCornerInset: Math.min(bodyAlongSpan * 0.46, Math.max(8, safeRadius * 0.68 + posNeckR * 0.35))
    readonly property real panelAnchorAlong: Math.max(
        bodyAlongStart + panelCornerInset,
        Math.min(bodyAlongEnd - panelCornerInset, clampedAnchor)
    )

    readonly property bool emergeVisible: active && bodyW > 2 && bodyH > 2
        && (animating || uFar > -3.0 || Math.abs(recoilAmp) > 0.03 || Math.abs(panelTeardrop) > 0.03)

    // Tight shader & content bounding box enclosing card, shadow, hourglass neck, teardrop, and bar Ricker ripple
    readonly property real cHalfW: contentWidth * 0.5 * contentScale
    readonly property real cHalfH: contentHeight * 0.5 * contentScale
    readonly property int shaderPad: 54
    readonly property real anchorReachAlong: posNeckR + Math.max(barFilletK, bridgeK) + effBarThick * 2.2 + 24
    readonly property int capWrapPad: Math.ceil(effBarThick * 0.78 + 6)

    // Quantize stageBox to 64px buckets so ShaderEffectSource FBO is not
    // destroyed & reallocated every animation frame (60-120x/s -> ~1-2x).
    readonly property int boxX: {
        let x0 = Math.min(bodyX, contentCenterX - cHalfW) - shaderPad;
        if (edge === "left") {
            x0 = Math.min(x0, rimCoord - capWrapPad);
            x0 = Math.max(x0, Math.floor(rimCoord - capWrapPad));
        } else if (!isVerticalBar) {
            x0 = Math.min(x0, clampedAnchor - anchorReachAlong);
        }
        return Math.max(0, Math.floor(x0 / 64) * 64);
    }
    readonly property int boxY: {
        let y0 = Math.min(bodyY, contentCenterY - cHalfH) - shaderPad;
        if (edge === "top") {
            y0 = Math.min(y0, rimCoord - capWrapPad);
            y0 = Math.max(y0, Math.floor(rimCoord - capWrapPad));
        } else if (isVerticalBar) {
            y0 = Math.min(y0, clampedAnchor - anchorReachAlong);
        }
        return Math.max(0, Math.floor(y0 / 64) * 64);
    }
    readonly property int boxRight: {
        let x1 = Math.max(bodyX + bodyW, contentCenterX + cHalfW) + shaderPad;
        if (edge === "right") {
            x1 = Math.max(x1, rimCoord + capWrapPad);
            x1 = Math.min(x1, Math.ceil(rimCoord + capWrapPad));
        } else if (!isVerticalBar) {
            x1 = Math.max(x1, clampedAnchor + anchorReachAlong);
        }
        return Math.min(Math.max(1, Math.ceil(width)), Math.ceil(x1 / 64) * 64);
    }
    readonly property int boxBottom: {
        let y1 = Math.max(bodyY + bodyH, contentCenterY + cHalfH) + shaderPad;
        if (edge === "bottom") {
            y1 = Math.max(y1, rimCoord + capWrapPad);
            y1 = Math.min(y1, Math.ceil(rimCoord + capWrapPad));
        } else if (isVerticalBar) {
            y1 = Math.max(y1, clampedAnchor + anchorReachAlong);
        }
        return Math.min(Math.max(1, Math.ceil(height)), Math.ceil(y1 / 64) * 64);
    }
    readonly property int boxW: Math.max(1, boxRight - boxX)
    readonly property int boxH: Math.max(1, boxBottom - boxY)

    readonly property real effShadowAlpha: shadowEnabled
        ? (shadowColor.a * Math.max(0.0, Math.min(1.0, shadowOpacity)))
        : 0.0

    Item {
        id: stageBox
        visible: root.emergeVisible && root.boxW > 2 && root.boxH > 2
        x: root.boxX
        y: root.boxY
        width: root.boxW
        height: root.boxH

        // Interactive live UI tree: kept at exact screen coordinates for hit-testing and
        // composited continuously inside meniscusShader so SDF corner clipping and rim border
        // layering never jump or flicker when animations settle.
        Item {
            id: contentCanvas
            anchors.fill: parent

            Item {
                id: contentSlot
                width: Math.max(1, root.contentWidth)
                height: Math.max(1, root.contentHeight)
                x: root.contentCenterX - root.boxX - width * 0.5
                y: root.contentCenterY - root.boxY - height * 0.5
                scale: root.contentScale
                transformOrigin: Item.Center
            }
        }

        ShaderEffectSource {
            id: contentCanvasSrc
            anchors.fill: parent
            sourceItem: (root.active && stageBox.visible && root.hasContent) ? contentCanvas : null
            hideSource: true
            live: stageBox.visible && root.hasContent
            smooth: true
            visible: false
        }

        ShaderEffect {
            id: meniscusShader
            anchors.fill: parent
            supportsAtlasTextures: true

            property real uK: Math.max(0.0, root.bridgeK)
            property real uRecoil: root.recoilAmp
            property real uContentAlpha: root.hasContent ? Math.max(0.0, Math.min(1.0, root.contentOpacity)) : 0.0
            property vector4d uBoxRect: Qt.vector4d(root.boxX, root.boxY, root.boxW, root.boxH)
            property vector4d uBodyRect: Qt.vector4d(
                root.bodyX + root.bodyW * 0.5,
                root.bodyY + root.bodyH * 0.5,
                root.bodyW * 0.5,
                root.bodyH * 0.5
            )
            property vector4d uBarRect: root.isVerticalBar
                ? Qt.vector4d(root.barAcrossCenter, root.barAlongCenter, root.effBarThick * 0.5, root.resolvedBarSpan * 0.5)
                : Qt.vector4d(root.barAlongCenter, root.barAcrossCenter, root.resolvedBarSpan * 0.5, root.effBarThick * 0.5)
            property vector4d uSocketRect: Qt.vector4d(
                root.panelTeardrop,
                root.barFillColor.r,
                root.barFillColor.g,
                root.barFillColor.b
            )
            property vector4d uRadii: Qt.vector4d(
                root.safeRadius,
                root.effBarRadius,
                Math.max(0.0, root.neckRadius),
                root.edgeCode
            )
            property vector4d uExtra: Qt.vector4d(
                root.rimCoord,
                root.clampedAnchor,
                root.panelAnchorAlong,
                root.isGlassSurface ? 1.0 : 0.0
            )
            property vector4d uFillColor: Qt.vector4d(
                root.fillColor.r,
                root.fillColor.g,
                root.fillColor.b,
                root.fillColor.a
            )
            property vector4d uBorderColor: Qt.vector4d(
                root.resolvedRimColor.r,
                root.resolvedRimColor.g,
                root.resolvedRimColor.b,
                root.resolvedRimColor.a
            )
            property vector4d uShadowColor: Qt.vector4d(
                root.shadowColor.r,
                root.shadowColor.g,
                root.shadowColor.b,
                root.effShadowAlpha
            )
            property vector4d uShadowParams: Qt.vector4d(
                0.0,
                root.edge === "bottom" ? -4.0 : 5.0,
                root.shadowEnabled ? 26.0 : 0.0,
                ((root.hasContent && root.contentOpacity > 0.002) ? 1.0 : -1.0) * Math.max(1.0, root.barFilletK)
            )
            property var contentTex: contentCanvasSrc

            fragmentShader: Qt.resolvedUrl("shaders/meniscus_gooey.frag.qsb")
        }
    }
}
