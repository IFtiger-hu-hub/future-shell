// widget: 日历
// span: 2
// minSpan: 1
// priority: 50
// popup: CalendarPopup.qml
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
    readonly property color holidayRed: Theme.glassLight ? "#C81E1E" : "#F87171"
    readonly property color dateAccent: lunar.isHolidayOff ? holidayRed : Theme.accent
    readonly property string lunarLine: {
        if (lunar.isHolidayOff && lunar.holidayName !== "")
            return lunar.holidayName;
        if (lunar.isMakeupWork)
            return "补班 · " + lunar.dayText;
        if (lunar.term)
            return lunar.term + " · " + lunar.dayText;
        if (lunar.festival)
            return lunar.festival;
        return lunar.monthText + lunar.dayText;
    }

    // 1. Horizontal 2x1 / 3x1: Oversized editorial day numeral + crisp vertical accent bar + month/weekday & lunar
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(7, Math.round(root.iconUnit * 0.16))

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(28, Math.round(root.iconUnit * 0.58))
            height: Math.max(28, Math.round(root.iconUnit * 0.58))
            radius: Math.round(height * 0.38)
            color: root.lunar.isHolidayOff ? Theme.m3errorContainer : Theme.m3primaryContainer

            Text {
                anchors.centerIn: parent
                text: String(root.dayNum)
                color: root.lunar.isHolidayOff ? Theme.m3onErrorContainer : Theme.m3onPrimaryContainer
                font.family: Theme.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(15, Math.round(root.iconUnit * 0.38))
                font.weight: Font.Bold
                lineHeight: 0.90
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            Row {
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.monthNum + "月 · " + WidgetService.weekdayText
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.22))
                    font.weight: Font.DemiBold
                    lineHeight: 1.05
                    renderType: Text.QtRendering
                }

                Text {
                    visible: root.lunar.holidayTag !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.lunar.holidayTag
                    color: root.lunar.isHolidayOff ? root.holidayRed : Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.18))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
            }

            Text {
                text: root.lunarLine
                color: root.lunar.isHolidayOff
                    ? root.holidayRed
                    : (root.lunar.isHighlight ? Theme.accent : Theme.textMuted)
                font.family: Theme.uiFont
                font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.195))
                font.weight: root.lunar.isHighlight ? Font.DemiBold : Font.Medium
                lineHeight: 1.05
                elide: Text.ElideRight
                maximumLineCount: 1
                renderType: Text.QtRendering
            }
        }
    }

    // 2. Vertical Dock 1x2 / 1x3 layout
    Column {
        visible: root.vertical && root.spanUnits >= 2
        anchors.centerIn: parent
        spacing: Math.max(2, Math.round(root.iconUnit * 0.05))
        width: parent.width - 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.monthNum + "月"
            color: root.dateAccent
            font.family: Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String(root.dayNum)
            color: root.lunar.isHolidayOff ? root.holidayRed : Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(16, Math.round(root.iconUnit * 0.46))
            font.weight: Font.Bold
            lineHeight: 0.90
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: WidgetService.weekdayText
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.21))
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
            text: WidgetService.weekdayText
            color: root.dateAccent
            font.family: Theme.uiFont
            font.pixelSize: Math.max(8, Math.round(root.iconUnit * 0.20))
            font.weight: Font.Bold
            renderType: Text.QtRendering
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String(root.dayNum)
            color: root.lunar.isHolidayOff ? root.holidayRed : Theme.text
            font.family: Theme.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: Math.max(14, Math.round(root.iconUnit * 0.40))
            font.weight: Font.Bold
            lineHeight: 0.92
            renderType: Text.QtRendering
        }
    }
}
