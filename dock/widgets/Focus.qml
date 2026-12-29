// widget: 番茄专注
// span: 2
// minSpan: 1
// priority: 68
// popup: ClockPopup.qml
// desc: 波浪倒计时进度 · 联动时钟专注模式

import QtQuick
import ".."
import "../../tray/theme"
import "../../shared"

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property bool running: WidgetService.timerRunning
    readonly property real progress: WidgetService.timerTotalSec > 0
        ? Math.max(0, Math.min(1, 1 - WidgetService.timerRemainSec / WidgetService.timerTotalSec))
        : 0

    // Horizontal 2x1 / 3x1
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        anchors.rightMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Item {
            width: Math.max(26, Math.round(root.iconUnit * 0.56))
            height: width
            anchors.verticalCenter: parent.verticalCenter

            M3ExpressiveShape {
                anchors.fill: parent
                shapeKind: "scallop8"
                lobeDepth: 0.08
                fillColor: root.running ? ThemeState.m3tertiary : ThemeState.m3primaryContainer
            }

            Text {
                anchors.centerIn: parent
                text: root.running ? "timer" : "hourglass_top"
                font.family: Theme.symbolFont
                font.pixelSize: Math.max(14, Math.round(parent.width * 0.54))
                font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
                color: root.running ? ThemeState.m3onTertiary : ThemeState.m3onPrimaryContainer
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(24, parent.width - Math.max(26, Math.round(root.iconUnit * 0.56)) - parent.spacing)
            spacing: 2

            Text {
                text: WidgetService.formatDurationSec(WidgetService.timerRemainSec)
                color: root.running ? ThemeState.m3tertiary : Theme.text
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.27))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }

            M3WavyLine {
                width: parent.width
                height: 10
                progress: root.running ? Math.max(0.10, root.progress) : 0.45
                activeColor: root.running ? ThemeState.m3tertiary : ThemeState.m3primary
                trackColor: ThemeState.m3primaryContainer
                strokeWidth: 2.2
                amplitude: 2.0
                wavelength: 11
                animated: root.running && root.visible && (!root.dockView || root.dockView.revealed)
            }
        }
    }

    // Compact 1x1 / Vertical
    Column {
        visible: root.vertical || root.spanUnits < 2
        anchors.centerIn: parent
        spacing: 1

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "timer"
            font.family: Theme.symbolFont
            font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.34))
            font.variableAxes: ({ "FILL": 1.0, "wght": 600, "GRAD": 0, "opsz": 20 })
            color: root.running ? ThemeState.m3tertiary : ThemeState.m3primary
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Math.ceil(WidgetService.timerRemainSec / 60) + "m"
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.22))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
    }
}
