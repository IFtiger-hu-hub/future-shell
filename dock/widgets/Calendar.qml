// widget: 日历
// span: 2
// desc: 公历与农历节气 · 交互式月历面板

import QtQuick
import ".."

Item {
    id: root

    property var dockView: null
    property bool vertical: false
    property int spanUnits: 2
    property int iconUnit: Config.iconSize
    property bool popupOpen: false

    readonly property int dayNum: WidgetService.now.getDate()
    readonly property int monthNum: WidgetService.now.getMonth() + 1
    readonly property var lunar: WidgetService.todayLunar
    readonly property string lunarLine: {
        if (lunar.term)
            return lunar.dayText + " · " + lunar.term;
        if (lunar.festival)
            return lunar.festival;
        return lunar.monthText + lunar.dayText;
    }

    // 1. Horizontal 2x1 / 3x1 layout
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        Rectangle {
            readonly property int boxSz: Math.max(26, Math.round(root.iconUnit * 0.72))
            width: boxSz
            height: boxSz
            radius: Math.max(6, Math.round(boxSz * 0.28))
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.15 : 0.25)

            Text {
                anchors.centerIn: parent
                text: String(root.dayNum)
                color: Theme.accent
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.37))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            width: Math.max(36, root.width - Math.round(root.iconUnit * 1.02))

            Text {
                width: parent.width
                text: root.spanUnits >= 3
                    ? (root.monthNum + "月 · " + WidgetService.weekdayText)
                    : WidgetService.weekdayText
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.28))
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                renderType: Text.QtRendering
            }

            Text {
                width: parent.width
                text: root.lunarLine
                color: root.lunar.isHighlight ? Theme.accent : Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.215))
                font.weight: root.lunar.isHighlight ? Font.DemiBold : Font.Medium
                elide: Text.ElideRight
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Vertical Dock 1x2 / 1x3 layout
    Column {
        visible: root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(3, Math.round(root.iconUnit * 0.06))
        width: parent.width - 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.monthNum + "月"
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
            font.weight: Font.Medium
            renderType: Text.QtRendering
        }

        Rectangle {
            readonly property int boxSz: Math.max(26, Math.round(root.iconUnit * 0.70))
            width: boxSz
            height: boxSz
            radius: Math.max(7, Math.round(boxSz * 0.28))
            anchors.horizontalCenter: parent.horizontalCenter
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.15 : 0.25)

            Text {
                anchors.centerIn: parent
                text: String(root.dayNum)
                color: Theme.accent
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(13, Math.round(root.iconUnit * 0.36))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.weekdayText
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.24))
            font.weight: Font.DemiBold
            renderType: Text.QtRendering
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: root.lunar.badgeText
            color: root.lunar.isHighlight ? Theme.accent : Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.20))
            font.weight: Font.Medium
            elide: Text.ElideRight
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
            text: WidgetService.weekdayText
            color: Theme.accent
            font.family: Theme.uiFont
            font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.22))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String(root.dayNum)
            color: Theme.text
            font.family: WidgetService.monoFont
            font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.38))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }
    }
}
