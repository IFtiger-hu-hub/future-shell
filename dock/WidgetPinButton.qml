import QtQuick

// Uniform circular outline pin toggle button placed directly inside each widget popup's header row.
Rectangle {
    id: root

    property var dockView: null
    property int buttonSize: 30

    readonly property bool pinned: !!(dockView && dockView.widgetPinned)
    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"
    readonly property color ringOutline: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.16)

    visible: dockView !== null
    width: buttonSize
    height: buttonSize
    radius: buttonSize * 0.5
    color: pinned ? inkBg : (pinHover.hovered ? Theme.wellInCard : "transparent")
    border.width: pinned ? 0 : 1
    border.color: ringOutline
    Behavior on color { ColorAnimation { duration: 120 } }

    Text {
        anchors.centerIn: parent
        text: "push_pin"
        font.family: Theme.symbolFont
        font.pixelSize: Math.round(root.buttonSize * 0.52)
        font.variableAxes: ({ "FILL": root.pinned ? 1.0 : 0.0, "wght": 500, "GRAD": 0, "opsz": 20 })
        color: root.pinned ? root.inkFg : Theme.text
        rotation: root.pinned ? 0 : 32
        Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        renderType: Text.QtRendering
    }

    HoverHandler { id: pinHover; cursorShape: Qt.PointingHandCursor }
    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (root.dockView)
                root.dockView.widgetPinned = !root.dockView.widgetPinned;
        }
    }
}
