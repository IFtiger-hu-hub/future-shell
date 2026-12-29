import QtQuick

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false
    property bool searchMode: false

    readonly property int baseWidth: 376
    readonly property int baseHeight: 452
    readonly property int minPopupWidth: 326
    readonly property int minPopupHeight: 376
    property real overrideWidth: 0
    property real overrideHeight: 0

    width: overrideWidth > 0 ? overrideWidth : baseWidth
    height: overrideHeight > 0 ? overrideHeight : baseHeight
    radius: 26

    readonly property color hairlineCol: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.075) : Qt.rgba(1, 1, 1, 0.09)
    readonly property color ringOutline: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color weatherAccent: Theme.glassLight ? "#0284C7" : "#38BDF8"
    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"

    onOpenedChanged: {
        if (opened) {
            if (!WidgetService.weatherReady && !WidgetService.weatherLoading)
                WidgetService.refreshWeather();
        } else {
            searchMode = false;
            cityInput.text = "";
        }
    }

    readonly property var weekBounds: {
        const list = WidgetService.dailyList || [];
        if (list.length === 0)
            return { min: 0, max: 10 };
        let lo = 999;
        let hi = -999;
        for (let i = 0; i < list.length; i++) {
            const a = Number(list[i].min);
            const b = Number(list[i].max);
            if (isFinite(a) && a < lo) lo = a;
            if (isFinite(b) && b > hi) hi = b;
        }
        if (hi <= lo)
            hi = lo + 1;
        return { min: lo, max: hi };
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.dockView)
                root.dockView.overWidget = hovered;
        }
    }

    Timer {
        id: searchDebounce
        interval: 280
        repeat: false
        onTriggered: WidgetService.searchCities(cityInput.text)
    }

    Item {
        anchors.fill: parent
        anchors.margins: 20

        // ─────────────── Top Header: City Selector & Circular Outline Refresh ───────────────
        Item {
            id: headerBar
            width: parent.width
            height: 30

            Rectangle {
                id: locPill
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                readonly property real maxPillW: Math.max(88, headerBar.width - rightHeaderRow.width - 10)
                width: Math.min(maxPillW, locRow.implicitWidth + 18)
                radius: 15
                color: root.searchMode
                    ? root.inkBg
                    : (locHover.hovered ? Theme.wellInCard : "transparent")
                border.width: root.searchMode ? 0 : 1
                border.color: root.ringOutline

                Row {
                    id: locRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: WidgetService.isAutoLocation ? "my_location" : "location_on"
                        font.family: Theme.symbolFont
                        font.pixelSize: 14
                        color: root.searchMode ? root.inkFg : root.weatherAccent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: WidgetService.cityName
                        width: Math.min(implicitWidth, Math.max(40, locPill.maxPillW - (WidgetService.isAutoLocation ? 88 : 62)))
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.Bold
                        color: root.searchMode ? root.inkFg : Theme.text
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: WidgetService.isAutoLocation
                        anchors.verticalCenter: parent.verticalCenter
                        text: "自动"
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                        color: root.searchMode ? Qt.rgba(root.inkFg.r, root.inkFg.g, root.inkFg.b, 0.72) : Theme.textMuted
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.searchMode ? "expand_less" : "expand_more"
                        font.family: Theme.symbolFont
                        font.pixelSize: 15
                        color: root.searchMode ? root.inkFg : Theme.textMuted
                    }
                }

                HoverHandler { id: locHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        root.searchMode = !root.searchMode;
                        if (root.searchMode)
                            Qt.callLater(() => cityInput.forceActiveFocus());
                    }
                }
            }

            Row {
                id: rightHeaderRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Text {
                    visible: WidgetService.updatedAtText !== "" && !WidgetService.weatherLoading
                    anchors.verticalCenter: parent.verticalCenter
                    text: WidgetService.updatedAtText
                    font.family: Theme.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 11
                    color: Theme.textMuted
                }

                Rectangle {
                    width: 30
                    height: 30
                    radius: 15
                    color: refreshHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: WidgetService.weatherLoading ? root.weatherAccent : Theme.text
                        opacity: WidgetService.weatherLoading ? 0.55 : 1.0
                    }

                    HoverHandler { id: refreshHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: WidgetService.refreshWeather()
                    }
                }

                WidgetPinButton {
                    dockView: root.dockView
                    buttonSize: 30
                }
            }
        }

        // ─────────────── Main Unified Editorial Weather Canvas ───────────────
        Column {
            visible: !root.searchMode
            anchors.top: headerBar.bottom
            anchors.topMargin: 16
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 14

            // Asymmetric 2-Zone Hero: Massive Temperature & Meta (Left) + Humidity Ring Gauge (Right)
            Item {
                width: parent.width
                height: 92

                Column {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Row {
                        spacing: 8

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.weatherReady ? (Math.round(WidgetService.currentTemp) + "°") : "--°"
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 42
                            font.weight: Font.Bold
                            lineHeight: 0.92
                            color: Theme.text
                            renderType: Text.QtRendering
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: WidgetService.currentMeta.icon
                            font.family: Theme.symbolFont
                            font.pixelSize: 30
                            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 24 })
                            color: WidgetService.currentMeta.tint
                            renderType: Text.QtRendering
                        }
                    }

                    Text {
                        text: WidgetService.weatherReady
                            ? (WidgetService.currentMeta.label + " · 最高 " + Math.round(WidgetService.todayMax) + "° 最低 " + Math.round(WidgetService.todayMin) + "°")
                            : (WidgetService.weatherLoading ? "正在更新天气..." : (WidgetService.weatherError || "暂无数据"))
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Theme.text
                        renderType: Text.QtRendering
                    }

                    Text {
                        text: WidgetService.weatherReady
                            ? ("体感 " + Math.round(WidgetService.apparentTemp) + "°  ·  风速 " + Math.round(WidgetService.windSpeed) + " km/h")
                            : "Open-Meteo 实时气象"
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 11
                        color: Theme.textMuted
                        renderType: Text.QtRendering
                    }
                }

                WidgetRingGauge {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 82
                    height: 82
                    strokeWidth: 7
                    accentColor: root.weatherAccent
                    value: WidgetService.weatherReady ? (WidgetService.humidity / 100.0) : 0
                    centerText: WidgetService.weatherReady ? (WidgetService.humidity + "%") : "--"
                    centerSubText: "湿度"
                    centerPixelSize: 18
                    subPixelSize: 10
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

            // Hourly Forecast Strip directly on canvas (no nested box)
            ListView {
                width: parent.width
                height: 68
                orientation: ListView.Horizontal
                spacing: 4
                clip: true
                model: WidgetService.hourlyList

                delegate: Item {
                    required property var modelData
                    readonly property var hMeta: WidgetService.weatherMeta(modelData.code, modelData.is_day !== 0)
                    width: 52
                    height: 68

                    Column {
                        anchors.centerIn: parent
                        spacing: 4

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: modelData.time || ""
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            color: modelData.time === "现在" ? Theme.text : Theme.textMuted
                            font.weight: modelData.time === "现在" ? Font.Bold : Font.Medium
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: hMeta.icon
                            font.family: Theme.symbolFont
                            font.pixelSize: 20
                            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 20 })
                            color: hMeta.tint
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(modelData.temp) + "°"
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 13
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

            // 7-Day Forecast directly on canvas
            ListView {
                id: sevenDayList
                width: parent.width
                height: Math.max(72, Math.round(root.height - 304))
                spacing: 3
                clip: true
                model: WidgetService.dailyList

                delegate: Item {
                    required property var modelData
                    readonly property var dMeta: WidgetService.weatherMeta(modelData.code, true)
                    width: ListView.view ? ListView.view.width : 336
                    height: Math.max(21, Math.min(34, Math.floor((sevenDayList.height - 18) / 7)))

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        text: modelData.label || ""
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: modelData.label === "今天" ? Font.Bold : Font.Medium
                        color: modelData.label === "今天" ? Theme.text : Theme.textMuted
                    }

                    Text {
                        x: 40
                        anchors.verticalCenter: parent.verticalCenter
                        width: 36
                        text: modelData.date || ""
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }

                    Row {
                        x: 82
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: dMeta.icon
                            font.family: Theme.symbolFont
                            font.pixelSize: 16
                            font.variableAxes: ({ "FILL": 1.0, "wght": 500, "GRAD": 0, "opsz": 20 })
                            color: dMeta.tint
                        }
                        Text {
                            visible: (Number(modelData.pop) || 0) >= 15
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.pop + "%"
                            font.family: Theme.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: root.weatherAccent
                        }
                    }

                    Text {
                        x: 146
                        width: 28
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(modelData.min) + "°"
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 12
                        color: Theme.textMuted
                    }

                    Rectangle {
                        id: rangeTrack
                        x: 182
                        width: Math.max(52, parent.width - 218)
                        height: 5
                        radius: 2.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(root.weatherAccent.r, root.weatherAccent.g, root.weatherAccent.b, 0.16)

                        readonly property real spanTotal: Math.max(1, root.weekBounds.max - root.weekBounds.min)
                        readonly property real startFrac: Math.max(0, Math.min(1, (Number(modelData.min) - root.weekBounds.min) / spanTotal))
                        readonly property real endFrac: Math.max(startFrac + 0.08, Math.min(1, (Number(modelData.max) - root.weekBounds.min) / spanTotal))

                        Rectangle {
                            x: parent.width * parent.startFrac
                            width: Math.max(8, parent.width * (parent.endFrac - parent.startFrac))
                            height: parent.height
                            radius: 2.5
                            color: root.weatherAccent
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        width: 30
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignRight
                        text: Math.round(modelData.max) + "°"
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: Theme.text
                    }
                }
            }
        }

        // ─────────────── City Search Panel ───────────────
        Column {
            visible: root.searchMode
            anchors.top: headerBar.bottom
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 12

            Rectangle {
                width: parent.width
                height: 38
                radius: 19
                color: Theme.wellInCard
                border.width: cityInput.activeFocus ? 1.5 : 0
                border.color: root.weatherAccent

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "search"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: Theme.textMuted
                    }

                    TextInput {
                        id: cityInput
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 52
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        color: Theme.text
                        clip: true
                        selectByMouse: true
                        onTextChanged: searchDebounce.restart()

                        Text {
                            visible: cityInput.text.length === 0
                            text: "输入城市名称（如：杭州、上海、Tokyo）..."
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            color: Theme.textMuted
                        }
                    }

                    Text {
                        visible: cityInput.text.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: "close"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: Theme.textMuted
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                cityInput.text = "";
                                WidgetService.searchCities("");
                            }
                        }
                    }
                }
            }

            // Restore Auto-Location Row
            Rectangle {
                width: parent.width
                height: 40
                radius: 14
                color: autoHover.hovered ? Theme.wellInCard : "transparent"
                border.width: 1
                border.color: WidgetService.isAutoLocation ? root.weatherAccent : root.hairlineCol

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "my_location"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: root.weatherAccent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "使用 IP 自动定位当前城市"
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: Theme.text
                    }
                }

                Text {
                    visible: WidgetService.isAutoLocation
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "check"
                    font.family: Theme.symbolFont
                    font.pixelSize: 16
                    color: root.weatherAccent
                }

                HoverHandler { id: autoHover; cursorShape: Qt.PointingHandCursor }
                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        WidgetService.useAutoLocation();
                        root.searchMode = false;
                        cityInput.text = "";
                    }
                }
            }

            // Search Results List
            Item {
                width: parent.width
                height: Math.max(120, Math.round(root.height - 186))
                clip: true

                Text {
                    visible: WidgetService.cityResults.length === 0
                    anchors.centerIn: parent
                    text: WidgetService.citySearching
                        ? "正在搜索城市..."
                        : (cityInput.text.trim() !== "" ? "未找到匹配城市" : "输入城市名即可实时检索全球气象站点")
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    color: Theme.textMuted
                }

                ListView {
                    visible: WidgetService.cityResults.length > 0
                    anchors.fill: parent
                    spacing: 2
                    clip: true
                    model: WidgetService.cityResults

                    delegate: Rectangle {
                        id: cityRow
                        required property var modelData
                        width: ListView.view ? ListView.view.width : 336
                        height: 44
                        radius: 12
                        color: resHover.hovered ? Theme.wellInCard : "transparent"

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: cityRow.modelData.name || ""
                                font.family: Theme.uiFont
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Text {
                                visible: (cityRow.modelData.admin || "") !== ""
                                text: cityRow.modelData.admin || ""
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }

                        HoverHandler { id: resHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                WidgetService.selectCity(cityRow.modelData);
                                root.searchMode = false;
                                cityInput.text = "";
                            }
                        }
                    }
                }
            }
        }
    }
}
