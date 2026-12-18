import QtQuick
import QtQuick.Shapes

// Crisp vector line icon. `name` picks a path from Glyphs.qml.
Item {
    id: g

    property string name: ""
    property color color: Theme.text
    property real size: 16
    property real weight: 1.7

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Shape {
        x: (g.width - 24) / 2
        y: (g.height - 24) / 2
        width: 24
        height: 24
        scale: g.size / 24
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true

        ShapePath {
            strokeColor: "transparent"
            fillColor: Glyphs.fill(g.name) !== "" ? g.color : "transparent"
            PathSvg { path: Glyphs.fill(g.name) }
        }
        ShapePath {
            strokeColor: g.color
            strokeWidth: g.weight * 24 / Math.max(1, g.size)
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: Glyphs.stroke(g.name) || "M0 0" }
        }
    }
}
