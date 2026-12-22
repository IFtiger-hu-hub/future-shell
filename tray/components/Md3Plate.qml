import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../theme"

Item {
    id: root

    default property alias content: holder.data

    property real radius: 24
    property string shape: "capsule"   // "capsule" | "inverted"
    property string edge: "left"       // "left" | "right" | "top" | "bottom"
    property real fillet: 18
    property color plateColor: ThemeState.plateBg
    property color borderColor: ThemeState.glassBorder
    property bool showShadow: true
    property real shadowBlur: inverted ? 28 : 26
    property real shadowSpread: inverted ? -1 : -2
    property real shadowOffsetY: 6

    readonly property bool vertEdge: edge === "left" || edge === "right"
    readonly property bool inverted: shape === "inverted"
    readonly property real outerRadius: Math.max(0, Math.min(radius, width * 0.5, height * 0.5))
    readonly property real flare: {
        if (!inverted)
            return 0;
        const span = vertEdge ? width : height;
        const room = Math.max(0, span - outerRadius - 2);
        return Math.max(0, Math.min(fillet, room));
    }

    readonly property vector2d shadowOffset: {
        if (!inverted)
            return Qt.vector2d(0, root.shadowOffsetY);
        if (edge === "top")
            return Qt.vector2d(0, 4);
        if (edge === "left")
            return Qt.vector2d(4, 0);
        if (edge === "right")
            return Qt.vector2d(-4, 0);
        return Qt.vector2d(0, -4);
    }

    // Open interior-facing contour (no stroke line along the physical screen bezel!)
    readonly property string rimOutline: {
        if (!inverted || width <= 2 || height <= 2)
            return "";
        const f = flare;
        const r = outerRadius;
        if (edge === "top") {
            const w = width + f * 2;
            const h = height;
            const p = ["M " + w + " 0"];
            if (f > 0.5)
                p.push("A " + f + " " + f + " 0 0 0 " + (w - f) + " " + f);
            else
                p.push("L " + (w - f) + " " + f);
            p.push("L " + (w - f) + " " + (h - r));
            if (r > 0.5)
                p.push("A " + r + " " + r + " 0 0 1 " + (w - f - r) + " " + h);
            p.push("L " + (f + r) + " " + h);
            if (r > 0.5)
                p.push("A " + r + " " + r + " 0 0 1 " + f + " " + (h - r));
            p.push("L " + f + " " + f);
            if (f > 0.5)
                p.push("A " + f + " " + f + " 0 0 0 0 0");
            else
                p.push("L 0 0");
            return p.join(" ");
        }
        if (edge === "left") {
            const w = width;
            const h = height + f * 2;
            const p = ["M 0 0"];
            if (f > 0.5)
                p.push("A " + f + " " + f + " 0 0 0 " + f + " " + f);
            else
                p.push("L " + f + " " + f);
            p.push("L " + (w - r) + " " + f);
            if (r > 0.5)
                p.push("A " + r + " " + r + " 0 0 1 " + w + " " + (f + r));
            p.push("L " + w + " " + (h - f - r));
            if (r > 0.5)
                p.push("A " + r + " " + r + " 0 0 1 " + (w - r) + " " + (h - f));
            p.push("L " + f + " " + (h - f));
            if (f > 0.5)
                p.push("A " + f + " " + f + " 0 0 0 0 " + h);
            else
                p.push("L 0 " + h);
            return p.join(" ");
        }
        if (edge === "right") {
            const w = width;
            const h = height + f * 2;
            const p = ["M " + w + " " + h];
            if (f > 0.5)
                p.push("A " + f + " " + f + " 0 0 0 " + (w - f) + " " + (h - f));
            else
                p.push("L " + (w - f) + " " + (h - f));
            p.push("L " + r + " " + (h - f));
            if (r > 0.5)
                p.push("A " + r + " " + r + " 0 0 1 0 " + (h - f - r));
            p.push("L 0 " + (f + r));
            if (r > 0.5)
                p.push("A " + r + " " + r + " 0 0 1 " + r + " " + f);
            p.push("L " + (w - f) + " " + f);
            if (f > 0.5)
                p.push("A " + f + " " + f + " 0 0 0 " + w + " 0");
            else
                p.push("L " + w + " 0");
            return p.join(" ");
        }
        // bottom
        const w = width + f * 2;
        const h = height;
        const p = ["M 0 " + h];
        if (f > 0.5)
            p.push("A " + f + " " + f + " 0 0 0 " + f + " " + (h - f));
        else
            p.push("L " + f + " " + (h - f));
        p.push("L " + f + " " + (r > 0.5 ? r : 0));
        if (r > 0.5)
            p.push("A " + r + " " + r + " 0 0 1 " + (f + r) + " 0");
        p.push("L " + (w - f - r) + " 0");
        if (r > 0.5)
            p.push("A " + r + " " + r + " 0 0 1 " + (w - f) + " " + r);
        p.push("L " + (w - f) + " " + (h - f));
        if (f > 0.5)
            p.push("A " + f + " " + f + " 0 0 0 " + w + " " + h);
        else
            p.push("L " + w + " " + h);
        return p.join(" ");
    }

    readonly property string fillOutline: {
        if (rimOutline === "")
            return "";
        if (edge === "top")
            return rimOutline + " L " + (width + flare * 2) + " 0 Z";
        if (edge === "left")
            return rimOutline + " L 0 0 Z";
        if (edge === "right")
            return rimOutline + " L " + width + " " + (height + flare * 2) + " Z";
        return rimOutline + " L 0 " + height + " Z";
    }

    property color _animFill: root.plateColor
    property color _animBorder: root.borderColor
    Behavior on _animFill { ColorAnimation { duration: ThemeState.durDefaultEffects } }
    Behavior on _animBorder { ColorAnimation { duration: ThemeState.durDefaultEffects } }

    RectangularShadow {
        visible: root.showShadow
        anchors.fill: parent
        radius: root.outerRadius
        topLeftRadius: (root.inverted && (root.edge === "top" || root.edge === "left")) ? 0 : root.outerRadius
        topRightRadius: (root.inverted && (root.edge === "top" || root.edge === "right")) ? 0 : root.outerRadius
        bottomLeftRadius: (root.inverted && (root.edge === "bottom" || root.edge === "left")) ? 0 : root.outerRadius
        bottomRightRadius: (root.inverted && (root.edge === "bottom" || root.edge === "right")) ? 0 : root.outerRadius
        blur: root.shadowBlur
        spread: root.shadowSpread
        offset: root.shadowOffset
        color: ThemeState.shadowColor
        z: 0
    }

    Rectangle {
        id: body
        visible: !root.inverted
        anchors.fill: parent
        radius: root.outerRadius
        color: root._animFill
        border.width: 1
        border.color: root._animBorder
        z: 1
    }

    Rectangle {
        visible: !root.inverted && ThemeState.useBlur
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.outerRadius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: ThemeState.sheenTop }
            GradientStop { position: 0.40; color: "transparent" }
            GradientStop { position: 1.0; color: ThemeState.sheenBottom }
        }
        z: 2
    }

    Loader {
        id: flareLoader
        active: root.inverted
        visible: active
        x: root.vertEdge ? 0 : -root.flare
        y: root.vertEdge ? -root.flare : 0
        width: root.vertEdge ? root.width : (root.width + root.flare * 2)
        height: root.vertEdge ? (root.height + root.flare * 2) : root.height
        z: 1

        sourceComponent: Shape {
            id: flareShape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            antialiasing: true

            ShapePath {
                fillColor: root._animFill
                strokeColor: "transparent"
                strokeWidth: 0
                PathSvg { path: root.fillOutline }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: "transparent"
                strokeWidth: 0
                fillGradient: LinearGradient {
                    y1: 0
                    y2: flareShape.height
                    GradientStop { position: 0.0; color: ThemeState.useBlur ? ThemeState.sheenTop : "transparent" }
                    GradientStop { position: 0.40; color: "transparent" }
                    GradientStop { position: 1.0; color: ThemeState.useBlur ? ThemeState.sheenBottom : "transparent" }
                }
                PathSvg { path: root.fillOutline }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: root._animBorder
                strokeWidth: 1.1
                joinStyle: ShapePath.RoundJoin
                capStyle: ShapePath.RoundCap
                PathSvg { path: root.rimOutline }
            }
        }
    }

    Item {
        id: holder
        anchors.fill: parent
        z: 3
    }
}
