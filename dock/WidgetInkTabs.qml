import QtQuick

// High-contrast monochrome ink pill tabs (solid ink active pill, airy borderless idle tabs).
Row {
    id: root

    // Each entry: { id?, title, activeDot? }
    property var tabs: []
    property int currentIndex: 0
    property int tabHeight: 28
    property int horizontalPadding: 12
    property int pixelSize: 12

    signal selected(int index, var item)

    spacing: 4

    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"
    readonly property color idleHoverBg: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.10)

    Repeater {
        model: root.tabs

        Rectangle {
            id: pill
            required property var modelData
            required property int index
            readonly property bool active: root.currentIndex === index

            height: root.tabHeight
            width: tabRow.implicitWidth + root.horizontalPadding * 2
            radius: height * 0.5
            color: active ? root.inkBg : (pillHover.hovered ? root.idleHoverBg : "transparent")
            Behavior on color { ColorAnimation { duration: 130 } }

            Row {
                id: tabRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pill.modelData.title || ""
                    color: pill.active ? root.inkFg : Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: root.pixelSize
                    font.weight: pill.active ? Font.Bold : Font.Medium
                    renderType: Text.QtRendering
                }

                Rectangle {
                    visible: !!pill.modelData.activeDot
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5
                    height: 5
                    radius: 2.5
                    color: pill.active ? root.inkFg : Theme.accent
                }
            }

            HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
            MouseArea {
                anchors.fill: parent
                onClicked: root.selected(pill.index, pill.modelData)
            }
        }
    }
}
