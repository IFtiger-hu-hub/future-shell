import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Glass plate. `capsule` is a pill. `square` keeps the screen-edge corners
// sharp so they sit flush. `inverted` flares into the screen edge with concave
// corners; those flares paint outside this item.
Item {
    id: root

    default property alias content: holder.data

    property real radius: 18
    property bool capsule: false
    property string shape: "round"
    property string edge: "bottom"
    property real fillet: 18

    readonly property bool vertEdge: edge === "left" || edge === "right"
    readonly property bool inverted: shape === "inverted" && !capsule
    readonly property real minSide: Math.min(height, width)
    readonly property real outerRadius: {
        const cap = capsule ? minSide / 2 : radius;
        return Math.max(0, Math.min(cap, height / 2, width / 2));
    }
    readonly property bool squareEdge: shape === "square" && !capsule
    readonly property real tlRadius: (squareEdge && (edge === "top" || edge === "left")) ? 0 : outerRadius
    readonly property real trRadius: (squareEdge && (edge === "top" || edge === "right")) ? 0 : outerRadius
    readonly property real blRadius: (squareEdge && (edge === "bottom" || edge === "left")) ? 0 : outerRadius
    readonly property real brRadius: (squareEdge && (edge === "bottom" || edge === "right")) ? 0 : outerRadius

    readonly property real flare: {
        if (!inverted)
            return 0;
        const span = vertEdge ? width : height;
        const room = Math.max(0, span - outerRadius - 2);
        return Math.max(0, Math.min(fillet, room));
    }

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
        // bottom (default)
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

    readonly property string outline: {
        const f = flare;
        const r = outerRadius;
        if (edge === "top") {
            const w = width + f * 2;
            const h = height;
            const p = ["M 0 0", "L " + w + " 0"];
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
            p.push("Z");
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
            p.push("L 0 0 Z");
            return p.join(" ");
        }
        if (edge === "right") {
            const w = width;
            const h = height + f * 2;
            const p = ["M " + w + " 0", "L " + w + " " + h];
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
            p.push("Z");
            return p.join(" ");
        }
        // bottom (default)
        const w = width + f * 2;
        const h = height;
        const p = ["M " + (f + r) + " 0", "L " + (w - f - r) + " 0"];
        if (r > 0.5)
            p.push("A " + r + " " + r + " 0 0 1 " + (w - f) + " " + r);
        p.push("L " + (w - f) + " " + (h - f));
        if (f > 0.5)
            p.push("A " + f + " " + f + " 0 0 0 " + w + " " + h);
        p.push("L 0 " + h);
        if (f > 0.5)
            p.push("A " + f + " " + f + " 0 0 0 " + f + " " + (h - f));
        p.push("L " + f + " " + (r > 0.5 ? r : 0));
        if (r > 0.5)
            p.push("A " + r + " " + r + " 0 0 1 " + (f + r) + " 0");
        p.push("Z");
        return p.join(" ");
    }

    readonly property vector2d shadowOffset: {
        if (edge === "top")
            return Qt.vector2d(0, 4);
        if (edge === "left")
            return Qt.vector2d(4, 0);
        if (edge === "right")
            return Qt.vector2d(-4, 0);
        return Qt.vector2d(0, 8);
    }

    RectangularShadow {
        visible: !root.inverted
        anchors.fill: parent
        radius: root.outerRadius
        topLeftRadius: root.tlRadius
        topRightRadius: root.trRadius
        bottomLeftRadius: root.blRadius
        bottomRightRadius: root.brRadius
        blur: 28
        spread: -1
        offset: root.shadowOffset
        color: Theme.shadow
        z: 0
    }

    RectangularShadow {
        visible: root.inverted
        anchors.fill: parent
        radius: root.outerRadius
        topLeftRadius: (root.edge === "top" || root.edge === "left") ? 0 : root.outerRadius
        topRightRadius: (root.edge === "top" || root.edge === "right") ? 0 : root.outerRadius
        bottomLeftRadius: (root.edge === "bottom" || root.edge === "left") ? 0 : root.outerRadius
        bottomRightRadius: (root.edge === "bottom" || root.edge === "right") ? 0 : root.outerRadius
        blur: 28
        spread: -1
        offset: root.shadowOffset
        color: Theme.shadow
        z: 0
    }

    Rectangle {
        visible: !root.inverted
        anchors.fill: parent
        topLeftRadius: root.tlRadius
        topRightRadius: root.trRadius
        bottomLeftRadius: root.blRadius
        bottomRightRadius: root.brRadius
        border.width: 1
        border.color: Theme.glassBorder
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.glassTop }
            GradientStop { position: 1.0; color: Theme.glassBottom }
        }
        z: 1
    }

    Rectangle {
        visible: !root.inverted && !Theme.solidTheme
        anchors.fill: parent
        anchors.margins: 1
        topLeftRadius: Math.max(0, root.tlRadius - 1)
        topRightRadius: Math.max(0, root.trRadius - 1)
        bottomLeftRadius: Math.max(0, root.blRadius - 1)
        bottomRightRadius: Math.max(0, root.brRadius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.sheen }
            GradientStop { position: 0.42; color: "transparent" }
            GradientStop { position: 1.0; color: Theme.shade }
        }
        z: 1
    }

    Shape {
        id: flareShape
        visible: root.inverted
        x: root.vertEdge ? 0 : -root.flare
        y: root.vertEdge ? -root.flare : 0
        width: root.vertEdge ? root.width : (root.width + root.flare * 2)
        height: root.vertEdge ? (root.height + root.flare * 2) : root.height
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        z: 1

        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                y1: 0
                y2: flareShape.height
                GradientStop { position: 0.0; color: Theme.glassTop }
                GradientStop { position: 1.0; color: Theme.glassBottom }
            }
            PathSvg { path: root.outline }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                y1: 0
                y2: flareShape.height
                GradientStop { position: 0.0; color: Theme.sheen }
                GradientStop { position: 0.42; color: "transparent" }
                GradientStop { position: 1.0; color: Theme.shade }
            }
            PathSvg { path: root.outline }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.glassBorder
            strokeWidth: 1
            joinStyle: ShapePath.RoundJoin
            capStyle: ShapePath.RoundCap
            PathSvg { path: root.rimOutline }
        }
    }

    Item {
        id: holder
        anchors.fill: parent
        z: 2
    }
}
