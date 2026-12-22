import QtQuick
import QtQuick.Shapes
import "../theme"

MouseArea {
    id: root

    property bool disabled: false
    property color stateColor: ThemeState.m3onSurface
    property real hoverOpacity: 0.08
    property real pressOpacity: 0.12
    property bool manualHover: false

    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius

    property real pressX: width / 2
    property real pressY: height / 2
    property real circleRadius: 0
    property real endRadiusAtPress: 1
    property real rippleOpacity: 0

    readonly property real stateOpacity: (containsMouse || manualHover) ? hoverOpacity : 0
    readonly property real endRadius: {
        const d1 = distSq(0, 0);
        const d2 = distSq(width, 0);
        const d3 = distSq(0, height);
        const d4 = distSq(width, height);
        return Math.max(12, Math.sqrt(Math.max(d1, d2, d3, d4)) * 1.25);
    }

    function distSq(x, y) {
        return (pressX - x) * (pressX - x) + (pressY - y) * (pressY - y);
    }

    function clampR(r) {
        return Math.max(0, Math.min(r, width / 2, height / 2));
    }

    function triggerRipple(px, py) {
        pressX = px;
        pressY = py;
        fadeAnim.stop();
        circleRadius = 1;
        rippleOpacity = pressOpacity;
        endRadiusAtPress = endRadius;
        rippleAnim.restart();
    }

    anchors.fill: parent
    enabled: !disabled
    hoverEnabled: true
    cursorShape: disabled ? Qt.ArrowCursor : Qt.PointingHandCursor

    onPressed: mouse => triggerRipple(mouse.x, mouse.y)
    onReleased: {
        if (!rippleAnim.running && rippleOpacity > 0)
            fadeAnim.start();
    }
    onCanceled: fadeAnim.start()
    onCircleRadiusChanged: {
        if (!pressed && circleRadius >= endRadiusAtPress * 0.96 && !fadeAnim.running)
            fadeAnim.start();
    }

    NumberAnimation {
        id: rippleAnim
        alwaysRunToEnd: true
        target: root
        property: "circleRadius"
        to: root.endRadius
        duration: 380
        easing.type: Easing.BezierSpline
        easing.bezierCurve: ThemeState.curveEmphasizedDecel
    }

    NumberAnimation {
        id: fadeAnim
        target: root
        property: "rippleOpacity"
        to: 0
        duration: 240
        easing.type: Easing.BezierSpline
        easing.bezierCurve: ThemeState.curveDefaultEffects
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.clampR(root.topLeftRadius)
        topRightRadius: root.clampR(root.topRightRadius)
        bottomLeftRadius: root.clampR(root.bottomLeftRadius)
        bottomRightRadius: root.clampR(root.bottomRightRadius)
        color: root.stateColor
        opacity: root.stateOpacity

        Behavior on opacity {
            NumberAnimation {
                duration: ThemeState.durFastEffects
                easing.type: Easing.BezierSpline
                easing.bezierCurve: ThemeState.curveDefaultEffects
            }
        }
    }

    Loader {
        id: rippleLoader
        anchors.fill: parent
        active: root.rippleOpacity > 0.005
        sourceComponent: Shape {
            id: rippleShape
            anchors.fill: parent
            opacity: root.rippleOpacity
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            readonly property real tl: root.clampR(root.topLeftRadius)
            readonly property real tr: root.clampR(root.topRightRadius)
            readonly property real br: root.clampR(root.bottomRightRadius)
            readonly property real bl: root.clampR(root.bottomLeftRadius)
            readonly property real safeRadius: Math.max(1, root.circleRadius)

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.stateColor
                fillGradient: RadialGradient {
                    centerX: root.pressX
                    centerY: root.pressY
                    centerRadius: rippleShape.safeRadius
                    focalX: root.pressX
                    focalY: root.pressY

                    GradientStop {
                        position: 0.0
                        color: Qt.alpha(root.stateColor, 1.0)
                    }
                    GradientStop {
                        position: Math.max(0.01, Math.min(0.98, 1.0 - 0.18 * root.endRadius / rippleShape.safeRadius))
                        color: Qt.alpha(root.stateColor, 1.0)
                    }
                    GradientStop {
                        position: 1.0
                        color: Qt.alpha(root.stateColor, Math.max(0, Math.min(1, (rippleShape.safeRadius / root.endRadius - 0.88) / 0.12)))
                    }
                }

                startX: rippleShape.tl
                startY: 0
                PathLine { x: root.width - rippleShape.tr; y: 0 }
                PathArc { relativeX: rippleShape.tr; relativeY: rippleShape.tr; radiusX: rippleShape.tr; radiusY: rippleShape.tr }
                PathLine { x: root.width; y: root.height - rippleShape.br }
                PathArc { relativeX: -rippleShape.br; relativeY: rippleShape.br; radiusX: rippleShape.br; radiusY: rippleShape.br }
                PathLine { x: rippleShape.bl; y: root.height }
                PathArc { relativeX: -rippleShape.bl; relativeY: -rippleShape.bl; radiusX: rippleShape.bl; radiusY: rippleShape.bl }
                PathLine { x: 0; y: rippleShape.tl }
                PathArc { x: rippleShape.tl; y: 0; radiusX: rippleShape.tl; radiusY: rippleShape.tl }
            }
        }
    }
}
