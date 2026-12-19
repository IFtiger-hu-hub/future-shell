import QtQuick

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false
    property int tabIndex: 0

    width: 348
    height: 326
    radius: 22

    onOpenedChanged: WidgetService.detailClockOpen = opened
    Component.onCompleted: {
        if (opened)
            WidgetService.detailClockOpen = true;
    }
    Component.onDestruction: {
        if (WidgetService.detailClockOpen)
            WidgetService.detailClockOpen = false;
    }

    readonly property var worldCities: [
        { name: "本地", tag: "当前时区", local: true, offset: 0 },
        { name: "东京", tag: "UTC+9", local: false, offset: 9 },
        { name: "伦敦", tag: "UTC+0", local: false, offset: 0 },
        { name: "纽约", tag: "UTC-5", local: false, offset: -5 }
    ]
    readonly property var timerPresets: [
        { label: "5分", min: 5 },
        { label: "15分", min: 15 },
        { label: "25分 番茄", min: 25 },
        { label: "45分", min: 45 }
    ]

    HoverHandler {
        onHoveredChanged: {
            if (root.dockView)
                root.dockView.overWidget = hovered;
        }
    }

    Column {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Segmented 3-tab header: 时钟 / 倒计时 / 秒表
        Rectangle {
            width: parent.width
            height: 34
            radius: 11
            color: Theme.cardBg
            border.width: 1
            border.color: Theme.cardBorder

            Row {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    model: [
                        { title: "时钟", icon: "schedule", activeDot: false },
                        { title: "倒计时", icon: "timer", activeDot: WidgetService.timerRunning },
                        { title: "秒表", icon: "av_timer", activeDot: WidgetService.stopwatchRunning }
                    ]

                    Rectangle {
                        id: tabBtn
                        required property var modelData
                        required property int index
                        readonly property bool current: root.tabIndex === index
                        width: (parent.width - 8) / 3
                        height: parent.height
                        radius: 8
                        color: current
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.18 : 0.28)
                            : (tabHover.hovered ? Theme.cardHover : "transparent")
                        border.width: current ? 1 : 0
                        border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)

                        Row {
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tabBtn.modelData.icon
                                font.family: Theme.symbolFont
                                font.pixelSize: 15
                                color: tabBtn.current ? Theme.accent : Theme.textMuted
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: tabBtn.modelData.title
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                font.weight: tabBtn.current ? Font.DemiBold : Font.Medium
                                color: tabBtn.current ? Theme.accent : Theme.text
                            }
                            Rectangle {
                                visible: tabBtn.modelData.activeDot
                                anchors.verticalCenter: parent.verticalCenter
                                width: 6
                                height: 6
                                radius: 3
                                color: Theme.accent
                            }
                        }

                        HoverHandler { id: tabHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.tabIndex = tabBtn.index
                        }
                    }
                }
            }
        }

        // ─────────────── Tab 0: Clock & World Time ───────────────
        Column {
            visible: root.tabIndex === 0
            width: parent.width
            spacing: 10

            Rectangle {
                width: parent.width
                height: 112
                radius: 16
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder

                Column {
                    anchors.centerIn: parent
                    spacing: 4

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4

                        Text {
                            text: WidgetService.hhmm
                            font.family: WidgetService.monoFont
                            font.pixelSize: 38
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                        Column {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 5
                            spacing: 1

                            Text {
                                text: WidgetService.periodText
                                font.family: Theme.uiFont
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: Theme.accent
                            }
                            Text {
                                text: ":" + WidgetService.ss
                                font.family: WidgetService.monoFont
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: Theme.textMuted
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDate(WidgetService.now, "yyyy年M月d日") + " · " + WidgetService.weekdayText
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: WidgetService.todayLunar.yearGanZhi + " · " + WidgetService.todayLunar.fullText
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        color: WidgetService.todayLunar.isHighlight ? Theme.accent : Theme.textMuted
                    }
                }
            }

            Grid {
                width: parent.width
                columns: 2
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: root.worldCities

                    Rectangle {
                        required property var modelData
                        width: (parent.width - 8) / 2
                        height: 60
                        radius: 13
                        color: Theme.cardBg
                        border.width: 1
                        border.color: Theme.cardBorder

                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12

                            Column {
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2

                                Text {
                                    text: modelData.name
                                    font.family: Theme.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: Theme.text
                                }
                                Text {
                                    text: modelData.tag
                                    font.family: Theme.uiFont
                                    font.pixelSize: 10
                                    color: Theme.textMuted
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.local ? WidgetService.hhmm : WidgetService.worldTimeText(modelData.offset)
                                font.family: WidgetService.monoFont
                                font.pixelSize: 17
                                font.weight: Font.Bold
                                color: modelData.local ? Theme.accent : Theme.text
                            }
                        }
                    }
                }
            }
        }

        // ─────────────── Tab 1: Countdown Timer ───────────────
        Column {
            visible: root.tabIndex === 1
            width: parent.width
            spacing: 12

            Row {
                width: parent.width
                spacing: 6

                Repeater {
                    model: root.timerPresets

                    Rectangle {
                        id: presetBtn
                        required property var modelData
                        readonly property bool chosen: WidgetService.timerTotalSec === modelData.min * 60
                        width: (parent.width - 18) / 4
                        height: 30
                        radius: 9
                        color: chosen
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.18 : 0.28)
                            : (presetHover.hovered ? Theme.cardHover : Theme.cardBg)
                        border.width: 1
                        border.color: chosen ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5) : Theme.cardBorder

                        Text {
                            anchors.centerIn: parent
                            text: presetBtn.modelData.label
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.weight: presetBtn.chosen ? Font.DemiBold : Font.Medium
                            color: presetBtn.chosen ? Theme.accent : Theme.text
                        }

                        HoverHandler { id: presetHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: WidgetService.setTimerPreset(presetBtn.modelData.min)
                        }
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 142
                radius: 16
                color: Theme.cardBg
                border.width: 1
                border.color: WidgetService.timerFinishedPulse ? Theme.accent : Theme.cardBorder

                Column {
                    anchors.centerIn: parent
                    width: parent.width - 28
                    spacing: 12

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 16

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 17
                            anchors.verticalCenter: parent.verticalCenter
                            color: minusHover.hovered ? Theme.pillHover : Theme.pillBg
                            border.width: 1
                            border.color: Theme.pillBorder
                            Text {
                                anchors.centerIn: parent
                                text: "-1m"
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            HoverHandler { id: minusHover; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: WidgetService.adjustTimerMinutes(-1) }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.formatDurationSec(WidgetService.timerRemainSec)
                            font.family: WidgetService.monoFont
                            font.pixelSize: 40
                            font.weight: Font.Bold
                            color: WidgetService.timerRunning ? Theme.accent : Theme.text
                        }

                        Rectangle {
                            width: 34
                            height: 34
                            radius: 17
                            anchors.verticalCenter: parent.verticalCenter
                            color: plusHover.hovered ? Theme.pillHover : Theme.pillBg
                            border.width: 1
                            border.color: Theme.pillBorder
                            Text {
                                anchors.centerIn: parent
                                text: "+1m"
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            HoverHandler { id: plusHover; cursorShape: Qt.PointingHandCursor }
                            MouseArea { anchors.fill: parent; onClicked: WidgetService.adjustTimerMinutes(1) }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Theme.track

                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, WidgetService.timerTotalSec > 0
                                ? (WidgetService.timerRemainSec / WidgetService.timerTotalSec) : 0))
                            height: parent.height
                            radius: 3
                            color: Theme.accent
                            Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                        }
                    }
                }
            }

            Row {
                width: parent.width
                spacing: 10

                Rectangle {
                    width: (parent.width - 10) * 0.64
                    height: 40
                    radius: 12
                    color: startTimerHover.hovered ? Qt.lighter(Theme.accent, 1.07) : Theme.accent

                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.timerRunning ? "pause" : "play_arrow"
                            font.family: Theme.symbolFont
                            font.pixelSize: 18
                            color: "#ffffff"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.timerRunning ? "暂停计时" : "开始倒计时"
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                    }

                    HoverHandler { id: startTimerHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: WidgetService.toggleTimer() }
                }

                Rectangle {
                    width: (parent.width - 10) * 0.36
                    height: 40
                    radius: 12
                    color: resetTimerHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Row {
                        anchors.centerIn: parent
                        spacing: 4
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "restart_alt"
                            font.family: Theme.symbolFont
                            font.pixelSize: 16
                            color: Theme.text
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "重置"
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Medium
                            color: Theme.text
                        }
                    }

                    HoverHandler { id: resetTimerHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: WidgetService.resetTimer() }
                }
            }
        }

        // ─────────────── Tab 2: Stopwatch ───────────────
        Column {
            visible: root.tabIndex === 2
            width: parent.width
            spacing: 10

            Rectangle {
                width: parent.width
                height: 76
                radius: 15
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder

                Text {
                    anchors.centerIn: parent
                    text: WidgetService.formatStopwatch(WidgetService.stopwatchElapsedMs)
                    font.family: WidgetService.monoFont
                    font.pixelSize: 34
                    font.weight: Font.Bold
                    color: WidgetService.stopwatchRunning ? Theme.accent : Theme.text
                }
            }

            Row {
                width: parent.width
                spacing: 8

                Rectangle {
                    width: (parent.width - 16) * 0.44
                    height: 36
                    radius: 11
                    color: swToggleHover.hovered ? Qt.lighter(Theme.accent, 1.07) : Theme.accent

                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.stopwatchRunning ? "pause" : "play_arrow"
                            font.family: Theme.symbolFont
                            font.pixelSize: 17
                            color: "#ffffff"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.stopwatchRunning ? "暂停" : "开始"
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                    }

                    HoverHandler { id: swToggleHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: WidgetService.toggleStopwatch() }
                }

                Rectangle {
                    width: (parent.width - 16) * 0.28
                    height: 36
                    radius: 11
                    opacity: WidgetService.stopwatchElapsedMs > 0 ? 1.0 : 0.45
                    color: swLapHover.hovered && WidgetService.stopwatchElapsedMs > 0 ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "计次"
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }

                    HoverHandler { id: swLapHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        enabled: WidgetService.stopwatchElapsedMs > 0
                        onClicked: WidgetService.lapStopwatch()
                    }
                }

                Rectangle {
                    width: (parent.width - 16) * 0.28
                    height: 36
                    radius: 11
                    opacity: (WidgetService.stopwatchElapsedMs > 0 || WidgetService.stopwatchLaps.length > 0) ? 1.0 : 0.45
                    color: swResetHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "清零"
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }

                    HoverHandler { id: swResetHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: WidgetService.resetStopwatch()
                    }
                }
            }

            Rectangle {
                width: parent.width
                height: 110
                radius: 14
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder
                clip: true

                Text {
                    visible: WidgetService.stopwatchLaps.length === 0
                    anchors.centerIn: parent
                    text: "点击「计次」可记录多段分时"
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    color: Theme.textMuted
                }

                ListView {
                    visible: WidgetService.stopwatchLaps.length > 0
                    anchors.fill: parent
                    anchors.margins: 8
                    clip: true
                    spacing: 4
                    model: WidgetService.stopwatchLaps

                    delegate: Rectangle {
                        id: lapRow
                        required property var modelData
                        required property int index
                        width: ListView.view ? ListView.view.width : 280
                        height: 24
                        radius: 6
                        color: index === 0 ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.12) : "transparent"

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: "计次 #" + (WidgetService.stopwatchLaps.length - lapRow.index)
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.formatStopwatch(Number(lapRow.modelData) || 0)
                            font.family: WidgetService.monoFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            color: lapRow.index === 0 ? Theme.accent : Theme.text
                        }
                    }
                }
            }
        }
    }
}
