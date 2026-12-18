import QtQuick
import "../theme"

Item {
    id: root

    property bool checked: false
    signal toggled(bool nextValue)

    implicitWidth: 52
    implicitHeight: 32
    width: 52
    height: 32

    Rectangle {
        id: track
        anchors.fill: parent
        radius: 16
        color: root.checked ? ThemeState.m3primary : ThemeState.m3surfaceHighest
        border.width: root.checked ? 0 : 2
        border.color: ThemeState.m3outline

        Behavior on color {
            ColorAnimation { duration: ThemeState.durFastEffects }
        }

        Rectangle {
            id: thumb
            readonly property real targetSize: switchArea.pressed ? 26 : (root.checked ? 24 : 16)
            width: targetSize
            height: targetSize
            radius: targetSize / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? (parent.width - width - 4) : (switchArea.pressed ? 3 : 8)
            color: root.checked ? ThemeState.m3onPrimary : ThemeState.m3outline

            Behavior on x {
                NumberAnimation {
                    duration: ThemeState.durFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ThemeState.curveFastSpatial
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: ThemeState.durFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ThemeState.curveFastSpatial
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: ThemeState.durFastSpatial
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: ThemeState.curveFastSpatial
                }
            }

            Md3Icon {
                anchors.centerIn: parent
                name: root.checked ? "check" : "close"
                size: root.checked ? 15 : 11
                weight: 600
                color: root.checked ? ThemeState.m3primary : ThemeState.m3surfaceHighest
            }
        }
    }

    MouseArea {
        id: switchArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
