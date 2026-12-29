// widget: 时间
// span: 2
// minSpan: 1
// priority: 90
// popup: ClockPopup.qml
// desc: 实时时钟 · 世界时间 · 倒计时与秒表

import QtQuick
import ".."

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property bool hasTimerActive: WidgetService.timerRunning || WidgetService.timerFinishedPulse
    readonly property color timerAmber: Theme.m3tertiary
    readonly property real timerProgress: WidgetService.timerTotalSec > 0
        ? Math.max(0, Math.min(1, 1 - WidgetService.timerRemainSec / WidgetService.timerTotalSec))
        : 0

    // M3 Expressive bottom progress bar when countdown is active (inset to clear rounded tileCard corners)
    Rectangle {
        visible: root.hasTimerActive
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Math.max(12, Math.round(root.iconUnit * 0.28))
        anchors.rightMargin: Math.max(12, Math.round(root.iconUnit * 0.28))
        anchors.bottomMargin: 3
        height: 4
        radius: 2
        color: Theme.m3tertiaryContainer

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            radius: 2
            width: parent.width * (WidgetService.timerFinishedPulse ? 1.0 : root.timerProgress)
            color: root.timerAmber
            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
    }

    // 1. Horizontal 2x1 / 3x1: Swiss editorial split (Bold hero HH:MM | crisp vertical hairline | stacked meta)
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(6, Math.round(root.iconUnit * 0.16))

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                text: WidgetService.hh
                color: Theme.text
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.43))
                font.weight: Font.Bold
                lineHeight: 0.92
                renderType: Text.QtRendering
            }
            Text {
                text: ":"
                color: root.hasTimerActive ? root.timerAmber : Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.38))
                font.weight: Font.Bold
                lineHeight: 0.92
                renderType: Text.QtRendering
            }
            Text {
                id: mmText
                text: WidgetService.mm
                color: Theme.text
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.43))
                font.weight: Font.Bold
                lineHeight: 0.92
                renderType: Text.QtRendering
            }
            Text {
                visible: root.spanUnits >= 3 && WidgetService.needSecondTick
                anchors.baseline: mmText.baseline
                text: ":" + WidgetService.ss
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.24))
                font.weight: Font.DemiBold
                renderType: Text.QtRendering
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: Math.max(16, Math.round(root.iconUnit * 0.44))
            radius: 1.5
            color: Theme.m3primaryContainer
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Text {
                text: root.hasTimerActive
                    ? (WidgetService.timerFinishedPulse ? "已到时" : WidgetService.formatDurationSec(WidgetService.timerRemainSec))
                    : WidgetService.weekdayText
                color: root.hasTimerActive ? root.timerAmber : Theme.text
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.22))
                font.weight: Font.DemiBold
                lineHeight: 1.05
                renderType: Text.QtRendering
            }

            Text {
                text: root.hasTimerActive
                    ? "倒计时"
                    : (root.spanUnits >= 3
                        ? ((WidgetService.now.getMonth() + 1) + "/" + WidgetService.now.getDate() + " " + WidgetService.periodText)
                        : WidgetService.periodText)
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.19))
                font.weight: Font.Medium
                lineHeight: 1.05
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Vertical Dock 1x2 / 1x3 layout
    Column {
        visible: root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(2, Math.round(root.iconUnit * 0.05))

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.hh
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.40))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(8, Math.round(root.iconUnit * 0.22))
            height: 1.5
            radius: 0.75
            color: root.hasTimerActive ? root.timerAmber : Theme.textMuted
            opacity: 0.55
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.mm
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.40))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.hasTimerActive
                ? WidgetService.formatDurationSec(WidgetService.timerRemainSec)
                : WidgetService.weekdayText
            color: root.hasTimerActive ? root.timerAmber : Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.20))
            font.weight: Font.Medium
            renderType: Text.QtRendering
        }
    }

    // 3. Compact 1x1 layout
    Column {
        visible: root.spanUnits === 1
        anchors.centerIn: parent
        spacing: 0

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.hh
            color: Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.35))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.mm
            color: root.hasTimerActive ? root.timerAmber : Theme.textMuted
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.35))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }
    }
}
