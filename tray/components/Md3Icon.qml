import QtQuick
import "../theme"

Text {
    id: root

    property string name: ""
    property real fill: 0.0
    property int weight: 500
    property real size: 20
    property int grade: ThemeState.isLight ? 0 : -25

    text: name
    font.family: ThemeState.iconFont
    font.pixelSize: Math.round(size)
    font.weight: weight
    font.variableAxes: ({
        "FILL": fill,
        "GRAD": grade,
        "opsz": Math.max(20, Math.min(48, Math.round(size))),
        "wght": weight
    })

    color: ThemeState.m3onSurface
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering

    Behavior on fill {
        NumberAnimation {
            duration: ThemeState.durFastEffects
            easing.type: Easing.BezierSpline
            easing.bezierCurve: ThemeState.curveDefaultEffects
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: ThemeState.durFastEffects
        }
    }
}
