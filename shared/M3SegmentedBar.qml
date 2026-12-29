import QtQuick

// Material 3 Expressive segmented pill bar (battery, water intake, CPU load, etc.)
Item {
    id: root

    property int segments: 8
    property real progress: 0.68          // 0..1
    property bool vertical: false
    property real spacing: 4
    property color activeColor: "#6750A4"
    property color inactiveColor: Qt.rgba(0.4, 0.31, 0.64, 0.18)
    property real pillRadius: -1          // < 0 means full pill

    implicitWidth: vertical ? 24 : 160
    implicitHeight: vertical ? 96 : 18

    readonly property real filledCount: Math.max(0, Math.min(segments, progress * segments))

    Repeater {
        model: Math.max(1, root.segments)

        Rectangle {
            required property int index
            readonly property int n: Math.max(1, root.segments)
            readonly property real segW: root.vertical
                ? root.width
                : Math.max(4, (root.width - root.spacing * (n - 1)) / n)
            readonly property real segH: root.vertical
                ? Math.max(4, (root.height - root.spacing * (n - 1)) / n)
                : root.height
            readonly property int logicalIdx: root.vertical ? (n - 1 - index) : index
            readonly property bool isFull: (logicalIdx + 1) <= Math.floor(root.filledCount + 0.001)
            readonly property bool isPartial: !isFull && logicalIdx < root.filledCount

            x: root.vertical ? 0 : index * (segW + root.spacing)
            y: root.vertical ? index * (segH + root.spacing) : 0
            width: segW
            height: segH
            radius: root.pillRadius >= 0 ? root.pillRadius : (Math.min(width, height) * 0.5)
            color: isFull
                ? root.activeColor
                : (isPartial
                    ? Qt.rgba(root.activeColor.r, root.activeColor.g, root.activeColor.b, 0.55)
                    : root.inactiveColor)

            Behavior on color { ColorAnimation { duration: 180 } }
        }
    }
}
