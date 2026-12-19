import QtQuick

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false

    width: 356
    height: 396
    radius: 22

    property int viewYear: WidgetService.now.getFullYear()
    property int viewMonth: WidgetService.now.getMonth()
    property var selectedDate: WidgetService.now

    onOpenedChanged: {
        if (opened)
            jumpToday();
    }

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
        anchors.margins: 16
        spacing: 10

        // Header: YYYY年 M月 + Prev / Today / Next
        Item {
            width: parent.width
            height: 36

            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                Text {
                    text: root.viewYear + "年 " + (root.viewMonth + 1) + "月"
                    font.family: Theme.uiFont
                    font.pixelSize: 16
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
                spacing: 5

                Rectangle {
                    width: 28
                    height: 28
                    radius: 9
                    color: prevHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "chevron_left"
                        font.family: Theme.symbolFont
                        font.pixelSize: 18
                        color: Theme.text
                    }
                    HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root.stepMonth(-1) }
                }

                Rectangle {
                    height: 28
                    width: 44
                    radius: 9
                    color: todayBtnHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "今天"
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }
                    HoverHandler { id: todayBtnHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root.jumpToday() }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 9
                    color: nextHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "chevron_right"
                        font.family: Theme.symbolFont
                        font.pixelSize: 18
                        color: Theme.text
                    }
                    HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: root.stepMonth(1) }
                }
            }
        }

        // Weekday Header (Monday-first)
        Row {
            width: parent.width
            height: 20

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
                    color: index >= 5 ? Theme.accent : Theme.textMuted
                }
            }
        }

        // 6 × 7 Month Grid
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
                    width: (parent.width - 18) / 7
                    height: 37
                    radius: 10
                    opacity: modelData.inMonth ? 1.0 : 0.42
                    color: modelData.isToday
                        ? Theme.accent
                        : (isSel
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.16 : 0.26)
                            : (dayHover.hovered ? Theme.cardHover : "transparent"))
                    border.width: (!modelData.isToday && isSel) ? 1.2 : 0
                    border.color: Theme.accent

                    Column {
                        anchors.centerIn: parent
                        spacing: 0

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String(dayCell.modelData.day)
                            font.family: WidgetService.monoFont
                            font.pixelSize: 13
                            font.weight: (dayCell.modelData.isToday || dayCell.isSel) ? Font.Bold : Font.DemiBold
                            color: dayCell.modelData.isToday
                                ? "#ffffff"
                                : (dayCell.modelData.isWeekend ? Theme.accent : Theme.text)
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: dayCell.modelData.lunar.badgeText
                            font.family: Theme.uiFont
                            font.pixelSize: 9
                            font.weight: dayCell.modelData.lunar.isHighlight ? Font.DemiBold : Font.Normal
                            color: dayCell.modelData.isToday
                                ? Qt.rgba(1, 1, 1, 0.92)
                                : (dayCell.modelData.lunar.isHighlight ? Theme.accent : Theme.textMuted)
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

        // Selected Date Lunar & Solar Term Footer Card
        Rectangle {
            width: parent.width
            height: 46
            radius: 13
            color: Theme.cardBg
            border.width: 1
            border.color: Theme.cardBorder

            Item {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatDate(root.selectedDate, "M月d日")
                            + " " + (WidgetService.weekdayNames[root.selectedDate.getDay()] || "")
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: Theme.text
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 18
                        width: relTxt.implicitWidth + 12
                        radius: 6
                        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.15)

                        Text {
                            id: relTxt
                            anchors.centerIn: parent
                            text: root.relativeDayTag
                            font.family: Theme.uiFont
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Theme.accent
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.selectedLunar.fullText
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: root.selectedLunar.isHighlight ? Font.DemiBold : Font.Medium
                    color: root.selectedLunar.isHighlight ? Theme.accent : Theme.textMuted
                }
            }
        }
    }
}
