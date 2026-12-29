import QtQuick
import "../tray/theme"
import "../tray/components"

// High-contrast tactile pill CTA button (solid black in light mode / crisp white in dark mode,
// morphing smoothly to soft neutral gray when switched to secondary / Undo state).
Rectangle {
    id: pill

    property string label: ""
    property string iconName: ""
    property bool primary: true
    property bool enabledClick: true
    property int pillHeight: 26
    property int horizontalPad: 11
    property int fontSize: 10

    signal clicked()

    readonly property bool isLight: ThemeState.isLight
    readonly property bool hovered: hitArea.containsMouse && enabledClick

    readonly property color fillBg: {
        if (primary) {
            if (isLight)
                return hovered ? "#262A30" : "#111315";
            return hovered ? "#E2E5EB" : "#F4F5F7";
        }
        if (isLight)
            return hovered ? "#E5E8ED" : "#F1F3F5";
        return hovered ? "#323741" : "#272B33";
    }

    readonly property color fgColor: {
        if (primary)
            return isLight ? "#FFFFFF" : "#111315";
        return isLight ? "#1E2228" : "#E6E8EE";
    }

    height: pillHeight
    width: contentRow.implicitWidth + horizontalPad * 2
    radius: Math.round(pillHeight / 2)
    color: fillBg
    opacity: enabledClick ? 1.0 : 0.45
    scale: (hitArea.pressed && enabledClick) ? 0.95 : 1.0

    Behavior on color { ColorAnimation { duration: 150 } }
    Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

    Row {
        id: contentRow
        anchors.centerIn: parent
        spacing: 4

        Md3Icon {
            visible: pill.iconName !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: pill.iconName
            size: pill.fontSize + 3
            weight: 700
            color: pill.fgColor
        }

        Text {
            visible: pill.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: pill.label
            font.family: ThemeState.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: pill.fontSize
            font.weight: Font.Bold
            color: pill.fgColor
        }
    }

    MouseArea {
        id: hitArea
        anchors.fill: parent
        enabled: pill.enabledClick
        hoverEnabled: true
        cursorShape: pill.enabledClick ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: pill.clicked()
    }
}
