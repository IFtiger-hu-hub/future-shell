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
    readonly property color holidayRed: Theme.glassLight ? "#DC2626" : "#FF6B6B"
    readonly property color holidayRedSoft: Theme.glassLight ? Qt.rgba(0.86, 0.15, 0.15, 0.14) : Qt.rgba(1.0, 0.42, 0.42, 0.22)
    readonly property color workdaySlate: Theme.glassLight ? "#475569" : "#CBD5E1"
    readonly property color workdaySlateSoft: Theme.glassLight ? Qt.rgba(0.28, 0.33, 0.41, 0.14) : Qt.rgba(0.80, 0.84, 0.88, 0.18)
    readonly property color calBadgeAccent: lunar.isHolidayOff ? holidayRed : Theme.accent
    readonly property string lunarLine: {
        if (lunar.isHolidayOff && lunar.holidayName !== "")
            return lunar.holidayName + " · " + lunar.dayText;
        if (lunar.isMakeupWork)
            return "调休补班 · " + lunar.dayText;
        if (lunar.term)
            return lunar.dayText + " · " + lunar.term;
        if (lunar.festival)
            return lunar.festival;
        return lunar.monthText + lunar.dayText;
    }

    // 1. Horizontal 2x1 / 3x1 layout
    Row {
        visible: !root.vertical && root.spanUnits >= 2
        anchors.fill: parent
        anchors.leftMargin: Math.max(8, Math.round(root.iconUnit * 0.16))
        anchors.rightMargin: Math.max(8, Math.round(root.iconUnit * 0.14))
        spacing: Math.max(6, Math.round(root.iconUnit * 0.14))

        // Mini tear-off calendar icon badge (header bar + crisp date number)
        Item {
            readonly property int boxSz: Math.max(26, Math.round(root.iconUnit * 0.68))
            readonly property int boxR: Math.max(6, Math.round(boxSz * 0.26))
            readonly property int hdrH: Math.max(8, Math.round(boxSz * 0.31))
            width: boxSz
            height: boxSz
            anchors.verticalCenter: parent.verticalCenter

            // White/card bottom body
            Rectangle {
                anchors.fill: parent
                radius: parent.boxR
                color: Theme.glassLight ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.11)
            }

            // Rounded top header bar
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.hdrH
                topLeftRadius: parent.boxR
                topRightRadius: parent.boxR
                bottomLeftRadius: 0
                bottomRightRadius: 0
                color: root.calBadgeAccent

                Text {
                    anchors.centerIn: parent
                    text: root.monthNum + "月"
                    color: "#FFFFFF"
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(6, Math.round(parent.height * 0.72))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
            }

            // Crisp outer border overlay matching rounded shape
            Rectangle {
                anchors.fill: parent
                radius: parent.boxR
                color: "transparent"
                border.width: 1
                border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(1, Math.round(parent.height * 0.09))
                text: String(root.dayNum)
                color: root.lunar.isHolidayOff ? root.holidayRed : Theme.text
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.32))
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1.5
            width: Math.max(36, parent.width - Math.max(26, Math.round(root.iconUnit * 0.68)) - parent.spacing)

            Row {
                width: parent.width
                spacing: 4

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.spanUnits >= 3
                        ? (root.monthNum + "月" + root.dayNum + "日 · " + WidgetService.weekdayText)
                        : WidgetService.weekdayText
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(10, Math.round(root.iconUnit * 0.265))
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, parent.width - (holPill.visible ? (holPill.width + 4) : 0))
                    renderType: Text.QtRendering
                }

                Rectangle {
                    id: holPill
                    visible: root.lunar.holidayTag !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    radius: 4
                    color: root.lunar.isHolidayOff ? root.holidayRedSoft : root.workdaySlateSoft

                    Text {
                        anchors.centerIn: parent
                        text: root.lunar.holidayTag
                        color: root.lunar.isHolidayOff ? root.holidayRed : root.workdaySlate
                        font.family: Theme.uiFont
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        renderType: Text.QtRendering
                    }
                }
            }

            Text {
                width: parent.width
                text: root.lunarLine
                color: root.lunar.isHolidayOff
                    ? root.holidayRed
                    : (root.lunar.isHighlight ? Theme.accent : Theme.textMuted)
                font.family: Theme.uiFont
                font.pixelSize: Math.max(9, Math.round(root.iconUnit * 0.205))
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

        Item {
            readonly property int boxSz: Math.max(26, Math.round(root.iconUnit * 0.68))
            readonly property int boxR: Math.max(7, Math.round(boxSz * 0.26))
            readonly property int hdrH: Math.max(8, Math.round(boxSz * 0.31))
            width: boxSz
            height: boxSz
            anchors.horizontalCenter: parent.horizontalCenter

            Rectangle {
                anchors.fill: parent
                radius: parent.boxR
                color: Theme.glassLight ? "#FFFFFF" : Qt.rgba(1, 1, 1, 0.11)
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: parent.hdrH
                topLeftRadius: parent.boxR
                topRightRadius: parent.boxR
                bottomLeftRadius: 0
                bottomRightRadius: 0
                color: root.calBadgeAccent

                Text {
                    anchors.centerIn: parent
                    text: root.monthNum + "月"
                    color: "#FFFFFF"
                    font.family: Theme.uiFont
                    font.pixelSize: Math.max(6, Math.round(parent.height * 0.72))
                    font.weight: Font.Bold
                    renderType: Text.QtRendering
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.boxR
                color: "transparent"
                border.width: 1
                border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.12)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.max(1, Math.round(parent.height * 0.09))
                text: String(root.dayNum)
                color: root.lunar.isHolidayOff ? root.holidayRed : Theme.text
                font.family: WidgetService.monoFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.max(12, Math.round(root.iconUnit * 0.32))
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
