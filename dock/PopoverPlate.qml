import QtQuick
import QtQuick.Effects

// Grounded frosted-glass popover surface with dual elevation shadow,
// inner bevel sheen, and 1px optical top specular highlight.
Item {
    id: root

    default property alias content: holder.data
    property real radius: 18

    readonly property bool hostedByCellSplit: {
        let p = root.parent;
        for (let i = 0; i < 10 && p; i++) {
            if (p.cellSplitActive === true)
                return true;
            p = p.parent;
        }
        return false;
    }

    readonly property real safeRadius: Math.max(0, Math.min(radius, width * 0.5, height * 0.5))

    RectangularShadow {
        visible: !root.hostedByCellSplit
        anchors.fill: parent
        radius: root.safeRadius
        blur: 38
        spread: -2
        offset: Qt.vector2d(0, 14)
        color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(0, 0, 0, 0.54)
        z: 0
    }

    RectangularShadow {
        visible: !root.hostedByCellSplit
        anchors.fill: parent
        radius: root.safeRadius
        blur: 10
        spread: -1
        offset: Qt.vector2d(0, 3)
        color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(0, 0, 0, 0.38)
        z: 0
    }

    Rectangle {
        visible: !root.hostedByCellSplit
        anchors.fill: parent
        radius: root.safeRadius
        border.width: 1
        border.color: Theme.popoverBorder
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.popoverTop }
            GradientStop { position: 1.0; color: Theme.popoverBottom }
        }
        z: 1
    }

    Rectangle {
        visible: !root.hostedByCellSplit && !Theme.solidTheme
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, root.safeRadius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.popoverInnerRim }
            GradientStop { position: 0.34; color: "transparent" }
            GradientStop {
                position: 1.0
                color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.025) : Qt.rgba(0, 0, 0, 0.20)
            }
        }
        z: 1
    }

    Rectangle {
        anchors.top: parent.top
        anchors.topMargin: 1
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.min(20, Math.round(root.safeRadius))
        anchors.rightMargin: Math.min(20, Math.round(root.safeRadius))
        height: 1
        visible: !root.hostedByCellSplit && !Theme.solidTheme && width > 8
        z: 2
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Theme.popoverSpecular }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: holder
        anchors.fill: parent
        z: 3
    }
}
