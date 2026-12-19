import QtQuick

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false
    property bool searchMode: false

    width: 372
    height: 424
    radius: 22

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
        anchors.margins: 16

        // ─────────────── Top Header: Location Pill & Refresh ───────────────
        Item {
            id: headerBar
            width: parent.width
            height: 32

            Rectangle {
                id: locPill
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                width: Math.min(parent.width - 82, locRow.implicitWidth + 20)
                radius: 11
                color: root.searchMode
                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.16 : 0.24)
                    : (locHover.hovered ? Theme.pillHover : Theme.pillBg)
                border.width: 1
                border.color: root.searchMode ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Theme.pillBorder

                Row {
                    id: locRow
                    anchors.centerIn: parent
                    spacing: 5

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: WidgetService.isAutoLocation ? "my_location" : "location_on"
                        font.family: Theme.symbolFont
                        font.pixelSize: 15
                        color: Theme.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: WidgetService.cityName
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Theme.text
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: WidgetService.adminName !== "" || WidgetService.isAutoLocation
                        anchors.verticalCenter: parent.verticalCenter
                        text: WidgetService.isAutoLocation ? "自动" : WidgetService.adminName
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                        color: Theme.textMuted
                        elide: Text.ElideRight
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.searchMode ? "expand_less" : "expand_more"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: Theme.textMuted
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
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Text {
                    visible: WidgetService.updatedAtText !== "" && !WidgetService.weatherLoading
                    anchors.verticalCenter: parent.verticalCenter
                    text: WidgetService.updatedAtText
                    font.family: WidgetService.monoFont
                    font.pixelSize: 10
                    color: Theme.textMuted
                }

                Rectangle {
                    width: 32
                    height: 32
                    radius: 10
                    color: refreshHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "refresh"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: WidgetService.weatherLoading ? Theme.accent : Theme.text
                        opacity: WidgetService.weatherLoading ? 0.55 : 1.0
                    }

                    HoverHandler { id: refreshHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: WidgetService.refreshWeather()
                    }
                }
            }
        }

        // ─────────────── Main Weather Content ───────────────
        Column {
            visible: !root.searchMode
            anchors.top: headerBar.bottom
            anchors.topMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 10

            // Hero Current Weather Card
            Rectangle {
                width: parent.width
                height: 108
                radius: 16
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder

                Column {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 8

                    Item {
                        width: parent.width
                        height: 52

                        Row {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: WidgetService.currentMeta.icon
                                font.family: Theme.symbolFont
                                font.pixelSize: 40
                                color: WidgetService.currentMeta.tint
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: WidgetService.weatherReady ? (WidgetService.currentTemp + "°") : "--°"
                                font.family: WidgetService.monoFont
                                font.pixelSize: 36
                                font.weight: Font.Bold
                                color: Theme.text
                            }
                        }

                        Column {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Text {
                                anchors.right: parent.right
                                text: WidgetService.weatherReady
                                    ? WidgetService.currentMeta.label
                                    : (WidgetService.weatherLoading ? "正在更新天气..." : (WidgetService.weatherError || "暂无数据"))
                                font.family: Theme.uiFont
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }

                            Text {
                                anchors.right: parent.right
                                text: WidgetService.weatherReady
                                    ? ("最高 " + WidgetService.todayMax + "° · 最低 " + WidgetService.todayMin + "°")
                                    : "Open-Meteo 实时气象"
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                        }
                    }

                    // 3 Metric Chips: Apparent / Humidity / Wind
                    Row {
                        width: parent.width
                        spacing: 6

                        Repeater {
                            model: [
                                { icon: "thermostat", label: "体感 " + (WidgetService.weatherReady ? (WidgetService.apparentTemp + "°") : "--") },
                                { icon: "water_drop", label: "湿度 " + (WidgetService.weatherReady ? (WidgetService.humidity + "%") : "--") },
                                { icon: "air", label: "风速 " + (WidgetService.weatherReady ? (WidgetService.windSpeed + "km/h") : "--") }
                            ]

                            Rectangle {
                                required property var modelData
                                width: (parent.width - 12) / 3
                                height: 24
                                radius: 7
                                color: Theme.pillBg

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        font.family: Theme.symbolFont
                                        font.pixelSize: 13
                                        color: Theme.accent
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        font.family: Theme.uiFont
                                        font.pixelSize: 11
                                        font.weight: Font.Medium
                                        color: Theme.text
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Hourly Forecast Strip
            Rectangle {
                width: parent.width
                height: 78
                radius: 14
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder

                ListView {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    orientation: ListView.Horizontal
                    spacing: 4
                    clip: true
                    model: WidgetService.hourlyList

                    delegate: Item {
                        required property var modelData
                        readonly property var hMeta: WidgetService.weatherMeta(modelData.code, modelData.is_day !== 0)
                        width: 48
                        height: 66

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.time || ""
                                font.family: Theme.uiFont
                                font.pixelSize: 10
                                color: modelData.time === "现在" ? Theme.accent : Theme.textMuted
                                font.weight: modelData.time === "现在" ? Font.DemiBold : Font.Normal
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: hMeta.icon
                                font.family: Theme.symbolFont
                                font.pixelSize: 19
                                color: hMeta.tint
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.temp + "°"
                                font.family: WidgetService.monoFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }
                        }
                    }
                }
            }

            // 7-Day Forecast Card
            Rectangle {
                width: parent.width
                height: 154
                radius: 14
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder
                clip: true

                ListView {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 2
                    clip: true
                    model: WidgetService.dailyList

                    delegate: Item {
                        required property var modelData
                        readonly property var dMeta: WidgetService.weatherMeta(modelData.code, true)
                        width: ListView.view ? ListView.view.width : 316
                        height: 20

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            text: modelData.label || ""
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: modelData.label === "今天" ? Font.DemiBold : Font.Normal
                            color: modelData.label === "今天" ? Theme.accent : Theme.text
                        }

                        Text {
                            x: 38
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            text: modelData.date || ""
                            font.family: WidgetService.monoFont
                            font.pixelSize: 10
                            color: Theme.textMuted
                        }

                        Row {
                            x: 78
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 3

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: dMeta.icon
                                font.family: Theme.symbolFont
                                font.pixelSize: 15
                                color: dMeta.tint
                            }
                            Text {
                                visible: (Number(modelData.pop) || 0) >= 15
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.pop + "%"
                                font.family: WidgetService.monoFont
                                font.pixelSize: 10
                                color: "#38BDF8"
                            }
                        }

                        Text {
                            x: 138
                            width: 28
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: modelData.min + "°"
                            font.family: WidgetService.monoFont
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }

                        Rectangle {
                            id: rangeTrack
                            x: 174
                            width: Math.max(48, parent.width - 212)
                            height: 5
                            radius: 2.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: Theme.track

                            readonly property real spanTotal: Math.max(1, root.weekBounds.max - root.weekBounds.min)
                            readonly property real startFrac: Math.max(0, Math.min(1, (Number(modelData.min) - root.weekBounds.min) / spanTotal))
                            readonly property real endFrac: Math.max(startFrac + 0.08, Math.min(1, (Number(modelData.max) - root.weekBounds.min) / spanTotal))

                            Rectangle {
                                x: parent.width * parent.startFrac
                                width: Math.max(6, parent.width * (parent.endFrac - parent.startFrac))
                                height: parent.height
                                radius: 2.5
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#38BDF8" }
                                    GradientStop { position: 1.0; color: "#F59E0B" }
                                }
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            width: 30
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            text: modelData.max + "°"
                            font.family: WidgetService.monoFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }
                    }
                }
            }
        }

        // ─────────────── City Search Panel ───────────────
        Column {
            visible: root.searchMode
            anchors.top: headerBar.bottom
            anchors.topMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 10

            Rectangle {
                width: parent.width
                height: 38
                radius: 12
                color: Theme.cardBg
                border.width: 1.2
                border.color: cityInput.activeFocus ? Theme.accent : Theme.cardBorder

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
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
                height: 38
                radius: 11
                color: autoHover.hovered ? Theme.cardHover : Theme.cardBg
                border.width: 1
                border.color: WidgetService.isAutoLocation ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Theme.cardBorder

                Row {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "my_location"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: Theme.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "使用 IP 自动定位当前城市"
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Theme.text
                    }
                }

                Text {
                    visible: WidgetService.isAutoLocation
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: "check"
                    font.family: Theme.symbolFont
                    font.pixelSize: 16
                    color: Theme.accent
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
            Rectangle {
                width: parent.width
                height: 254
                radius: 14
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder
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
                    anchors.margins: 6
                    spacing: 4
                    clip: true
                    model: WidgetService.cityResults

                    delegate: Rectangle {
                        id: cityRow
                        required property var modelData
                        width: ListView.view ? ListView.view.width : 320
                        height: 38
                        radius: 9
                        color: resHover.hovered ? Theme.cardHover : "transparent"

                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1

                            Text {
                                text: cityRow.modelData.name || ""
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Text {
                                visible: (cityRow.modelData.admin || "") !== ""
                                text: cityRow.modelData.admin || ""
                                font.family: Theme.uiFont
                                font.pixelSize: 10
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
