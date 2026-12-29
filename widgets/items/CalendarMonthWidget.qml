import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod

// M3 Expressive Interactive Month-Navigating & Lunar/Holiday Inspecting Calendar (3x2)
Rectangle {
    id: root
    property int widgetCols: 3
    property int widgetRows: 2
    property bool previewMode: false

    property int monthOffset: 0
    property int selectedDay: 0

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property var nowDate: DockMod.WidgetService.now || new Date()
    readonly property int todayYear: nowDate.getFullYear()
    readonly property int todayMonth: nowDate.getMonth()
    readonly property int todayDay: nowDate.getDate()

    readonly property var viewBaseDate: new Date(todayYear, todayMonth + monthOffset, 1)
    readonly property int viewYear: viewBaseDate.getFullYear()
    readonly property int viewMonth: viewBaseDate.getMonth()
    readonly property int daysInViewMonth: new Date(viewYear, viewMonth + 1, 0).getDate()

    onViewYearChanged: {
        if (!previewMode)
            DockMod.WidgetService.ensureHolidaysForYear(viewYear);
    }

    readonly property int activeDay: {
        if (selectedDay >= 1 && selectedDay <= daysInViewMonth)
            return selectedDay;
        if (monthOffset === 0)
            return todayDay;
        return 1;
    }

    readonly property var inspectedDate: new Date(viewYear, viewMonth, activeDay)
    readonly property var inspectedLunar: {
        DockMod.WidgetService.holidayDataRevision;
        return DockMod.WidgetService.lunarForDate(inspectedDate);
    }
    readonly property string inspectedWeekday: DockMod.WidgetService.weekdayNames[inspectedDate.getDay()] || ""

    readonly property var monthCells: {
        DockMod.WidgetService.holidayDataRevision;
        const y = root.viewYear;
        const m = root.viewMonth;
        const firstDay = new Date(y, m, 1);
        const startOffset = (firstDay.getDay() + 6) % 7; // Monday = 0
        const days = root.daysInViewMonth;
        const out = [];
        for (let i = 0; i < startOffset; i++)
            out.push({ day: 0, tag: "" });
        for (let d = 1; d <= days; d++) {
            const hol = DockMod.WidgetService.holidayForDate(new Date(y, m, d));
            out.push({
                day: d,
                tag: hol ? (hol.isOffDay ? "休" : "班") : ""
            });
        }
        return out;
    }

    Row {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Left: Live Clock + Selected Date Lunar / Solar Term / Holiday Detail Column
        Rectangle {
            width: Math.round(parent.width * 0.34)
            height: parent.height
            radius: 20
            color: ThemeState.m3primaryContainer

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 2

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: DockMod.WidgetService.hh
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 28
                    font.weight: Font.Bold
                    lineHeight: 0.92
                    color: ThemeState.m3onPrimaryContainer
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: DockMod.WidgetService.mm
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 28
                    font.weight: Font.Bold
                    lineHeight: 0.92
                    color: ThemeState.m3primary
                }

                Item { width: 1; height: 4 }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: (root.viewMonth + 1) + "月" + root.activeDay + "日 · " + root.inspectedWeekday
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: ThemeState.m3onPrimaryContainer
                }

                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: root.inspectedLunar.monthText + root.inspectedLunar.dayText
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: ThemeState.m3onPrimaryContainer
                    opacity: 0.84
                }

                // Holiday / Festival / Solar Term pill
                Rectangle {
                    visible: root.inspectedLunar.holidayName !== "" || root.inspectedLunar.isMakeupWork || root.inspectedLunar.festival !== "" || root.inspectedLunar.term !== ""
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, festTxt.implicitWidth + 12)
                    height: 18
                    radius: 9
                    color: root.inspectedLunar.isMakeupWork ? ThemeState.m3errorContainer : ThemeState.m3primary

                    Text {
                        id: festTxt
                        anchors.centerIn: parent
                        width: parent.width - 8
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: {
                            const l = root.inspectedLunar;
                            if (l.isMakeupWork)
                                return (l.holidayName || "调休") + "补班";
                            if (l.isHolidayOff && l.holidayName)
                                return l.holidayName + "休";
                            return l.festival || l.term || "";
                        }
                        font.family: ThemeState.uiFont
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: root.inspectedLunar.isMakeupWork ? ThemeState.m3onErrorContainer : ThemeState.m3onPrimary
                    }
                }
            }
        }

        // Right: Interactive Month Calendar Grid with Prev / Today / Next Controls
        Rectangle {
            width: parent.width - Math.round(parent.width * 0.34) - 10
            height: parent.height
            radius: 20
            color: ThemeState.m3surfaceContainer

            Column {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 3

                // Month navigation header
                Item {
                    width: parent.width
                    height: 20

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.viewYear + "年 " + (root.viewMonth + 1) + "月"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        // Back to Today pill
                        Rectangle {
                            visible: root.monthOffset !== 0 || (root.selectedDay > 0 && root.selectedDay !== root.todayDay)
                            width: 20
                            height: 18
                            radius: 9
                            color: ThemeState.m3primary

                            Text {
                                anchors.centerIn: parent
                                text: "今"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                color: ThemeState.m3onPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.previewMode
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.monthOffset = 0;
                                    root.selectedDay = 0;
                                }
                            }
                        }

                        // Previous Month
                        Rectangle {
                            width: 20
                            height: 18
                            radius: 9
                            color: ThemeState.m3secondaryContainer

                            Md3Icon {
                                anchors.centerIn: parent
                                name: "chevron_left"
                                size: 14
                                color: ThemeState.m3onSecondaryContainer
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.previewMode
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.monthOffset -= 1;
                                    root.selectedDay = 1;
                                }
                            }
                        }

                        // Next Month
                        Rectangle {
                            width: 20
                            height: 18
                            radius: 9
                            color: ThemeState.m3secondaryContainer

                            Md3Icon {
                                anchors.centerIn: parent
                                name: "chevron_right"
                                size: 14
                                color: ThemeState.m3onSecondaryContainer
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.previewMode
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.monthOffset += 1;
                                    root.selectedDay = 1;
                                }
                            }
                        }
                    }
                }

                // Weekday headers
                Grid {
                    width: parent.width
                    columns: 7
                    Repeater {
                        model: ["一", "二", "三", "四", "五", "六", "日"]
                        Text {
                            required property string modelData
                            width: parent.width / 7
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            font.family: ThemeState.uiFont
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: ThemeState.m3onSurfaceVariant
                        }
                    }
                }

                // Interactive Day cells
                Grid {
                    width: parent.width
                    columns: 7
                    rowSpacing: 1

                    Repeater {
                        model: root.monthCells
                        Item {
                            required property var modelData
                            readonly property int dVal: modelData.day
                            readonly property string hTag: modelData.tag
                            readonly property bool isToday: root.monthOffset === 0 && dVal === root.todayDay && dVal > 0
                            readonly property bool isSelected: dVal > 0 && dVal === root.activeDay

                            width: parent.width / 7
                            height: 19

                            Rectangle {
                                visible: isToday || isSelected
                                anchors.centerIn: parent
                                width: 19
                                height: 19
                                radius: 9.5
                                color: isToday ? ThemeState.m3primary : "transparent"
                                border.width: (!isToday && isSelected) ? 1.5 : 0
                                border.color: ThemeState.m3primary
                            }

                            Text {
                                visible: dVal > 0
                                anchors.centerIn: parent
                                text: String(dVal)
                                font.family: ThemeState.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 10
                                font.weight: (isToday || isSelected) ? Font.Bold : Font.Medium
                                color: isToday ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                            }

                            // Statutory holiday (休) / makeup workday (班) corner dot
                            Rectangle {
                                visible: dVal > 0 && hTag !== ""
                                width: 4
                                height: 4
                                radius: 2
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 1
                                anchors.rightMargin: 2
                                color: hTag === "休" ? ThemeState.m3tertiary : ThemeState.m3error
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.previewMode && dVal > 0
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedDay = dVal
                            }
                        }
                    }
                }
            }
        }
    }
}
