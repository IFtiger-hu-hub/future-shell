import QtQuick

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false
    property int tabIndex: 0

    readonly property int baseWidth: 360
    readonly property int baseHeight: 342
    readonly property int minPopupWidth: 310
    readonly property int minPopupHeight: 286
    property real overrideWidth: 0
    property real overrideHeight: 0

    width: overrideWidth > 0 ? overrideWidth : baseWidth
    height: overrideHeight > 0 ? overrideHeight : baseHeight
    radius: 26

    readonly property int bodyAvailH: Math.max(190, Math.round(height - 84))
    readonly property real sizeScale: Math.max(0.86, Math.min(1.55, Math.min(width / 360.0, height / 342.0)))

    readonly property color hairlineCol: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.10)
    readonly property color ringOutline: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"
    readonly property color timerAmber: Theme.glassLight ? "#B45309" : "#FBBF24"

    onOpenedChanged: {
        WidgetService.detailClockOpen = opened;
        if (opened && dockView && dockView.activeWidgetId === "Focus")
            tabIndex = 1;
    }
    Component.onCompleted: {
        if (opened) {
            WidgetService.detailClockOpen = true;
            if (dockView && dockView.activeWidgetId === "Focus")
                tabIndex = 1;
        }
    }
    Component.onDestruction: {
        if (WidgetService.detailClockOpen)
            WidgetService.detailClockOpen = false;
    }

    readonly property var worldCities: [
        { name: "东京", tag: "UTC+9", offset: 9 },
        { name: "伦敦", tag: "UTC+0", offset: 0 },
        { name: "纽约", tag: "UTC-5", offset: -5 }
    ]
    readonly property var timerPresets: [
        { label: "5分", min: 5 },
        { label: "15分", min: 15 },
        { label: "25分", min: 25 },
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
        anchors.margins: 20
        spacing: 16

        // Top monochrome ink tabs + pin button
        Item {
            width: parent.width
            height: 28

            WidgetInkTabs {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                tabs: [
                    { title: "时钟", activeDot: false },
                    { title: "倒计时", activeDot: WidgetService.timerRunning },
                    { title: "秒表", activeDot: WidgetService.stopwatchRunning }
                ]
                currentIndex: root.tabIndex
                onSelected: idx => root.tabIndex = idx
            }

            WidgetPinButton {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                dockView: root.dockView
                buttonSize: 28
            }
        }

        // ─────────────── Tab 0: Asymmetric Editorial Clock & World Tiles ───────────────
        Item {
            visible: root.tabIndex === 0
            width: parent.width
            height: root.bodyAvailH

            // Left: Primary local clock hero directly on canvas
            Column {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(parent.width * 0.52)
                spacing: Math.max(5, Math.round(6 * Math.min(1.3, root.sizeScale)))

                Text {
                    text: WidgetService.isDay ? "wb_sunny" : "bedtime"
                    font.family: Theme.symbolFont
                    font.pixelSize: Math.round(24 * Math.min(1.35, root.sizeScale))
                    font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
                    color: WidgetService.isDay ? (Theme.glassLight ? "#D97706" : "#FBBF24") : Theme.accent
                }

                Text {
                    text: "本地 · " + WidgetService.periodText
                    font.family: Theme.uiFont
                    font.pixelSize: Math.round(13 * Math.min(1.25, root.sizeScale))
                    font.weight: Font.DemiBold
                    color: Theme.accent
                }

                Row {
                    spacing: 3

                    Text {
                        id: heroTimeTxt
                        text: WidgetService.hhmm
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: Math.round(42 * root.sizeScale)
                        font.weight: Font.Bold
                        lineHeight: 0.92
                        color: Theme.text
                        renderType: Text.QtRendering
                    }

                    Text {
                        anchors.baseline: heroTimeTxt.baseline
                        text: ":" + WidgetService.ss
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: Math.round(14 * Math.min(1.35, root.sizeScale))
                        font.weight: Font.DemiBold
                        color: Theme.textMuted
                    }
                }

                Text {
                    text: Qt.formatDate(WidgetService.now, "M月d日") + " · " + WidgetService.weekdayText
                    font.family: Theme.uiFont
                    font.pixelSize: Math.round(13 * Math.min(1.25, root.sizeScale))
                    font.weight: Font.Medium
                    color: Theme.text
                }

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: WidgetService.todayLunar.yearGanZhi + " · " + WidgetService.todayLunar.fullText
                    font.family: Theme.uiFont
                    font.pixelSize: Math.round(11 * Math.min(1.2, root.sizeScale))
                    color: Theme.textMuted
                }
            }

            // Right: 3 quiet hairline-outlined world city tiles
            Column {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(parent.width * 0.44)
                spacing: 8

                Repeater {
                    model: root.worldCities

                    Rectangle {
                        required property var modelData
                        width: parent.width
                        height: Math.max(48, Math.min(104, Math.floor((root.bodyAvailH - 24) / 3)))
                        radius: 14
                        color: "transparent"
                        border.width: 1
                        border.color: root.hairlineCol

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                text: modelData.name
                                font.family: Theme.uiFont
                                font.pixelSize: Math.round(12 * Math.min(1.25, root.sizeScale))
                                font.weight: Font.Bold
                                color: Theme.text
                            }
                            Text {
                                text: modelData.tag
                                font.family: Theme.uiFont
                                font.pixelSize: Math.round(10 * Math.min(1.2, root.sizeScale))
                                color: Theme.textMuted
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.worldTimeText(modelData.offset)
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: Math.round(16 * Math.min(1.35, root.sizeScale))
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                    }
                }
            }
        }

        // ─────────────── Tab 1: Ring Gauge Countdown Timer ───────────────
        Item {
            id: timerTabBox
            visible: root.tabIndex === 1
            width: parent.width
            height: root.bodyAvailH

            readonly property int ringDia: Math.max(106, Math.min(228, Math.round(Math.min(root.width * 0.48, root.bodyAvailH - 110))))

            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 14

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 18

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 17
                        anchors.verticalCenter: parent.verticalCenter
                        color: minusHover.hovered ? Theme.wellInCard : "transparent"
                        border.width: 1
                        border.color: root.ringOutline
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

                    WidgetRingGauge {
                        width: timerTabBox.ringDia
                        height: width
                        strokeWidth: Math.max(8, Math.round(width * 0.07))
                        accentColor: root.timerAmber
                        value: WidgetService.timerTotalSec > 0
                            ? (WidgetService.timerRemainSec / WidgetService.timerTotalSec)
                            : 0
                        centerText: WidgetService.formatDurationSec(WidgetService.timerRemainSec)
                        centerSubText: WidgetService.timerFinishedPulse ? "已到时" : (WidgetService.timerRunning ? "倒计时中" : "已就绪")
                        centerPixelSize: Math.round(24 * Math.min(1.45, width / 128.0))
                        subPixelSize: 11
                    }

                    Rectangle {
                        width: 34
                        height: 34
                        radius: 17
                        anchors.verticalCenter: parent.verticalCenter
                        color: plusHover.hovered ? Theme.wellInCard : "transparent"
                        border.width: 1
                        border.color: root.ringOutline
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

                // Preset pills
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6

                    Repeater {
                        model: root.timerPresets

                        Rectangle {
                            id: presetBtn
                            required property var modelData
                            readonly property bool chosen: WidgetService.timerTotalSec === modelData.min * 60
                            width: Math.max(60, Math.min(112, Math.floor((root.width - 58) / 4)))
                            height: 28
                            radius: 14
                            color: chosen ? Theme.wellInCard : (presetHover.hovered ? Theme.wellInCard : "transparent")
                            border.width: 1
                            border.color: chosen ? root.timerAmber : root.hairlineCol

                            Text {
                                anchors.centerIn: parent
                                text: presetBtn.modelData.label
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: presetBtn.chosen ? Font.Bold : Font.Medium
                                color: presetBtn.chosen ? root.timerAmber : Theme.textMuted
                            }

                            HoverHandler { id: presetHover; cursorShape: Qt.PointingHandCursor }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: WidgetService.setTimerPreset(presetBtn.modelData.min)
                            }
                        }
                    }
                }

                // Bottom monochrome ink primary control + outline reset
                Row {
                    width: parent.width
                    spacing: 10

                    Rectangle {
                        width: (parent.width - 10) * 0.66
                        height: 38
                        radius: 19
                        color: startTimerHover.hovered ? Qt.rgba(root.inkBg.r, root.inkBg.g, root.inkBg.b, 0.86) : root.inkBg

                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: WidgetService.timerRunning ? "pause" : "play_arrow"
                                font.family: Theme.symbolFont
                                font.pixelSize: 18
                                color: root.inkFg
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: WidgetService.timerRunning ? "暂停计时" : "开始倒计时"
                                font.family: Theme.uiFont
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: root.inkFg
                            }
                        }

                        HoverHandler { id: startTimerHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea { anchors.fill: parent; onClicked: WidgetService.toggleTimer() }
                    }

                    Rectangle {
                        width: (parent.width - 10) * 0.34
                        height: 38
                        radius: 19
                        color: resetTimerHover.hovered ? Theme.wellInCard : "transparent"
                        border.width: 1
                        border.color: root.ringOutline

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
        }

        // ─────────────── Tab 2: Editorial Stopwatch ───────────────
        Column {
            visible: root.tabIndex === 2
            width: parent.width
            spacing: 14

            Item {
                width: parent.width
                height: Math.max(56, Math.round(62 * Math.min(1.3, root.sizeScale)))

                Text {
                    anchors.centerIn: parent
                    text: WidgetService.formatStopwatch(WidgetService.stopwatchElapsedMs)
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.round(38 * Math.min(1.45, root.sizeScale))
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
                    radius: 18
                    color: swToggleHover.hovered ? Qt.rgba(root.inkBg.r, root.inkBg.g, root.inkBg.b, 0.86) : root.inkBg

                    Row {
                        anchors.centerIn: parent
                        spacing: 5
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.stopwatchRunning ? "pause" : "play_arrow"
                            font.family: Theme.symbolFont
                            font.pixelSize: 17
                            color: root.inkFg
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.stopwatchRunning ? "暂停" : "开始"
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: root.inkFg
                        }
                    }

                    HoverHandler { id: swToggleHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; onClicked: WidgetService.toggleStopwatch() }
                }

                Rectangle {
                    width: (parent.width - 16) * 0.28
                    height: 36
                    radius: 18
                    opacity: WidgetService.stopwatchElapsedMs > 0 ? 1.0 : 0.42
                    color: swLapHover.hovered && WidgetService.stopwatchElapsedMs > 0 ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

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
                    radius: 18
                    opacity: (WidgetService.stopwatchElapsedMs > 0 || WidgetService.stopwatchLaps.length > 0) ? 1.0 : 0.42
                    color: swResetHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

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

            Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

            Item {
                width: parent.width
                height: Math.max(68, root.bodyAvailH - Math.max(56, Math.round(62 * Math.min(1.3, root.sizeScale))) - 82)
                clip: true

                Text {
                    visible: WidgetService.stopwatchLaps.length === 0
                    anchors.centerIn: parent
                    text: "点击「计次」可记录多段分时"
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    color: Theme.textMuted
                }

                ListView {
                    visible: WidgetService.stopwatchLaps.length > 0
                    anchors.fill: parent
                    clip: true
                    spacing: 2
                    model: WidgetService.stopwatchLaps

                    delegate: Item {
                        id: lapRow
                        required property var modelData
                        required property int index
                        width: ListView.view ? ListView.view.width : 316
                        height: 26

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "计次 #" + (WidgetService.stopwatchLaps.length - lapRow.index)
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            color: Theme.textMuted
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.formatStopwatch(Number(lapRow.modelData) || 0)
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 13
                            font.weight: lapRow.index === 0 ? Font.Bold : Font.Medium
                            color: lapRow.index === 0 ? Theme.accent : Theme.text
                        }
                    }
                }
            }
        }
    }
}
