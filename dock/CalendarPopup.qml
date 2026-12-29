import QtQuick

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false

    readonly property int baseWidth: 372
    readonly property int baseHeight: 438
    readonly property int minPopupWidth: 320
    readonly property int minPopupHeight: 368
    property real overrideWidth: 0
    property real overrideHeight: 0

    width: overrideWidth > 0 ? overrideWidth : baseWidth
    height: overrideHeight > 0 ? overrideHeight : baseHeight
    radius: 26

    readonly property color hairlineCol: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.075) : Qt.rgba(1, 1, 1, 0.09)
    readonly property color ringOutline: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"
    readonly property color holidayRed: Theme.glassLight ? "#C81E1E" : "#F87171"
    readonly property color holidayRedSoft: Theme.glassLight ? Qt.rgba(0.78, 0.12, 0.12, 0.10) : Qt.rgba(0.97, 0.44, 0.44, 0.18)
    readonly property color workdaySlate: Theme.glassLight ? "#475569" : "#CBD5E1"
    readonly property color workdaySlateSoft: Theme.glassLight ? Qt.rgba(0.28, 0.33, 0.41, 0.12) : Qt.rgba(0.80, 0.84, 0.88, 0.16)

    property int viewYear: WidgetService.now.getFullYear()
    property int viewMonth: WidgetService.now.getMonth()
    property var selectedDate: WidgetService.now

    onOpenedChanged: {
        if (opened) {
            jumpToday();
            WidgetService.ensureHolidaysForYear(viewYear);
        }
    }

    onViewYearChanged: WidgetService.ensureHolidaysForYear(viewYear)

    function sameDay(a, b) {
        return !!a && !!b
            && a.getFullYear() === b.getFullYear()
            && a.getMonth() === b.getMonth()
            && a.getDate() === b.getDate();
    }

    function stepMonth(delta) {
        let m = viewMonth + delta;
        let y = viewYear;
        while (m < 0) { m += 12; y -= 1; }
        while (m > 11) { m -= 12; y += 1; }
        viewYear = Math.max(1901, Math.min(2099, y));
        viewMonth = m;
    }

    function jumpToday() {
        const t = WidgetService.now;
        viewYear = t.getFullYear();
        viewMonth = t.getMonth();
        selectedDate = t;
    }

    readonly property var midMonthLunar: WidgetService.lunarForDate(new Date(viewYear, viewMonth, 15))
    readonly property var selectedLunar: WidgetService.lunarForDate(selectedDate || WidgetService.now)
    readonly property string relativeDayTag: {
        const sel = selectedDate || WidgetService.now;
        const t = WidgetService.now;
        const utcA = Date.UTC(sel.getFullYear(), sel.getMonth(), sel.getDate());
        const utcB = Date.UTC(t.getFullYear(), t.getMonth(), t.getDate());
        const diff = Math.round((utcA - utcB) / 86400000);
        if (diff === 0) return "今天";
        if (diff === 1) return "明天";
        if (diff === -1) return "昨天";
        if (diff === 2) return "后天";
        return diff > 0 ? (diff + "天后") : ((-diff) + "天前");
    }

    readonly property var monthCells: {
        const today = WidgetService.now;
        const first = new Date(viewYear, viewMonth, 1);
        const lead = (first.getDay() + 6) % 7; // Monday = 0 .. Sunday = 6
        const out = [];
        for (let i = 0; i < 42; i++) {
            const dObj = new Date(viewYear, viewMonth, 1 - lead + i);
            const dow = dObj.getDay();
            out.push({
                date: dObj,
                year: dObj.getFullYear(),
                month: dObj.getMonth(),
                day: dObj.getDate(),
                inMonth: dObj.getMonth() === viewMonth,
                isToday: root.sameDay(dObj, today),
                isWeekend: dow === 0 || dow === 6,
                lunar: WidgetService.lunarForDate(dObj)
            });
        }
        return out;
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.dockView)
                root.dockView.overWidget = hovered;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 12

        // Editorial Header: Bold YYYY年 M月 + Circular Outline Nav
        Item {
            width: parent.width
            height: 38

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Text {
                    text: root.viewYear + "年 " + (root.viewMonth + 1) + "月"
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 20
                    font.weight: Font.Bold
                    color: Theme.text
                }
                Text {
                    text: root.midMonthLunar.yearGanZhi + " · 农历" + root.midMonthLunar.monthText
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    color: Theme.textMuted
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: prevHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "chevron_left"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: Theme.text
                    }
                    HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root.stepMonth(-1) }
                }

                Rectangle {
                    height: 28
                    width: 44
                    radius: 14
                    color: todayBtnHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "今天"
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: Theme.text
                    }
                    HoverHandler { id: todayBtnHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root.jumpToday() }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: nextHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "chevron_right"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: Theme.text
                    }
                    HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root.stepMonth(1) }
                }

                WidgetPinButton {
                    dockView: root.dockView
                    buttonSize: 28
                }
            }
        }

        // Weekday Header (Monday-first)
        Row {
            width: parent.width
            height: 18

            Repeater {
                model: ["一", "二", "三", "四", "五", "六", "日"]

                Text {
                    required property string modelData
                    required property int index
                    width: parent.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: index >= 5 ? root.holidayRed : Theme.textMuted
                }
            }
        }

        // 6 × 7 Airy Month Grid directly on canvas
        Grid {
            width: parent.width
            columns: 7
            rowSpacing: 3
            columnSpacing: 3

            Repeater {
                model: root.monthCells

                Rectangle {
                    id: dayCell
                    required property var modelData
                    readonly property bool isSel: root.sameDay(modelData.date, root.selectedDate)
                    readonly property bool isOff: modelData.lunar.isHolidayOff === true
                    readonly property bool isWork: modelData.lunar.isMakeupWork === true
                    readonly property bool showWeekendTint: modelData.isWeekend && !isWork
                    width: (parent.width - 18) / 7
                    height: Math.max(31, Math.floor((root.height - 190) / 6))
                    radius: 12
                    opacity: modelData.inMonth ? 1.0 : 0.34
                    color: modelData.isToday
                        ? root.inkBg
                        : (isSel
                            ? Theme.wellInCard
                            : (isOff && modelData.inMonth
                                ? root.holidayRedSoft
                                : (dayHover.hovered ? Theme.wellInCard : "transparent")))
                    border.width: (!modelData.isToday && isSel) ? 1.2 : 0
                    border.color: root.inkBg

                    // Corner 休 / 班 badge
                    Text {
                        visible: dayCell.modelData.lunar.holidayTag !== ""
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 2
                        anchors.rightMargin: 4
                        text: dayCell.modelData.lunar.holidayTag
                        font.family: Theme.uiFont
                        font.pixelSize: 8
                        font.weight: Font.Bold
                        color: dayCell.modelData.isToday
                            ? Qt.rgba(root.inkFg.r, root.inkFg.g, root.inkFg.b, 0.85)
                            : (dayCell.isOff ? root.holidayRed : root.workdaySlate)
                    }

                    Column {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 1
                        spacing: 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String(dayCell.modelData.day)
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 13
                            font.weight: (dayCell.modelData.isToday || dayCell.isSel || dayCell.isOff) ? Font.Bold : Font.DemiBold
                            color: dayCell.modelData.isToday
                                ? root.inkFg
                                : (dayCell.isOff
                                    ? root.holidayRed
                                    : (dayCell.showWeekendTint ? root.holidayRed : Theme.text))
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dayCell.modelData.lunar.badgeText
                            font.family: Theme.uiFont
                            font.pixelSize: 9
                            font.weight: dayCell.modelData.lunar.isHighlight ? Font.DemiBold : Font.Normal
                            color: dayCell.modelData.isToday
                                ? Qt.rgba(root.inkFg.r, root.inkFg.g, root.inkFg.b, 0.78)
                                : (dayCell.isOff
                                    ? root.holidayRed
                                    : (dayCell.modelData.lunar.isHighlight ? Theme.accent : Theme.textMuted))
                        }
                    }

                    HoverHandler { id: dayHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            const cell = dayCell.modelData;
                            root.selectedDate = cell.date;
                            if (!cell.inMonth) {
                                root.viewYear = cell.year;
                                root.viewMonth = cell.month;
                            }
                        }
                    }
                }
            }
        }

        Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

        // Clean Editorial Selected-Day Footer directly on canvas (no boxy card)
        Item {
            width: parent.width
            height: 30

            Row {
                id: leftFooterRow
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property var _selDate: root.selectedDate || WidgetService.now
                    text: Qt.formatDate(_selDate, "M月d日")
                        + " " + (WidgetService.weekdayNames[_selDate.getDay()] || "")
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: Theme.text
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18
                    width: relTxt.implicitWidth + 10
                    radius: 9
                    color: Theme.wellInCard

                    Text {
                        id: relTxt
                        anchors.centerIn: parent
                        text: root.relativeDayTag
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.text
                    }
                }

                Rectangle {
                    visible: root.selectedLunar.holidayTag !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18
                    width: holBadgeTxt.implicitWidth + 10
                    radius: 9
                    color: root.selectedLunar.isHolidayOff ? root.holidayRedSoft : root.workdaySlateSoft

                    Text {
                        id: holBadgeTxt
                        anchors.centerIn: parent
                        text: root.selectedLunar.isHolidayOff ? "休" : "班"
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: root.selectedLunar.isHolidayOff ? root.holidayRed : root.workdaySlate
                    }
                }
            }

            Text {
                anchors.left: leftFooterRow.right
                anchors.leftMargin: 8
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                horizontalAlignment: Text.AlignRight
                text: root.selectedLunar.fullText
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.weight: root.selectedLunar.isHighlight ? Font.DemiBold : Font.Medium
                color: root.selectedLunar.isHolidayOff
                    ? root.holidayRed
                    : (root.selectedLunar.isHighlight ? Theme.accent : Theme.textMuted)
                elide: Text.ElideLeft
            }
        }
    }
}
