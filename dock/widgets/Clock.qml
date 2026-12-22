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
    readonly property real timerProgress: WidgetService.timerTotalSec > 0
        ? Math.max(0, Math.min(1, 1 - WidgetService.timerRemainSec / WidgetService.timerTotalSec))
        : 0
    readonly property string subLabel: {
        if (hasTimerActive)
            return WidgetService.timerFinishedPulse ? "已到时" : WidgetService.formatDurationSec(WidgetService.timerRemainSec);
        if (spanUnits >= 3)
            return (WidgetService.now.getMonth() + 1) + "月" + WidgetService.now.getDate() + "日 · " + WidgetService.weekdayText;
        return WidgetService.weekdayText + " · " + WidgetService.periodText;
    }

    // Subtle bottom countdown progress hairline while timer is active
    Rectangle {
        visible: root.hasTimerActive
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 2.5
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: parent.width * (WidgetService.timerFinishedPulse ? 1.0 : root.timerProgress)
            color: Theme.accent
            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
    }

    // 1. Horizontal 2x1 / 3x1 layout
    Column {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(1, Math.round(root.iconUnit * 0.03))

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 0

            Text {
                text: WidgetService.hh
                color: Theme.text
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.39))
                font.weight: Font.Bold
                lineHeight: 0.98
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                text: ":"
                color: root.hasTimerActive ? Theme.accent : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.55)
                font.family: WidgetService.monoFont
                font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.37))
                font.weight: Font.Bold
                lineHeight: 0.98
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                id: mmText
                text: WidgetService.mm
                color: Theme.text
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.39))
                font.weight: Font.Bold
                lineHeight: 0.98
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                visible: root.spanUnits >= 3 && WidgetService.needSecondTick
                anchors.baseline: mmText.baseline
                text: ":" + WidgetService.ss
                color: Theme.textMuted
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.24))
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4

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
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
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
