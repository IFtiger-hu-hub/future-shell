// widget: 时间
// span: 2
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
    readonly property string subLabel: {
        if (hasTimerActive)
            return WidgetService.timerFinishedPulse ? "已到时" : WidgetService.formatDurationSec(WidgetService.timerRemainSec);
        if (spanUnits >= 3)
            return (WidgetService.now.getMonth() + 1) + "月" + WidgetService.now.getDate() + "日 · " + WidgetService.weekdayText;
        return WidgetService.weekdayText + " · " + WidgetService.periodText;
    }

    // 1. Horizontal 2x1 / 3x1 layout
    Column {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(0, Math.round(root.iconUnit * 0.02))

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (root.spanUnits >= 3 && WidgetService.needSecondTick)
                ? (WidgetService.hhmm + ":" + WidgetService.ss)
                : WidgetService.hhmm
            color: Theme.text
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.40))
            font.weight: Font.Bold
            lineHeight: 0.96
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 3

            Rectangle {
                visible: root.hasTimerActive
                width: 5
                height: 5
                radius: 2.5
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.accent
            }

            Text {
                text: root.subLabel
                color: root.hasTimerActive ? Theme.accent : Theme.textMuted
                font.family: root.hasTimerActive ? WidgetService.monoFont : Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.22))
                font.weight: root.hasTimerActive ? Font.DemiBold : Font.Medium
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Vertical Dock 1x2 / 1x3 layout (transposed cleanly so vertical dock never widens!)
    Column {
        visible: root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(2, Math.round(root.iconUnit * 0.06))

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.hh
            color: Theme.text
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.39))
            font.weight: Font.Bold
            lineHeight: 0.92
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(8, Math.round(root.iconUnit * 0.24))
            height: 2
            radius: 1
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.72)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.mm
            color: Theme.text
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.39))
            font.weight: Font.Bold
            lineHeight: 0.92
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.hasTimerActive
                ? WidgetService.formatDurationSec(WidgetService.timerRemainSec)
                : WidgetService.weekdayText
            color: root.hasTimerActive ? Theme.accent : Theme.textMuted
            font.family: root.hasTimerActive ? WidgetService.monoFont : Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
            font.weight: Font.Medium
            font.hintingPreference: Font.PreferNoHinting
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
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.33))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.mm
            color: Theme.accent
            font.family: WidgetService.monoFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(11, Math.round(root.iconUnit * 0.33))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }
    }
}
